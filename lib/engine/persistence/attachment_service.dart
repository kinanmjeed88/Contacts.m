import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import '../../domain/smart_fields.dart';
import '../export/export_engine.dart';
import 'project_repository.dart';

/// File picked from disk / SAF before it is archived into the repository.
class AttachmentInput {
  final String name;
  final Uint8List? bytes;
  final String? path;

  const AttachmentInput({required this.name, this.bytes, this.path});
}

class AttachmentIntegrityReport {
  final DocAttachment attachment;
  final bool exists;
  final bool sizeMatches;
  final bool hashMatches;

  const AttachmentIntegrityReport({
    required this.attachment,
    required this.exists,
    required this.sizeMatches,
    required this.hashMatches,
  });

  bool get isValid => exists && sizeMatches && hashMatches;
}

/// Archives, verifies, exports and deletes files attached to official letters.
class AttachmentService {
  static const _uuid = Uuid();
  static const int maxFileBytes = 25 * 1024 * 1024;

  static const Set<String> allowedExtensions = {
    '.pdf',
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.doc',
    '.docx',
    '.xls',
    '.xlsx',
    '.txt',
    '.rtf',
    '.odt',
    '.ods',
    '.zip',
  };

  final ProjectRepository _repository;

  AttachmentService(this._repository);

  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes بايت';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} ك.ب';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }

  /// Resolves a repository-relative POSIX [storedName] safely under root.
  /// Throws [FileSystemException] on any traversal attempt.
  Future<File> resolveFile(String storedName) async {
    final root = await _repository.rootDirectory();
    final posix = p.posix.normalize(storedName.replaceAll('\\', '/'));
    if (posix.isEmpty ||
        p.posix.isAbsolute(posix) ||
        posix == '..' ||
        posix.startsWith('../') ||
        posix.contains(':')) {
      throw const FileSystemException('مسار مرفق غير صالح');
    }
    final full = p.normalize(p.join(root.path, p.joinAll(posix.split('/'))));
    if (!p.isWithin(root.path, full)) {
      throw const FileSystemException('مسار مرفق خارج مجلد البيانات');
    }
    return File(full);
  }

  Future<Uint8List> _readInput(AttachmentInput input) async {
    if (input.bytes != null) return input.bytes!;
    final path = input.path;
    if (path == null || path.isEmpty) {
      throw const FileSystemException('تعذر قراءة الملف المحدد');
    }
    final file = File(path);
    if (!await file.exists()) {
      throw const FileSystemException('الملف المحدد غير موجود');
    }
    return file.readAsBytes();
  }

  Future<List<DocAttachment>> importFiles({
    required String documentId,
    required List<AttachmentInput> inputs,
    String note = '',
  }) async {
    final safeDocId = ProjectRepository.sanitizeId(documentId);
    final imported = <DocAttachment>[];

    for (final input in inputs) {
      final ext = p.extension(input.name).toLowerCase();
      if (!allowedExtensions.contains(ext)) {
        throw FileSystemException(
          'صيغة غير مدعومة ($ext). الصيغ المسموحة: PDF، صور، Word، Excel، نصوص، ZIP',
        );
      }
      final bytes = await _readInput(input);
      if (bytes.isEmpty) {
        throw FileSystemException('الملف "${input.name}" فارغ');
      }
      if (bytes.length > maxFileBytes) {
        throw FileSystemException(
          'حجم الملف "${input.name}" يتجاوز الحد المسموح (25 MB)',
        );
      }

      final id = _uuid.v4();
      final storedName = 'attachments/$safeDocId/$id$ext';
      final target = await resolveFile(storedName);
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes, flush: true);

      imported.add(
        DocAttachment(
          id: id,
          name: p.basename(input.name),
          storedName: storedName,
          sizeBytes: bytes.length,
          extension: ext,
          addedAt: DateTime.now(),
          note: note,
          sha256: sha256.convert(bytes).toString(),
        ),
      );
    }

    DiagnosticsService.instance.info(
      'attachments',
      'أُضيف ${imported.length} مرفق إلى الوثيقة $safeDocId',
    );
    return imported;
  }

  Future<Uint8List> readBytes(DocAttachment attachment) async {
    final file = await resolveFile(attachment.storedName);
    if (!await file.exists()) {
      throw FileSystemException('ملف المرفق "${attachment.name}" غير موجود');
    }
    return file.readAsBytes();
  }

  Future<AttachmentIntegrityReport> verify(DocAttachment attachment) async {
    try {
      final file = await resolveFile(attachment.storedName);
      if (!await file.exists()) {
        return AttachmentIntegrityReport(
          attachment: attachment,
          exists: false,
          sizeMatches: false,
          hashMatches: false,
        );
      }
      final bytes = await file.readAsBytes();
      final sizeOk = bytes.length == attachment.sizeBytes;
      final expectedHash = attachment.sha256;
      final hashOk = expectedHash == null ||
          expectedHash.isEmpty ||
          sha256.convert(bytes).toString() == expectedHash;
      return AttachmentIntegrityReport(
        attachment: attachment,
        exists: true,
        sizeMatches: sizeOk,
        hashMatches: hashOk,
      );
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('attachments.verify', error, stack);
      return AttachmentIntegrityReport(
        attachment: attachment,
        exists: false,
        sizeMatches: false,
        hashMatches: false,
      );
    }
  }

  Future<ExportResult?> exportAttachment(
    DocAttachment attachment, {
    ExportPlacement placement = ExportPlacement.saveAs,
    Directory? overrideDownloadsDir,
  }) async {
    final bytes = await readBytes(attachment);
    final ext = attachment.extension.isEmpty
        ? 'bin'
        : attachment.extension.replaceFirst('.', '');
    return ExportEngine.export(
      bytes: bytes,
      documentName: p.basenameWithoutExtension(attachment.name),
      extension: ext,
      placement: placement,
      overrideDownloadsDir: overrideDownloadsDir,
    );
  }

  Future<void> deleteAttachment(DocAttachment attachment) async {
    try {
      final file = await resolveFile(attachment.storedName);
      if (await file.exists()) await file.delete();
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('attachments.delete', error, stack);
      rethrow;
    }
  }

  Future<void> deleteAllForDocument(String documentId) async {
    try {
      final root = await _repository.attachmentsDirectory();
      final dir = Directory(
        p.join(root.path, ProjectRepository.sanitizeId(documentId)),
      );
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('attachments.deleteAll', error, stack);
    }
  }

  Future<List<DocAttachment>> cloneForDocument(
    List<DocAttachment> source,
    String newDocumentId,
  ) async {
    if (source.isEmpty) return const [];
    final cloned = <DocAttachment>[];
    for (final item in source) {
      try {
        final bytes = await readBytes(item);
        final safeDocId = ProjectRepository.sanitizeId(newDocumentId);
        final newId = _uuid.v4();
        final storedName = 'attachments/$safeDocId/$newId${item.extension}';
        final target = await resolveFile(storedName);
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes, flush: true);
        cloned.add(
          item.copyWith(
            id: newId,
            storedName: storedName,
            addedAt: DateTime.now(),
          ),
        );
      } catch (error, stack) {
        DiagnosticsService.instance
            .captureError('attachments.clone', error, stack);
      }
    }
    return cloned;
  }

  /// Applies the current attachment list to the letter's `attachments` smart
  /// field (both metadata and any bound `attachments` text element).
  static OfficialDocument withUpdatedAttachmentList(
    OfficialDocument doc,
    List<DocAttachment> nextAttachments, {
    bool syncSmartField = true,
  }) {
    var next = doc.copyWith(attachments: nextAttachments, updatedAt: DateTime.now());
    if (!syncSmartField) return next;
    final values = SmartFieldBinder.extractValues(next);
    final hasManualOverride =
        (values[SmartFieldId.attachments] ?? '').trim().isNotEmpty &&
        doc.attachments.isEmpty;
    if (hasManualOverride && nextAttachments.isEmpty) return next;
    values[SmartFieldId.attachments] =
        SmartFieldBinder.summarizeAttachments(next);
    next = SmartFieldBinder.applyToDocument(next, values: values);
    return next.copyWith(attachments: nextAttachments);
  }
}
