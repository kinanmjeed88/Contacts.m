import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/document_models.dart';
import '../rendering/document_renderer.dart';

enum ExportFormat { png, jpeg, pdf }

class ExportEngine {
  ExportEngine._();

  /// Dedicated folder created exclusively inside the system Downloads folder.
  static const String downloadsSubfolderName = 'KutubOfficialStudio';

  static Future<Uint8List> exportPageToPngBytes(
    DocPage page, {
    int dpi = 200,
  }) async {
    final uiImage = await DocumentRenderer.renderPageToImage(page, dpi: dpi);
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
  }) async {
    final pngBytes = await exportPageToPngBytes(page, dpi: dpi);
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
    final pdf = pw.Document(
      title: document.name,
      author: 'استوديو الكتب الرسمية',
    );

    final indices = pageIndices ??
        List<int>.generate(document.pages.length, (i) => i);

    for (final idx in indices) {
      if (idx < 0 || idx >= document.pages.length) continue;
      final page = document.pages[idx];
      final pngBytes = await exportPageToPngBytes(page, dpi: dpi);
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
        final home = Platform.environment['USERPROFILE'] ??
            Platform.environment['HOME'];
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
  static String sanitizeFileName(String rawName) {
    final cleaned = rawName
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'official_document' : cleaned;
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
    final safeName = sanitizeFileName(documentName);
    final safeExt = extension.replaceFirst(RegExp(r'^\.'), '').toLowerCase();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final targetPath = p.join(exportDir.path, '${safeName}_$timestamp.$safeExt');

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
          final fallbackPath = p.join(
            fallbackDir.path,
            '${safeName}_$timestamp.$safeExt',
          );
          return saveExportToFile(bytes: bytes, filePath: fallbackPath);
        }
      }
      rethrow;
    }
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
