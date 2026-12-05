import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../domain/document_models.dart';

class DocumentRenderer {
  DocumentRenderer._();

  static final Map<String, ui.Image> _imageCache = {};

  static ui.Image? getCachedImage(String? key) =>
      key == null ? null : _imageCache[key];

  static Future<ui.Image?> loadImage(
    String path, {
    required bool isBundled,
  }) async {
    final cacheKey = '${isBundled ? "asset:" : "file:"}$path';
    if (_imageCache.containsKey(cacheKey)) {
      return _imageCache[cacheKey];
    }
    try {
      Uint8List bytes;
      if (isBundled) {
        final data = await rootBundle.load(path);
        bytes = data.buffer.asUint8List();
      } else {
        final file = File(path);
        if (!await file.exists()) return null;
        bytes = await file.readAsBytes();
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _imageCache[cacheKey] = frame.image;
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  static Future<void> preloadPageImages(DocPage page) async {
    if (page.referenceImagePath != null && page.showReferenceOverlay) {
      await loadImage(
        page.referenceImagePath!,
        isBundled: page.referenceIsBundled,
      );
    }
    for (final el in page.elements) {
      if (el.type == ElementType.image && el.imagePath != null) {
        await loadImage(el.imagePath!, isBundled: el.isBundledAsset);
      }
    }
  }

  /// Unified rendering logic shared between Live Preview and Export Engine.
  static void paintPage(
    Canvas canvas,
    DocPage page,
    double pxPerMm, {
    bool includeEditorGuides = false,
    bool showGrid = false,
    double gridSizeMm = 5.0,
    bool showMargins = false,
    String? editingElementId,
  }) {
    final pageWidthPx = page.widthMm * pxPerMm;
    final pageHeightPx = page.heightMm * pxPerMm;
    final pageRect = Rect.fromLTWH(0, 0, pageWidthPx, pageHeightPx);

    canvas.save();
    canvas.clipRect(pageRect);

    // 1. Page Background
    canvas.drawRect(
      pageRect,
      Paint()..color = page.backgroundColor,
    );

    // 2. Reference Overlay Image (when enabled)
    if (page.showReferenceOverlay && page.referenceImagePath != null) {
      final key =
          '${page.referenceIsBundled ? "asset:" : "file:"}${page.referenceImagePath!}';
      final refImg = _imageCache[key];
      if (refImg != null) {
        paintImage(
          canvas: canvas,
          rect: pageRect,
          image: refImg,
          fit: BoxFit.contain,
          opacity: page.referenceOpacity.clamp(0.05, 1.0),
        );
      }
    }

    // 3. Elements sorted by zIndex
    for (final el in page.sortedElements) {
      if (!el.visible) continue;
      if (includeEditorGuides && el.id == editingElementId) {
        continue; // Rendered by live TextField overlay
      }
      _paintElement(canvas, el, pxPerMm);
    }

    // 4. Editor-only overlays (Grid & Margins)
    if (includeEditorGuides) {
      if (showGrid && gridSizeMm > 0) {
        final gridPaint = Paint()
          ..color = const Color(0x220F2744)
          ..strokeWidth = 0.6;
        for (double x = gridSizeMm; x < page.widthMm; x += gridSizeMm) {
          final xp = x * pxPerMm;
          canvas.drawLine(Offset(xp, 0), Offset(xp, pageHeightPx), gridPaint);
        }
        for (double y = gridSizeMm; y < page.heightMm; y += gridSizeMm) {
          final yp = y * pxPerMm;
          canvas.drawLine(Offset(0, yp), Offset(pageWidthPx, yp), gridPaint);
        }
      }

      if (showMargins) {
        final marginRect = Rect.fromLTRB(
          page.marginLeftMm * pxPerMm,
          page.marginTopMm * pxPerMm,
          (page.widthMm - page.marginRightMm) * pxPerMm,
          (page.heightMm - page.marginBottomMm) * pxPerMm,
        );
        final marginPaint = Paint()
          ..color = const Color(0x441976D2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        canvas.drawRect(marginRect, marginPaint);
      }
    }

    canvas.restore();
  }

  static void _paintElement(Canvas canvas, DocElement el, double pxPerMm) {
    final rect = Rect.fromLTWH(
      el.x * pxPerMm,
      el.y * pxPerMm,
      el.width * pxPerMm,
      el.height * pxPerMm,
    );

    canvas.save();
    if (el.rotation != 0) {
      final center = rect.center;
      canvas.translate(center.dx, center.dy);
      canvas.rotate(el.rotation * math.pi / 180.0);
      canvas.translate(-center.dx, -center.dy);
    }

    if (el.opacity < 1.0) {
      canvas.saveLayer(
        rect.inflate(16),
        Paint()..color = Color.fromRGBO(0, 0, 0, el.opacity.clamp(0.0, 1.0)),
      );
    }

    switch (el.type) {
      case ElementType.text:
        _paintText(canvas, el, rect, pxPerMm);
        break;
      case ElementType.shape:
        _paintShape(canvas, el, rect, pxPerMm);
        break;
      case ElementType.line:
        _paintLine(canvas, el, rect, pxPerMm);
        break;
      case ElementType.table:
        _paintTable(canvas, el, rect, pxPerMm);
        break;
      case ElementType.image:
        _paintImageElement(canvas, el, rect);
        break;
      case ElementType.group:
      case ElementType.background:
        break;
    }

    if (el.opacity < 1.0) {
      canvas.restore();
    }
    canvas.restore();
  }

  static void _paintText(
    Canvas canvas,
    DocElement el,
    Rect rect,
    double pxPerMm,
  ) {
    final s = el.textStyle;
    final textPainter = TextPainter(
      text: TextSpan(
        text: el.text,
        style: TextStyle(
          fontFamily: s.fontFamily,
          fontSize: s.fontSizeMm * pxPerMm,
          fontWeight: s.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: s.italic ? FontStyle.italic : FontStyle.normal,
          decoration:
              s.underline ? TextDecoration.underline : TextDecoration.none,
          color: s.color,
          height: s.lineHeight,
          letterSpacing: s.letterSpacing,
        ),
      ),
      textAlign: s.flutterTextAlign,
      textDirection: s.isRtl ? TextDirection.rtl : TextDirection.ltr,
    );
    textPainter.layout(minWidth: rect.width, maxWidth: rect.width);
    textPainter.paint(canvas, rect.topLeft);
  }

  static void _paintLine(
    Canvas canvas,
    DocElement el,
    Rect rect,
    double pxPerMm,
  ) {
    final paint = Paint()
      ..color = el.strokeColor
      ..strokeWidth = (el.strokeWidthMm * pxPerMm).clamp(0.5, 20.0)
      ..strokeCap = StrokeCap.square;
    final cy = rect.center.dy;
    canvas.drawLine(Offset(rect.left, cy), Offset(rect.right, cy), paint);
  }

  static void _paintShape(
    Canvas canvas,
    DocElement el,
    Rect rect,
    double pxPerMm,
  ) {
    final strokeWidth = (el.strokeWidthMm * pxPerMm).clamp(0.5, 20.0);
    final fillPaint = Paint()
      ..color = el.fillColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = el.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    switch (el.shapeKind) {
      case ShapeKind.rectangle:
        if (el.fillColor.a > 0) canvas.drawRect(rect, fillPaint);
        canvas.drawRect(rect, strokePaint);
        break;
      case ShapeKind.roundedRect:
        final rrect = RRect.fromRectAndRadius(
          rect,
          Radius.circular(el.cornerRadiusMm * pxPerMm),
        );
        if (el.fillColor.a > 0) canvas.drawRRect(rrect, fillPaint);
        canvas.drawRRect(rrect, strokePaint);
        break;
      case ShapeKind.oval:
        if (el.fillColor.a > 0) canvas.drawOval(rect, fillPaint);
        canvas.drawOval(rect, strokePaint);
        break;
      case ShapeKind.doubleFrame:
        canvas.drawRect(rect, strokePaint);
        final inner = rect.deflate(1.6 * pxPerMm);
        canvas.drawRect(
          inner,
          strokePaint..strokeWidth = (strokeWidth * 0.5).clamp(0.5, 10.0),
        );
        break;
      case ShapeKind.ornateFrame:
        canvas.drawRect(rect, strokePaint);
        final inner = rect.deflate(2.0 * pxPerMm);
        canvas.drawRect(
          inner,
          strokePaint..strokeWidth = (strokeWidth * 0.55).clamp(0.5, 10.0),
        );
        // Decorative corner squares inspired by Iraqi Ministry of Education frames
        final cornerSize = 4.2 * pxPerMm;
        final cornerFill = Paint()..color = el.strokeColor;
        for (final pt in [
          rect.topLeft,
          Offset(rect.right - cornerSize, rect.top),
          Offset(rect.left, rect.bottom - cornerSize),
          Offset(rect.right - cornerSize, rect.bottom - cornerSize),
        ]) {
          canvas.drawRect(
            Rect.fromLTWH(pt.dx, pt.dy, cornerSize, cornerSize),
            cornerFill,
          );
          canvas.drawRect(
            Rect.fromLTWH(
              pt.dx + cornerSize * 0.25,
              pt.dy + cornerSize * 0.25,
              cornerSize * 0.5,
              cornerSize * 0.5,
            ),
            Paint()..color = Colors.white,
          );
        }
        break;
      case ShapeKind.curvedBanner:
        final path = Path()
          ..moveTo(rect.left, rect.top)
          ..lineTo(rect.right, rect.top)
          ..lineTo(rect.right, rect.bottom - rect.height * 0.25)
          ..quadraticBezierTo(
            rect.center.dx,
            rect.bottom + rect.height * 0.25,
            rect.left,
            rect.bottom - rect.height * 0.25,
          )
          ..close();
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
        break;
      case ShapeKind.emblemSeal:
        final radius = math.min(rect.width, rect.height) / 2;
        final center = rect.center;
        if (el.fillColor.a > 0) {
          canvas.drawCircle(center, radius, fillPaint);
        }
        canvas.drawCircle(center, radius, strokePaint);
        canvas.drawCircle(
          center,
          radius * 0.84,
          strokePaint..strokeWidth = (strokeWidth * 0.5).clamp(0.5, 8.0),
        );
        if (el.text.isNotEmpty) {
          final tp = TextPainter(
            text: TextSpan(
              text: el.text,
              style: TextStyle(
                fontFamily: 'ArabicSerif',
                fontSize: (radius * 0.28).clamp(6.0, 28.0),
                fontWeight: FontWeight.bold,
                color: el.strokeColor,
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
          )..layout(maxWidth: radius * 1.5);
          tp.paint(
            canvas,
            Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
          );
        }
        break;
    }
  }

  static void _paintTable(
    Canvas canvas,
    DocElement el,
    Rect rect,
    double pxPerMm,
  ) {
    final rows = el.tableRows.clamp(1, 50);
    final cols = el.tableCols.clamp(1, 20);
    final rowH = rect.height / rows;
    final colW = rect.width / cols;

    final borderPaint = Paint()
      ..color = el.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (el.strokeWidthMm * pxPerMm).clamp(0.5, 8.0);

    final headerFill = Paint()
      ..color = const Color(0x140F2744)
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top, rect.width, rowH),
      headerFill,
    );
    canvas.drawRect(rect, borderPaint);

    for (int r = 1; r < rows; r++) {
      final y = rect.top + r * rowH;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), borderPaint);
    }
    for (int c = 1; c < cols; c++) {
      final x = rect.left + c * colW;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), borderPaint);
    }

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final text = (r < el.tableData.length && c < el.tableData[r].length)
            ? el.tableData[r][c]
            : '';
        if (text.isEmpty) continue;
        final cellRect = Rect.fromLTWH(
          rect.left + c * colW + 1.5 * pxPerMm,
          rect.top + r * rowH + 1.0 * pxPerMm,
          (colW - 3.0 * pxPerMm).clamp(4.0, rect.width),
          (rowH - 2.0 * pxPerMm).clamp(4.0, rect.height),
        );
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: el.textStyle.fontFamily,
              fontSize: (3.4 * pxPerMm).clamp(6.0, 24.0),
              fontWeight: r == 0 ? FontWeight.bold : FontWeight.normal,
              color: el.textStyle.color,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          maxLines: 3,
          ellipsis: '…',
        )..layout(minWidth: cellRect.width, maxWidth: cellRect.width);
        tp.paint(
          canvas,
          Offset(
            cellRect.left,
            cellRect.top + math.max(0, (cellRect.height - tp.height) / 2),
          ),
        );
      }
    }
  }

  static void _paintImageElement(Canvas canvas, DocElement el, Rect rect) {
    final key =
        el.imagePath == null
            ? null
            : '${el.isBundledAsset ? "asset:" : "file:"}${el.imagePath!}';
    final img = getCachedImage(key);
    if (img != null) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: img,
        fit: BoxFit.contain,
      );
    } else {
      final placeholderPaint = Paint()
        ..color = const Color(0xFFE3E8EF)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, placeholderPaint);
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF90A4AE)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  /// Renders a DocPage offscreen to a ui.Image at exact export DPI.
  static Future<ui.Image> renderPageToImage(
    DocPage page, {
    int dpi = 200,
  }) async {
    await preloadPageImages(page);
    final pxPerMm = AppConstants.mmToPxAtDpi(1.0, dpi);
    final widthPx = (page.widthMm * pxPerMm).round().clamp(1, 6000);
    final heightPx = (page.heightMm * pxPerMm).round().clamp(1, 8000);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, widthPx.toDouble(), heightPx.toDouble()),
    );

    paintPage(
      canvas,
      page,
      pxPerMm,
      includeEditorGuides: false,
    );

    final picture = recorder.endRecording();
    return picture.toImage(widthPx, heightPx);
  }
}

class DocumentPagePainter extends CustomPainter {
  final DocPage page;
  final double pxPerMm;
  final bool includeEditorGuides;
  final bool showGrid;
  final double gridSizeMm;
  final bool showMargins;
  final String? editingElementId;

  const DocumentPagePainter({
    required this.page,
    required this.pxPerMm,
    this.includeEditorGuides = false,
    this.showGrid = false,
    this.gridSizeMm = 5.0,
    this.showMargins = false,
    this.editingElementId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    DocumentRenderer.paintPage(
      canvas,
      page,
      pxPerMm,
      includeEditorGuides: includeEditorGuides,
      showGrid: showGrid,
      gridSizeMm: gridSizeMm,
      showMargins: showMargins,
      editingElementId: editingElementId,
    );
  }

  @override
  bool shouldRepaint(covariant DocumentPagePainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.pxPerMm != pxPerMm ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.showMargins != showMargins ||
        oldDelegate.editingElementId != editingElementId;
  }
}
