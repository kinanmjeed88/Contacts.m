import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../export/export_engine.dart';
import 'project_repository.dart';

class BackupFormatException implements Exception {
  final String messageAr;
  const BackupFormatException(this.messageAr);

  @override
  String toString() => messageAr;
}

class BackupInspection {
  final DateTime createdAt;
  final String appVersion;
  final int projectCount;
  final int templateCount;
  final int assetCount;
  final int attachmentCount;
  final int customPhraseCount;
  final int totalUncompressedBytes;
  final List<String> warnings;

  const BackupInspection({
    required this.createdAt,
    required this.appVersion,
    required this.projectCount,
    required this.templateCount,
    required this.assetCount,
    required this.attachmentCount,
    required this.customPhraseCount,
    required this.totalUncompressedBytes,
    this.warnings = const [],
  });
}

class BackupRestoreSummary {
  final int projectsRestored;
  final int templatesRestored;
  final int assetsRestored;
  final int attachmentsRestored;
  final int customPhrasesRestored;
  final String? restoredThemeMode;

  const BackupRestoreSummary({
    required this.projectsRestored,
    required this.templatesRestored,
    required this.assetsRestored,
    required this.attachmentsRestored,
    required this.customPhrasesRestored,
    this.restoredThemeMode,
  });
}

/// Comprehensive, portable and tamper-verified backup of the whole workspace.
///
/// Archive layout (`.kutubbackup`, a standard ZIP container):
/// * `manifest.json` — format version, app version, counts and SHA-256 of every
///   payload entry (verified before a single byte touches user data).
/// * `data/projects/*.kutub.json` and `data/templates/*.tpl.json` — local image
///   paths are rewritten as portable `repo://...` URIs, and images referenced
///   from outside the repository are embedded under `data/external_images/`.
/// * `data/assets/` — asset library index + binary files.
/// * `data/attachments/` — every letter's archived attachments.
/// * `data/settings/` — custom phrase bank, favourites, smart-field defaults
///   and theme preference.
/// * `data/diagnostics/diagnostics.log` — optional support log.
class BackupService {
  static const _uuid = Uuid();

  static const String fileExtension = 'kutubbackup';
  static const String manifestEntry = 'manifest.json';
  static const String formatId = 'kutub_studio_backup';
  static const int formatVersion = 1;

  static const int maxEntries = 5000;
  static const int maxEntryBytes = 64 * 1024 * 1024;
  static const int maxTotalBytes = 512 * 1024 * 1024;

  final ProjectRepository repository;

  BackupService(this.repository);

  /// Test seam for the open-file dialog.
  static Future<List<PlatformFile>?> Function()? pickFilesOverride;

  static String defaultBackupFileName([DateTime? now]) {
    final t = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'KutubStudio_Backup_${t.year}${two(t.month)}${two(t.day)}_'
        '${two(t.hour)}${two(t.minute)}.$fileExtension';
  }

  // ------------------------------------------------------------- Creation --

  Future<Uint8List> createBackup({
    bool includeDiagnostics = false,
    String? themeMode,
  }) async {
    try {
      final root = await repository.rootDirectory();
      final entries = <String, Uint8List>{};
      final embeddedExternal = <String, String>{}; // abs path -> repo URI

      Future<String> toPortableUri(String rawPath) async {
        if (rawPath.startsWith('repo://')) return rawPath;
        final abs = p.normalize(p.absolute(rawPath));
        if (p.isWithin(root.path, abs)) {
          final rel = p.relative(abs, from: root.path).replaceAll('\\', '/');
          return 'repo://$rel';
        }
        final cached = embeddedExternal[abs];
        if (cached != null) return cached;
        final file = File(abs);
        if (!await file.exists()) return rawPath;
        final bytes = await file.readAsBytes();
        if (bytes.length > maxEntryBytes) return rawPath;
        final digest = sha256.convert(bytes).toString().substring(0, 24);
        var ext = p.extension(abs).toLowerCase();
        if (!{'.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif'}.contains(ext)) {
          ext = '.png';
        }
        final entryPath = 'data/external_images/$digest$ext';
        entries[entryPath] = bytes;
        final uri = 'repo://external_images/$digest$ext';
        embeddedExternal[abs] = uri;
        return uri;
      }

      Future<Map<String, dynamic>> portableDocJson(OfficialDocument doc) async {
        final pages = <DocPage>[];
        for (final page in doc.pages) {
          var nextPage = page;
          if (page.referenceImagePath != null && !page.referenceIsBundled) {
            nextPage = nextPage.copyWith(
              referenceImagePath: await toPortableUri(page.referenceImagePath!),
            );
          }
          final elements = <DocElement>[];
          for (final el in nextPage.elements) {
            if (el.imagePath != null && !el.isBundledAsset) {
              elements.add(
                el.copyWith(imagePath: await toPortableUri(el.imagePath!)),
              );
            } else {
              elements.add(el);
            }
          }
          pages.add(nextPage.copyWith(elements: elements));
        }
        return doc.copyWith(pages: pages).toJson();
      }

      // 1. Projects
      final projects = await repository.listProjects();
      for (final doc in projects) {
        final json = await portableDocJson(doc);
        entries['data/projects/${ProjectRepository.sanitizeId(doc.id)}.kutub.json'] =
            _jsonBytes(json);
      }

      // 2. Custom templates
      final templates = await repository.listCustomTemplates();
      for (final tpl in templates) {
        final docJson = await portableDocJson(tpl.document);
        final tplJson = tpl.toJson()..['document'] = docJson;
        entries['data/templates/${ProjectRepository.sanitizeId(tpl.id)}.tpl.json'] =
            _jsonBytes(tplJson);
      }

      // 3. Asset library
      final assets = await repository.listAssets();
      final portableAssets = <Map<String, dynamic>>[];
      for (final asset in assets) {
        if (asset.isBundled) {
          portableAssets.add(asset.toJson());
          continue;
        }
        final file = File(asset.filePath);
        if (await file.exists()) {
          final base = p.basename(asset.filePath);
          entries['data/assets/files/$base'] = await file.readAsBytes();
          portableAssets.add(
            asset.copyWith(filePath: 'repo://assets/files/$base').toJson(),
          );
        } else {
          DiagnosticsService.instance.warning(
            'backup',
            'تعذر تضمين مادة مفقودة: ${asset.name}',
          );
        }
      }
      entries['data/assets/assets_index.json'] = _jsonBytes({
        'items': portableAssets,
      });

      // 4. Attachments
      var attachmentCount = 0;
      final attRoot = await repository.attachmentsDirectory();
      if (await attRoot.exists()) {
        await for (final entity in attRoot.list(recursive: true)) {
          if (entity is! File) continue;
          if (entity.path.endsWith('.tmp') || entity.path.endsWith('.bak')) {
            continue;
          }
          final rel = p.relative(entity.path, from: root.path).replaceAll('\\', '/');
          final bytes = await entity.readAsBytes();
          entries['data/$rel'] = bytes;
          attachmentCount++;
        }
      }

      // 5. Settings (phrases + workspace preferences)
      final phrases = await repository.loadCustomPhrases();
      entries['data/settings/custom_phrases.json'] = _jsonBytes({
        'items': phrases.map((e) => e.toJson()).toList(),
      });
      final prefs = Map<String, dynamic>.from(
        await repository.loadWorkspacePreferences(),
      );
      if (themeMode != null) prefs['themeMode'] = themeMode;
      entries['data/settings/workspace_prefs.json'] = _jsonBytes(prefs);

      // 6. Optional diagnostics
      if (includeDiagnostics) {
        final log = await DiagnosticsService.instance.readPersistedText();
        entries['data/diagnostics/diagnostics.log'] =
            Uint8List.fromList(utf8.encode(log));
      }

      // 7. Manifest with SHA-256 for every payload entry
      final checksums = <String, String>{
        for (final e in entries.entries)
          e.key: sha256.convert(e.value).toString(),
      };
      final now = DateTime.now();
      final manifest = <String, dynamic>{
        'format': formatId,
        'formatVersion': formatVersion,
        'applicationId': AppConstants.applicationId,
        'appVersion': AppConstants.version,
        'createdAt': now.toIso8601String(),
        'counts': {
          'projects': projects.length,
          'templates': templates.length,
          'assets': portableAssets.length,
          'attachments': attachmentCount,
          'customPhrases': phrases.length,
        },
        'checksums': checksums,
      };
      entries[manifestEntry] = _jsonBytes(manifest);

      final archive = Archive();
      // Manifest first for fast header inspection tools.
      final manifestBytes = entries.remove(manifestEntry)!;
      archive.addFile(
        ArchiveFile(manifestEntry, manifestBytes.length, manifestBytes),
      );
      for (final e in entries.entries) {
        archive.addFile(ArchiveFile(e.key, e.value.length, e.value));
      }

      final encoded = ZipEncoder().encode(archive);
      if (encoded == null) {
        throw StateError('فشل ترميز أرشيف النسخة الاحتياطية');
      }
      DiagnosticsService.instance.info(
        'backup',
        'أُنشئت نسخة احتياطية شاملة (${projects.length} مشروع، '
            '$attachmentCount مرفق)',
      );
      return Uint8List.fromList(encoded);
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('backup.create', error, stack);
      rethrow;
    }
  }

  Future<ExportResult?> exportBackup({
    bool includeDiagnostics = false,
    String? themeMode,
    ExportPlacement placement = ExportPlacement.saveAs,
    Directory? overrideDownloadsDir,
  }) async {
    final bytes = await createBackup(
      includeDiagnostics: includeDiagnostics,
      themeMode: themeMode,
    );
    final fileName = defaultBackupFileName();
    final baseName = fileName.substring(0, fileName.length - fileExtension.length - 1);
    if (placement == ExportPlacement.downloads) {
      final dir = await ExportEngine.resolveDownloadsExportDirectory(
        overrideDownloadsDir: overrideDownloadsDir,
      );
      final file = await ExportEngine.saveExportToFile(
        bytes: bytes,
        filePath: p.join(dir.path, fileName),
      );
      return ExportResult(
        filePath: file.path,
        fileName: p.basename(file.path),
        userConfirmed: true,
      );
    }
    return ExportEngine.saveWithDialog(
      bytes: bytes,
      documentName: baseName,
      extension: fileExtension,
      dialogTitle: 'حفظ النسخة الاحتياطية الشاملة',
    );
  }

  // ----------------------------------------------------------- Inspection --

  Future<BackupInspection> inspectBackup(Uint8List bytes) async {
    final decoded = _decodeAndValidate(bytes);
    final manifest = decoded.manifest;
    final counts = manifest['counts'] as Map<String, dynamic>? ?? const {};
    int countOf(String key) => (counts[key] as num?)?.toInt() ?? 0;

    final appVersion = manifest['appVersion'] as String? ?? 'غير معروف';
    final warnings = <String>[];
    if (appVersion != AppConstants.version) {
      warnings.add(
        'أُنشئت النسخة بإصدار مختلف ($appVersion) عن الإصدار الحالي (${AppConstants.version}).',
      );
    }

    return BackupInspection(
      createdAt: DateTime.tryParse(manifest['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      appVersion: appVersion,
      projectCount: countOf('projects'),
      templateCount: countOf('templates'),
      assetCount: countOf('assets'),
      attachmentCount: countOf('attachments'),
      customPhraseCount: countOf('customPhrases'),
      totalUncompressedBytes: decoded.totalBytes,
      warnings: warnings,
    );
  }

  // ------------------------------------------------------------- Restore ---

  Future<BackupRestoreSummary> restoreBackup(
    Uint8List bytes, {
    bool replaceExistingProjects = false,
  }) async {
    final decoded = _decodeAndValidate(bytes);
    final root = await repository.rootDirectory();
    final staging = Directory(
      p.join(root.path, '.restore_staging_${_uuid.v4()}'),
    );
    final rollback = Directory(
      p.join(root.path, '.restore_rollback_${_uuid.v4()}'),
    );
    final journal = _RollbackJournal(root: root, rollbackDir: rollback);

    try {
      // 1. Parse & validate every structured payload in memory first.
      final projects = <String, OfficialDocument>{};
      final templates = <String, OfficialTemplate>{};
      var assetItems = <AssetItem>[];
      final customPhrases = <PhraseItem>[];
      var restoredPrefs = <String, dynamic>{};
      String? diagnosticsText;

      for (final entry in decoded.files.entries) {
        final name = entry.key;
        final data = entry.value;
        if (name.startsWith('data/projects/') && name.endsWith('.kutub.json')) {
          final json = _parseJsonObject(data, name);
          projects[name] = OfficialDocument.fromJson(json);
        } else if (name.startsWith('data/templates/') &&
            name.endsWith('.tpl.json')) {
          final json = _parseJsonObject(data, name);
          templates[name] = OfficialTemplate.fromJson(json);
        } else if (name == 'data/assets/assets_index.json') {
          final json = _parseJsonObject(data, name);
          final raw = json['items'] as List<dynamic>? ?? const [];
          assetItems = raw
              .map((e) => AssetItem.fromJson(e as Map<String, dynamic>))
              .toList();
        } else if (name == 'data/settings/custom_phrases.json') {
          final json = _parseJsonObject(data, name);
          final raw = json['items'] as List<dynamic>? ?? const [];
          customPhrases.addAll(
            raw.map((e) => PhraseItem.fromJson(e as Map<String, dynamic>)),
          );
        } else if (name == 'data/settings/workspace_prefs.json') {
          restoredPrefs = _parseJsonObject(data, name);
        } else if (name == 'data/diagnostics/diagnostics.log') {
          diagnosticsText = utf8.decode(data, allowMalformed: true);
        } else if (!name.startsWith('data/assets/files/') &&
            !name.startsWith('data/attachments/') &&
            !name.startsWith('data/external_images/')) {
          throw BackupFormatException('مدخل غير معروف في النسخة: $name');
        }
      }

      // Verify referenced asset files exist in the archive.
      for (final asset in assetItems.where((a) => !a.isBundled)) {
        final raw = asset.filePath;
        if (!raw.startsWith('repo://assets/')) {
          throw BackupFormatException('مرجع مادة غير صالح: ${asset.name}');
        }
        final rel = raw.substring('repo://'.length);
        if (!decoded.files.containsKey('data/$rel')) {
          throw BackupFormatException('ملف المادة مفقود داخل النسخة: ${asset.name}');
        }
      }

      // 2. Extract binary payloads into staging (never touching live data).
      await staging.create(recursive: true);
      var stagedAttachments = 0;
      for (final entry in decoded.files.entries) {
        final name = entry.key;
        if (!name.startsWith('data/assets/files/') &&
            !name.startsWith('data/attachments/') &&
            !name.startsWith('data/external_images/')) {
          continue;
        }
        final rel = name.substring('data/'.length);
        final target = File(p.join(staging.path, p.joinAll(rel.split('/'))));
        await target.parent.create(recursive: true);
        await target.writeAsBytes(entry.value, flush: true);
        if (name.startsWith('data/attachments/')) stagedAttachments++;
      }

      // 3. Commit under a rollback journal covering every touched file/folder.
      await rollback.create(recursive: true);
      final stagedAssets = Directory(p.join(staging.path, 'assets', 'files'));
      final stagedExt = Directory(p.join(staging.path, 'external_images'));
      final stagedAtt = Directory(p.join(staging.path, 'attachments'));
      final assetsDir = await repository.assetsDirectory();

      if (replaceExistingProjects) {
        await journal.replaceDirectory(Directory(p.join(root.path, 'projects')));
        await journal.replaceDirectory(Directory(p.join(root.path, 'templates')));
        await journal.replaceDirectory(await repository.attachmentsDirectory());
        if (await stagedAtt.exists()) {
          await _copyTree(stagedAtt, await repository.attachmentsDirectory());
        }
      } else if (await stagedAtt.exists()) {
        await _copyTreeGuarded(
          stagedAtt,
          await repository.attachmentsDirectory(),
          journal,
        );
      }

      if (await stagedAssets.exists()) {
        await _copyTreeGuarded(stagedAssets, assetsDir, journal);
      }
      if (await stagedExt.exists()) {
        await _copyTreeGuarded(
          stagedExt,
          Directory(p.join(root.path, 'external_images')),
          journal,
        );
      }

      // Merge asset index.
      final existingAssets = await repository.listAssets();
      final mergedAssets = <String, AssetItem>{
        for (final a in existingAssets) a.id: a,
      };
      for (final asset in assetItems) {
        if (asset.isBundled) {
          mergedAssets[asset.id] = asset;
        } else {
          final base = p.basename(asset.filePath);
          mergedAssets[asset.id] =
              asset.copyWith(filePath: p.join(assetsDir.path, base));
        }
      }
      final assetIndex = File(p.join(assetsDir.path, 'assets_index.json'));
      await journal.guardFile(assetIndex);
      await repository.atomicWriteJson(
        assetIndex,
        {'items': mergedAssets.values.map((e) => e.toJson()).toList()},
      );
      assetItems = mergedAssets.values.toList();

      // Write projects & templates with repo:// URIs rebound to this device.
      for (final entry in projects.entries) {
        final rebound = await repository.rebindLocalPaths(entry.value);
        final target = File(
          p.join(root.path, p.joinAll(entry.key.substring('data/'.length).split('/'))),
        );
        await journal.guardFile(target);
        await repository.atomicWriteJson(target, rebound.toJson());
      }
      for (final entry in templates.entries) {
        final tpl = entry.value;
        final reboundDoc = await repository.rebindLocalPaths(tpl.document);
        final reboundTpl = OfficialTemplate(
          id: tpl.id,
          name: tpl.name,
          category: tpl.category,
          description: tpl.description,
          referenceImageAsset: tpl.referenceImageAsset,
          isBuiltIn: tpl.isBuiltIn,
          isDefault: tpl.isDefault,
          mode: tpl.mode,
          ministryId: tpl.ministryId,
          ministryNameAr: tpl.ministryNameAr,
          letterKind: tpl.letterKind,
          directorateName: tpl.directorateName,
          document: reboundDoc,
        );
        final target = File(
          p.join(root.path, p.joinAll(entry.key.substring('data/'.length).split('/'))),
        );
        await journal.guardFile(target);
        await repository.atomicWriteJson(target, reboundTpl.toJson());
      }

      // Merge custom phrases by ID.
      if (customPhrases.isNotEmpty) {
        final existingPhrases = await repository.loadCustomPhrases();
        final merged = <String, PhraseItem>{
          for (final item in existingPhrases) item.id: item,
          for (final item in customPhrases) item.id: item,
        };
        await journal.guardFile(
          File(p.join(root.path, 'settings', 'custom_phrases.json')),
        );
        await repository.saveCustomPhrases(merged.values.toList());
      }

      // Merge workspace preferences.
      if (restoredPrefs.isNotEmpty) {
        final currentPrefs = await repository.loadWorkspacePreferences();
        await journal.guardFile(
          File(p.join(root.path, 'settings', 'workspace_prefs.json')),
        );
        await repository.saveWorkspacePreferences({
          ...currentPrefs,
          ...restoredPrefs,
        });
      }

      if (diagnosticsText != null && diagnosticsText.trim().isNotEmpty) {
        // Optional support log: never fail/roll back user data over it.
        try {
          final logDir = Directory(p.join(root.path, 'logs'));
          await logDir.create(recursive: true);
          final restoredLog =
              File(p.join(logDir.path, 'restored_backup_diagnostics.log'));
          await restoredLog.writeAsString(diagnosticsText, flush: true);
        } catch (logError, logStack) {
          DiagnosticsService.instance.captureError(
            'backup.restoreLog',
            logError,
            logStack,
          );
        }
      }

      DiagnosticsService.instance.info(
        'backup',
        'استُعيدت نسخة احتياطية (${projects.length} مشروع، '
            '$stagedAttachments مرفق، استبدال: $replaceExistingProjects)',
      );

      return BackupRestoreSummary(
        projectsRestored: projects.length,
        templatesRestored: templates.length,
        assetsRestored: assetItems.length,
        attachmentsRestored: stagedAttachments,
        customPhrasesRestored: customPhrases.length,
        restoredThemeMode: restoredPrefs['themeMode'] as String?,
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('backup.restore', error, stack);
      if (await rollback.exists()) {
        await journal.restore();
      }
      if (error is BackupFormatException) rethrow;
      throw BackupFormatException('تعذرت استعادة النسخة الاحتياطية: $error');
    } finally {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
      if (await rollback.exists()) {
        await rollback.delete(recursive: true);
      }
    }
  }

  Future<void> _copyTree(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(recursive: true)) {
      if (entity is! File) continue;
      final rel = p.relative(entity.path, from: source.path);
      final dest = File(p.join(target.path, rel));
      await dest.parent.create(recursive: true);
      await entity.copy(dest.path);
    }
  }

  Future<void> _copyTreeGuarded(
    Directory source,
    Directory target,
    _RollbackJournal journal,
  ) async {
    await target.create(recursive: true);
    await for (final entity in source.list(recursive: true)) {
      if (entity is! File) continue;
      final rel = p.relative(entity.path, from: source.path);
      final dest = File(p.join(target.path, rel));
      await journal.guardFile(dest);
      await dest.parent.create(recursive: true);
      await entity.copy(dest.path);
    }
  }

  // -------------------------------------------------------------- Helpers --

  ({Map<String, dynamic> manifest, Map<String, Uint8List> files, int totalBytes})
      _decodeAndValidate(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const BackupFormatException('الملف فارغ أو غير صالح');
    }
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw const BackupFormatException(
        'الملف ليس نسخة احتياطية صالحة (أرشيف تالف أو محمي بكلمة مرور)',
      );
    }

    if (archive.files.length > maxEntries) {
      throw const BackupFormatException('عدد الملفات داخل النسخة يتجاوز الحد المسموح');
    }

    final files = <String, Uint8List>{};
    var totalBytes = 0;
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = _validateEntryName(file.name);
      if (file.isSymbolicLink) {
        throw BackupFormatException('الروابط الرمزية غير مسموحة: $name');
      }
      if (file.size > maxEntryBytes) {
        throw BackupFormatException('حجم الملف داخل النسخة كبير جداً: $name');
      }
      totalBytes += file.size;
      if (totalBytes > maxTotalBytes) {
        throw const BackupFormatException(
          'الحجم الكلي للنسخة بعد فك الضغط يتجاوز الحد المسموح',
        );
      }
      if (name == manifestEntry) continue;
      if (files.containsKey(name)) {
        throw BackupFormatException('اسم ملف مكرر داخل الأرشيف: $name');
      }
      final bytes = _entryBytes(file);
      if (bytes.length > maxEntryBytes) {
        throw BackupFormatException('حجم الملف بعد فك الضغط كبير جداً: $name');
      }
      files[name] = bytes;
    }

    ArchiveFile? manifestFile;
    for (final f in archive.files) {
      if (f.isFile && _validateEntryName(f.name) == manifestEntry) {
        manifestFile = f;
        break;
      }
    }
    if (manifestFile == null) {
      throw const BackupFormatException(
        'ملف البيانات الوصفية (manifest.json) مفقود؛ الملف ليس نسخة استوديو الكتب',
      );
    }
    final manifest = _parseJsonObject(_entryBytes(manifestFile), manifestEntry);
    if (manifest['format'] != formatId) {
      throw const BackupFormatException('صيغة النسخة الاحتياطية غير معروفة');
    }
    final version = (manifest['formatVersion'] as num?)?.toInt() ?? 0;
    if (version != formatVersion) {
      throw BackupFormatException('إصدار صيغة النسخة ($version) غير مدعوم');
    }

    final rawChecksums = manifest['checksums'];
    if (rawChecksums is! Map) {
      throw const BackupFormatException('جدول التحقق من سلامة الملفات مفقود');
    }
    if (rawChecksums.length != files.length) {
      throw const BackupFormatException('عدم تطابق في عدد ملفات النسخة الاحتياطية');
    }
    for (final entry in files.entries) {
      final expected = rawChecksums[entry.key];
      if (expected is! String ||
          sha256.convert(entry.value).toString() != expected) {
        throw BackupFormatException(
          'فشل التحقق من سلامة الملف (تالف أو معدّل): ${entry.key}',
        );
      }
    }

    return (manifest: manifest, files: files, totalBytes: totalBytes);
  }

  static String _validateEntryName(String rawName) {
    if (rawName.contains('\\') ||
        rawName.contains(':') ||
        rawName.contains(RegExp(r'[\x00-\x1f]'))) {
      throw const BackupFormatException('اسم مسار غير صالح داخل الأرشيف');
    }
    final normalized = p.posix.normalize(rawName);
    if (p.posix.isAbsolute(normalized) ||
        normalized == '..' ||
        normalized.startsWith('../') ||
        normalized.contains('/../')) {
      throw const BackupFormatException('مسار غير آمن داخل الأرشيف');
    }
    return normalized;
  }

  static Uint8List _entryBytes(ArchiveFile file) {
    final dynamic content = file.content;
    if (content is Uint8List) return content;
    if (content is List<int>) return Uint8List.fromList(content);
    throw const BackupFormatException('تعذر قراءة محتوى مدخل الأرشيف');
  }

  static Uint8List _jsonBytes(Map<String, dynamic> json) =>
      Uint8List.fromList(utf8.encode(jsonEncode(json)));

  static Map<String, dynamic> _parseJsonObject(Uint8List bytes, String name) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Not a JSON object');
      }
      return decoded;
    } catch (_) {
      throw BackupFormatException('بيانات JSON تالفة في: $name');
    }
  }

  /// Opens the system file picker filtered to `.kutubbackup` (and `.zip`).
  static Future<Uint8List?> pickBackupBytes() async {
    final FilePickerResult? result;
    if (pickFilesOverride != null) {
      final files = await pickFilesOverride!();
      result = (files == null || files.isEmpty) ? null : FilePickerResult(files);
    } else {
      result = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختر ملف النسخة الاحتياطية',
        type: FileType.custom,
        allowedExtensions: [fileExtension, 'zip'],
        withData: true,
      );
    }
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    if (file.bytes != null) return file.bytes;
    if (file.path != null) return File(file.path!).readAsBytes();
    throw const BackupFormatException('تعذر قراءة الملف المحدد');
  }
}

/// Records originals before mutation so a failed restore leaves the workspace
/// byte-for-byte identical to its pre-restore state.
class _RollbackJournal {
  final Directory root;
  final Directory rollbackDir;
  final List<({String relPath, bool existed, bool isDirectory})> _records = [];
  final Set<String> _guarded = {};

  _RollbackJournal({required this.root, required this.rollbackDir});

  Future<void> guardFile(File file) async {
    final rel = p.relative(file.path, from: root.path);
    final coveredByDirectory = _records.any(
      (r) =>
          r.isDirectory &&
          (r.relPath == '.' || rel.startsWith('${r.relPath}${p.separator}')),
    );
    if (coveredByDirectory || !_guarded.add(rel)) return;
    final existed = await file.exists();
    if (existed) {
      final backupFile = File(p.join(rollbackDir.path, 'files', rel));
      await backupFile.parent.create(recursive: true);
      await file.copy(backupFile.path);
    }
    _records.add((relPath: rel, existed: existed, isDirectory: false));
  }

  Future<void> replaceDirectory(Directory dir) async {
    final rel = p.relative(dir.path, from: root.path);
    if (!_guarded.add(rel)) return;
    final existed = await dir.exists();
    if (existed) {
      final target = p.join(rollbackDir.path, 'dirs', rel);
      await Directory(target).parent.create(recursive: true);
      await dir.rename(target);
    }
    _records.add((relPath: rel, existed: existed, isDirectory: true));
    await dir.create(recursive: true);
  }

  Future<void> restore() async {
    for (final record in _records.reversed) {
      final livePath = p.join(root.path, record.relPath);
      try {
        if (record.isDirectory) {
          final live = Directory(livePath);
          if (record.existed) {
            final saved = p.join(rollbackDir.path, 'dirs', record.relPath);
            if (await Directory(saved).exists()) {
              if (await live.exists()) await live.delete(recursive: true);
              await Directory(saved).rename(livePath);
            }
          } else if (await live.exists()) {
            await live.delete(recursive: true);
          }
        } else {
          final live = File(livePath);
          if (record.existed) {
            final saved =
                File(p.join(rollbackDir.path, 'files', record.relPath));
            if (await saved.exists()) {
              await live.parent.create(recursive: true);
              await saved.copy(livePath);
            }
          } else if (await live.exists()) {
            await live.delete();
          }
          for (final suffix in ['.bak', '.tmp']) {
            final sidecar = File('$livePath$suffix');
            if (await sidecar.exists()) await sidecar.delete();
          }
        }
      } catch (_) {
        // Continue restoring remaining entries best-effort.
      }
    }
  }
}
