import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/document_models.dart';
import '../document/text_flow_engine.dart';
import '../rendering/document_renderer.dart';
import 'filename_sanitizer.dart';

enum ExportFormat { png, jpeg, pdf }

/// Result of a manual export.
class ExportResult {
  /// Absolute path when the file was written to a known folder (Downloads).
  final String? filePath;

  /// Display name used by the native save dialog (SAF on Android).
  final String fileName;

  /// True when the user completed an explicit "Save as" flow.
  final bool userConfirmed;

  const ExportResult({
    required this.filePath,
    required this.fileName,
    required this.userConfirmed,
  });
}

class ExportEngine {
  ExportEngine._();

  /// Dedicated folder created exclusively inside the system Downloads folder.
  static const String downloadsSubfolderName = 'KutubOfficialStudio';

  /// Overridable for tests (avoids touching the real OS save dialog).
  ///
  /// Every parameter is nullable in the function *type* on purpose: Dart
  /// forbids non-nullable optional named parameters without a default value in
  /// function types, and function types cannot declare defaults.
  static Future<String?> Function({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType? type,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool? lockParentWindow,
  })? saveFileOverride;

  static Future<Uint8List> exportPageToPngBytes(
    DocPage page, {
    int dpi = 200,
    int pageNumber = 1,
    int totalPages = 1,
    bool showPageNumbers = false,
    PageNumberFormat pageNumberFormat = PageNumberFormat.pageOfTotal,
  }) async {
    final uiImage = await DocumentRenderer.renderPageToImage(
      page,
      dpi: dpi,
      pageNumber: pageNumber,
      totalPages: totalPages,
      showPageNumbers: showPageNumbers,
      pageNumberFormat: pageNumberFormat,
    );
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
    uiImage.dispose();
    if (byteData == null) {
      throw StateError('فشل تحويل الصفحة إلى PNG');
    }
    return byteData.buffer.asUint8List();
  }

  static Future<Uint8List> exportPageToJpegBytes(
    DocPage page, {
    int dpi = 200,
    int quality = 92,
    int pageNumber = 1,
    int totalPages = 1,
    bool showPageNumbers = false,
    PageNumberFormat pageNumberFormat = PageNumberFormat.pageOfTotal,
  }) async {
    final pngBytes = await exportPageToPngBytes(
      page,
      dpi: dpi,
      pageNumber: pageNumber,
      totalPages: totalPages,
      showPageNumbers: showPageNumbers,
      pageNumberFormat: pageNumberFormat,
    );
    final decoded = img.decodePng(pngBytes);
    if (decoded == null) {
      throw StateError('فشل ترميز الصفحة إلى JPEG');
    }
    return Uint8List.fromList(
      img.encodeJpg(decoded, quality: quality.clamp(50, 100)),
    );
  }

  static Future<Uint8List> exportDocumentToPdfBytes(
    OfficialDocument document, {
    int dpi = 200,
    List<int>? pageIndices,
  }) async {
    final flowed = TextFlowEngine.reconcile(document);
    final pdf = pw.Document(
      title: flowed.name,
      author: 'استوديو الكتب الرسمية',
    );

    final indices =
        pageIndices ?? List<int>.generate(flowed.pages.length, (i) => i);

    for (final idx in indices) {
      if (idx < 0 || idx >= flowed.pages.length) continue;
      final page = flowed.pages[idx];
      final pngBytes = await exportPageToPngBytes(
        page,
        dpi: dpi,
        pageNumber: idx + 1,
        totalPages: flowed.pages.length,
        showPageNumbers: flowed.showPageNumbers,
        pageNumberFormat: flowed.pageNumberFormat,
      );
      final pdfImage = pw.MemoryImage(pngBytes);
      final format = PdfPageFormat(
        page.widthMm * PdfPageFormat.mm,
        page.heightMm * PdfPageFormat.mm,
      );

      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Image(pdfImage, fit: pw.BoxFit.fill),
          ),
        ),
      );
    }

    return pdf.save();
  }

  static Future<File> saveExportToFile({
    required Uint8List bytes,
    required String filePath,
  }) async {
    final file = File(filePath);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    return file.writeAsBytes(bytes, flush: true);
  }

  /// Resolves the dedicated export folder inside the device's Downloads folder:
  /// `<Downloads>/KutubOfficialStudio`
  static Future<Directory> resolveDownloadsExportDirectory({
    Directory? overrideDownloadsDir,
  }) async {
    Directory? baseDownloads = overrideDownloadsDir;

    if (baseDownloads == null) {
      if (Platform.isAndroid) {
        final publicDownload = Directory('/storage/emulated/0/Download');
        if (await publicDownload.exists()) {
          baseDownloads = publicDownload;
        } else {
          final extDownloads = await getExternalStorageDirectories(
            type: StorageDirectory.downloads,
          );
          if (extDownloads != null && extDownloads.isNotEmpty) {
            baseDownloads = extDownloads.first;
          }
        }
      }

      baseDownloads ??= await getDownloadsDirectory();

      if (baseDownloads == null) {
        final home =
            Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
        if (home != null && home.isNotEmpty) {
          baseDownloads = Directory(p.join(home, 'Downloads'));
        } else {
          final appDocs = await getApplicationDocumentsDirectory();
          baseDownloads = Directory(p.join(appDocs.path, 'Downloads'));
        }
      }
    }

    final exportDir = Directory(
      p.join(baseDownloads.path, downloadsSubfolderName),
    );
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    return exportDir;
  }

  /// Sanitizes a document name for safe cross-platform file saving.
  static String sanitizeFileName(String rawName) =>
      FileNameSanitizer.sanitize(rawName);

  /// Builds the default file name offered by the save dialog.
  static String defaultExportFileName({
    required String documentName,
    required String extension,
    bool withTimestamp = false,
  }) {
    final safeName = sanitizeFileName(documentName);
    final safeExt = FileNameSanitizer.normalizeExtension(extension);
    if (!withTimestamp) return '$safeName.$safeExt';
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return '${safeName}_$stamp.$safeExt';
  }

  /// Shows the native save dialog and writes the bytes to the chosen location.
  ///
  /// * Android: SAF `ACTION_CREATE_DOCUMENT` (a real permission dialog/file
  ///   manager entry — this is the fix for "تم الحفظ" without any file).
  /// * Windows / Linux: native "Save as" dialog.
  /// * Mobile fallback & web: the plugin writes the file for us.
  ///
  /// Returns `null` when the user cancels the dialog.
  static Future<ExportResult?> saveWithDialog({
    required Uint8List bytes,
    required String documentName,
    required String extension,
    String dialogTitle = 'حفظ الملف',
  }) async {
    final fileName =
        defaultExportFileName(documentName: documentName, extension: extension);
    if (saveFileOverride != null) {
      final chosen = await saveFileOverride!(
        dialogTitle: dialogTitle,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [FileNameSanitizer.normalizeExtension(extension)],
        bytes: bytes,
        lockParentWindow: true,
      );
      if (chosen == null) return null;
      // The real plugin either writes the bytes itself (Android SAF/web) or
      // only reports a path (desktop). Mirror both contracts here so tests and
      // future platforms cannot end up with a "saved" file on disk.
      await _persistIfMissing(chosen, bytes);
      return ExportResult(
        filePath: chosen,
        fileName: p.basename(chosen),
        userConfirmed: true,
      );
    }

    final chosenPath = await FilePicker.platform.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: [FileNameSanitizer.normalizeExtension(extension)],
      // The plugin writes these bytes itself on Android/web; on desktop it
      // only returns the target path, which we write below.
      bytes: bytes,
      lockParentWindow: true,
    );
    if (chosenPath == null || chosenPath.trim().isEmpty) return null;

    final lower = chosenPath.toLowerCase();
    final ext = FileNameSanitizer.normalizeExtension(extension);
    final targetPath = lower.endsWith('.$ext') ? chosenPath : '$chosenPath.$ext';

    // Desktop platforms return a path but never write the bytes; Android has
    // already persisted them through the content resolver.
    await _persistIfMissing(targetPath, bytes);

    return ExportResult(
      filePath: targetPath,
      fileName: p.basename(targetPath),
      userConfirmed: true,
    );
  }

  /// Writes [bytes] to [path] unless the platform already wrote a file of the
  /// expected size there. Android/web persist the file inside `saveFile`, so a
  /// matching length means the write is complete and must not be repeated.
  static Future<void> _persistIfMissing(String path, Uint8List bytes) async {
    // Android/web already wrote the bytes inside `saveFile`.
    if (Platform.isAndroid) return;
    final file = File(path);
    if (await file.exists() && await file.length() == bytes.length) return;
    await saveExportToFile(bytes: bytes, filePath: path);
  }

  /// Saves an exported PDF or image exclusively inside `<Downloads>/KutubOfficialStudio/`.
  static Future<File> saveToDownloadsSubfolder({
    required Uint8List bytes,
    required String documentName,
    required String extension,
    Directory? overrideDownloadsDir,
  }) async {
    final exportDir = await resolveDownloadsExportDirectory(
      overrideDownloadsDir: overrideDownloadsDir,
    );
    final fileName = defaultExportFileName(
      documentName: documentName,
      extension: extension,
      withTimestamp: true,
    );
    final targetPath = p.join(exportDir.path, fileName);

    try {
      return await saveExportToFile(bytes: bytes, filePath: targetPath);
    } on FileSystemException {
      // Fallback on restricted Android scoped-storage devices to app-specific Downloads dir
      if (Platform.isAndroid && overrideDownloadsDir == null) {
        final extDownloads = await getExternalStorageDirectories(
          type: StorageDirectory.downloads,
        );
        if (extDownloads != null && extDownloads.isNotEmpty) {
          final fallbackDir = Directory(
            p.join(extDownloads.first.path, downloadsSubfolderName),
          );
          if (!await fallbackDir.exists()) {
            await fallbackDir.create(recursive: true);
          }
          return saveExportToFile(
            bytes: bytes,
            filePath: p.join(fallbackDir.path, fileName),
          );
        }
      }
      rethrow;
    }
  }

  /// Unified entry point used by the export dialog.
  static Future<ExportResult?> export({
    required Uint8List bytes,
    required String documentName,
    required String extension,
    ExportPlacement placement = ExportPlacement.saveAs,
    Directory? overrideDownloadsDir,
  }) async {
    if (placement == ExportPlacement.downloads) {
      final file = await saveToDownloadsSubfolder(
        bytes: bytes,
        documentName: documentName,
        extension: extension,
        overrideDownloadsDir: overrideDownloadsDir,
      );
      return ExportResult(
        filePath: file.path,
        fileName: p.basename(file.path),
        userConfirmed: true,
      );
    }
    return saveWithDialog(
      bytes: bytes,
      documentName: documentName,
      extension: extension,
    );
  }

  static Future<void> printDocument(
    OfficialDocument document, {
    int dpi = 200,
  }) async {
    final pdfBytes = await exportDocumentToPdfBytes(document, dpi: dpi);
    await Printing.layoutPdf(
      name: '${document.name}.pdf',
      onLayout: (_) async => pdfBytes,
    );
  }
}
