import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/document_models.dart';
import '../rendering/document_renderer.dart';

enum ExportFormat { png, jpeg, pdf }

class ExportEngine {
  ExportEngine._();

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
