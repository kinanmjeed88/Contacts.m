import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import 'frame_renderer.dart';

class DocumentRenderer {
  DocumentRenderer._();

  static final Map<String, ui.Image> _imageCache = {};
  static final Set<String> _pendingLoads = <String>{};
  static final Set<String> _failedLoads = <String>{};

  /// Notifies every `DocumentPagePainter(repaint: cacheRevision)` when an image
  /// finishes decoding, so template cards and the live canvas refresh their
  /// official logos automatically without rebuilding the whole screen.
  static final ValueNotifier<int> cacheRevision = ValueNotifier<int>(0);

  static ui.Image? getCachedImage(String? key) {
    if (key == null) return null;
    final cached = _imageCache[key];
    if (cached != null) return cached;
    _scheduleLoad(key);
    return null;
  }

  static void _scheduleLoad(String cacheKey) {
    if (_pendingLoads.contains(cacheKey) || _failedLoads.contains(cacheKey)) {
      return;
    }
    final isBundled = cacheKey.startsWith('asset:');
    final path = cacheKey.substring(isBundled ? 6 : 5);
    _pendingLoads.add(cacheKey);
    loadImage(path, isBundled: isBundled).then((img) {
      _pendingLoads.remove(cacheKey);
      if (img == null) {
        _failedLoads.add(cacheKey);
      }
    }).catchError((Object error, StackTrace stack) {
      _pendingLoads.remove(cacheKey);
      _failedLoads.add(cacheKey);
      DiagnosticsService.instance.captureError('renderer.image', error, stack);
    });
  }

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
        if (!await file.exists()) {
          _failedLoads.add(cacheKey);
          DiagnosticsService.instance.warning(
            'renderer.image',
            'ملف الصورة غير موجود: $path',
          );
          return null;
        }
        bytes = await file.readAsBytes();
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _imageCache[cacheKey] = frame.image;
      _failedLoads.remove(cacheKey);
      cacheRevision.value++;
      return frame.image;
    } catch (error, stack) {
      _failedLoads.add(cacheKey);
      DiagnosticsService.instance.captureError('renderer.image', error, stack);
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
    TableEditState? tableEditState,
    int pageNumber = 1,
    int totalPages = 1,
    bool showPageNumbers = false,
    PageNumberFormat pageNumberFormat = PageNumberFormat.pageOfTotal,
    bool editorFocusBody = false,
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
      final refImg = getCachedImage(key);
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
      // The table cell that is currently being edited is drawn by the live
      // TextField overlay instead, so skip only that cell below.
      _paintElement(
        canvas,
        el,
        pxPerMm,
        dimForFocus: includeEditorGuides &&
            editorFocusBody &&
            !_isFocusBodyElement(el),
        skipTableCell:
            includeEditorGuides && tableEditState?.elementId == el.id
                ? tableEditState
                : null,
      );
    }

    // 4. Automatic page numbering (official multi-page letters)
    if (showPageNumbers) {
      _paintPageNumber(
        canvas,
        page,
        pxPerMm,
        pageNumber,
        totalPages,
        pageNumberFormat,
      );
    }

    // 5. Editor-only overlays (Grid & Margins)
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

  static bool _isFocusBodyElement(DocElement el) =>
      el.fieldKey == 'body' ||
      el.fieldKey == 'body_continuation' ||
      el.metadata['flowable'] == true;

  static void _paintElement(
    Canvas canvas,
    DocElement el,
    double pxPerMm, {
    TableEditState? skipTableCell,
    bool dimForFocus = false,
  }) {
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

    final effectiveOpacity =
        dimForFocus ? el.opacity * 0.22 : el.opacity;
    if (effectiveOpacity < 1.0) {
      canvas.saveLayer(
        rect.inflate(16),
        Paint()
          ..color =
              Color.fromRGBO(0, 0, 0, effectiveOpacity.clamp(0.0, 1.0)),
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
        _paintTable(canvas, el, rect, pxPerMm, skipCell: skipTableCell);
        break;
      case ElementType.frame:
        FrameRenderer.paint(canvas, el, pxPerMm);
        break;
      case ElementType.image:
        _paintImageElement(canvas, el, rect);
        break;
      case ElementType.group:
      case ElementType.background:
        break;
    }

    if (effectiveOpacity < 1.0) {
      canvas.restore();
    }
    canvas.restore();
  }

  /// Single source of truth for text layout shared by live preview, export,
  /// element auto-fit and the pagination (`TextFlowEngine`) line splitter.
  static TextPainter buildElementTextPainter(
    DocElement el,
    String? text,
    double pxPerMm, {
    double? maxWidthMm,
    int? maxLines,
  }) {
    final s = el.textStyle;
    final widthPx = (maxWidthMm ?? el.width) * pxPerMm;
    return TextPainter(
      text: TextSpan(
        text: text ?? el.text,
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
      maxLines: maxLines,
    )..layout(minWidth: widthPx, maxWidth: widthPx);
  }

  static void _paintText(
    Canvas canvas,
    DocElement el,
    Rect rect,
    double pxPerMm,
  ) {
    final s = el.textStyle;
    if (s.backgroundColorValue != 0) {
      canvas.drawRect(rect, Paint()..color = s.backgroundColor);
    }
    final textPainter = buildElementTextPainter(el, el.visibleText, pxPerMm);
    final maxTextWidth = math.max(textPainter.width, rect.width);
    final centered = (rect.height - textPainter.height) / 2;
    textPainter.paint(
      canvas,
      Offset(
        rect.left + (rect.width - maxTextWidth) / 2,
        rect.top + math.max(0, centered),
      ),
    );
  }

  static void _paintPageNumber(
    Canvas canvas,
    DocPage page,
    double pxPerMm,
    int pageNumber,
    int totalPages,
    PageNumberFormat format,
  ) {
    final label = format.format(pageNumber, totalPages);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 3.1 * pxPerMm,
          color: const Color(0xFF5D4037),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    )..layout();
    final bottomLimitMm =
        (page.heightMm - page.marginBottomMm).clamp(0.0, page.heightMm - 6.0);
    final centerYmm = math.max(
      bottomLimitMm + 2.0 + 3.1,
      page.heightMm - math.max(4.5, page.marginBottomMm / 2),
    );
    final dy = math.min(
      page.heightMm * pxPerMm - tp.height - 1.5 * pxPerMm,
      centerYmm * pxPerMm - tp.height / 2,
    );
    tp.paint(
      canvas,
      Offset((page.widthMm * pxPerMm - tp.width) / 2, dy),
    );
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
    double pxPerMm, {
    TableEditState? skipCell,
  }) {
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final colWidths = el.effectiveTableColWidthsMm();
    final rowHeights = el.effectiveTableRowHeightsMm();

    final borderPaint = Paint()
      ..color = el.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (el.strokeWidthMm * pxPerMm).clamp(0.5, 8.0);

    final headerFill = Paint()
      ..color = el.fillColor.a > 0
          ? el.fillColor
          : const Color(0x140F2744)
      ..style = PaintingStyle.fill;

    // Row band fills (header + zebra stripes keep wide tables readable).
    final headerHeightMm = rowHeights.first;
    canvas.drawRect(
      Rect.fromLTWH(
        rect.left,
        rect.top,
        rect.width,
        headerHeightMm * pxPerMm,
      ),
      headerFill,
    );
    final stripe = Paint()
      ..color = el.strokeColor.withValues(alpha: 0.045)
      ..style = PaintingStyle.fill;
    var accumulated = 0.0;
    for (var r = 1; r < rows; r++) {
      accumulated += rowHeights[r - 1];
      if (r.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left,
            rect.top + accumulated * pxPerMm,
            rect.width,
            rowHeights[r] * pxPerMm,
          ),
          stripe,
        );
      }
    }

    // Grid lines.
    canvas.drawRect(rect, borderPaint);
    var yMm = 0.0;
    for (var r = 1; r < rows; r++) {
      yMm += rowHeights[r - 1];
      final y = rect.top + yMm * pxPerMm;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), borderPaint);
    }
    var xMm = 0.0;
    for (var c = 1; c < cols; c++) {
      xMm += colWidths[c - 1];
      final x = rect.left + xMm * pxPerMm;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), borderPaint);
    }

    // Cell texts — font size adapts to the stored element text size and the
    // whole table grows around the text thanks to the auto-fit routine.
    final paddingPx = el.cellPaddingMm * pxPerMm;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (skipCell != null && skipCell.row == r && skipCell.col == c) {
          continue;
        }
        final text = el.tableCellText(r, c);
        if (text.isEmpty) continue;
        final cellRect = el.tableCellRectMm(r, c);
        final cellPx = Rect.fromLTWH(
          cellRect.left * pxPerMm + paddingPx,
          cellRect.top * pxPerMm + paddingPx / 2,
          math.max(4, cellRect.width * pxPerMm - paddingPx * 2),
          math.max(4, cellRect.height * pxPerMm - paddingPx),
        );
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: el.textStyle.fontFamily,
              fontSize: (el.tableFontSizeMm * pxPerMm).clamp(5.0, 40.0),
              fontWeight: r == 0 ? FontWeight.bold : FontWeight.normal,
              color: el.textStyle.color,
              height: 1.35,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        )..layout(minWidth: cellPx.width, maxWidth: cellPx.width);
        tp.paint(
          canvas,
          Offset(
            cellPx.left,
            cellPx.top + math.max(0, (cellPx.height - tp.height) / 2),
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
    } else if (key != null && _failedLoads.contains(key)) {
      // Only draw a missing-image marker when loading actually failed; while a
      // bundled logo is still decoding we leave the paper clean.
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF90A4AE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }
  }

  /// Renders a DocPage offscreen to a ui.Image at exact export DPI.
  static Future<ui.Image> renderPageToImage(
    DocPage page, {
    int dpi = 200,
    int pageNumber = 1,
    int totalPages = 1,
    bool showPageNumbers = false,
    PageNumberFormat pageNumberFormat = PageNumberFormat.pageOfTotal,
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
      pageNumber: pageNumber,
      totalPages: totalPages,
      showPageNumbers: showPageNumbers,
      pageNumberFormat: pageNumberFormat,
    );

    final picture = recorder.endRecording();
    return picture.toImage(widthPx, heightPx);
  }
}

/// Describes the table cell that is currently open in the in-place editor.
///
/// The renderer skips exactly that cell so the live `TextField` (which floats
/// above the canvas and grows while typing) is the only visible text there.
class TableEditState {
  final String elementId;
  final int row;
  final int col;

  const TableEditState({
    required this.elementId,
    required this.row,
    required this.col,
  });

  @override
  bool operator ==(Object other) =>
      other is TableEditState &&
      other.elementId == elementId &&
      other.row == row &&
      other.col == col;

  @override
  int get hashCode => Object.hash(elementId, row, col);
}

class DocumentPagePainter extends CustomPainter {
  final DocPage page;
  final double pxPerMm;
  final bool includeEditorGuides;
  final bool showGrid;
  final double gridSizeMm;
  final bool showMargins;
  final String? editingElementId;
  final TableEditState? tableEditState;
  final int pageNumber;
  final int totalPages;
  final bool showPageNumbers;
  final PageNumberFormat pageNumberFormat;
  final bool editorFocusBody;

  const DocumentPagePainter({
    required this.page,
    required this.pxPerMm,
    this.includeEditorGuides = false,
    this.showGrid = false,
    this.gridSizeMm = 5.0,
    this.showMargins = false,
    this.editingElementId,
    this.tableEditState,
    this.pageNumber = 1,
    this.totalPages = 1,
    this.showPageNumbers = false,
    this.pageNumberFormat = PageNumberFormat.pageOfTotal,
    this.editorFocusBody = false,
    super.repaint,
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
      tableEditState: tableEditState,
      pageNumber: pageNumber,
      totalPages: totalPages,
      showPageNumbers: showPageNumbers,
      pageNumberFormat: pageNumberFormat,
      editorFocusBody: editorFocusBody,
    );
  }

  @override
  bool shouldRepaint(covariant DocumentPagePainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.pxPerMm != pxPerMm ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.showMargins != showMargins ||
        oldDelegate.editingElementId != editingElementId ||
        oldDelegate.tableEditState != tableEditState ||
        oldDelegate.pageNumber != pageNumber ||
        oldDelegate.totalPages != totalPages ||
        oldDelegate.showPageNumbers != showPageNumbers ||
        oldDelegate.pageNumberFormat != pageNumberFormat ||
        oldDelegate.editorFocusBody != editorFocusBody;
  }
}
