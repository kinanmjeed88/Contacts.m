import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/document_models.dart';

/// Paints the ten decorative official frames.
///
/// Frames are resolution independent: every ornament is expressed as a ratio of
/// the frame rectangle, therefore a frame can be resized freely from any edge
/// (and from any corner) without breaking its proportions, and the same code
/// produces identical output in the live canvas and at 300 DPI in the PDF.
class FrameRenderer {
  FrameRenderer._();

  /// Human readable labels for the frame gallery.
  static const Map<FrameKind, String> labels = {
    FrameKind.doubleLine: 'إطار مزدوج رسمي',
    FrameKind.ornateCorners: 'إطار بزوايا زخرفية',
    FrameKind.roundedSoft: 'إطار حواف ناعمة',
    FrameKind.goldDouble: 'إطار ذهبي مزدوج',
    FrameKind.georgian: 'إطار جورجي متشابك',
    FrameKind.dhaka: 'إطار دكا زخرفي',
    FrameKind.scallops: 'إطار أصداف مقوسة',
    FrameKind.ribbonCorners: 'إطار شرائط الزوايا',
    FrameKind.guilloche: 'إطار جدلة هندسية',
    FrameKind.minimalThin: 'إطار رفيع بسيط',
  };

  static const List<FrameKind> gallery = [
    FrameKind.doubleLine,
    FrameKind.ornateCorners,
    FrameKind.roundedSoft,
    FrameKind.goldDouble,
    FrameKind.georgian,
    FrameKind.dhaka,
    FrameKind.scallops,
    FrameKind.ribbonCorners,
    FrameKind.guilloche,
    FrameKind.minimalThin,
  ];

  static void paint(Canvas canvas, DocElement el, double pxPerMm) {
    final rect = Rect.fromLTWH(
      el.x * pxPerMm,
      el.y * pxPerMm,
      el.width * pxPerMm,
      el.height * pxPerMm,
    );
    if (rect.width <= 2 || rect.height <= 2) return;
    paintRect(canvas, rect, el.frameKind, pxPerMm, el);
  }

  /// Paints a frame inside an arbitrary rectangle; used by the canvas, the
  /// exporter and the frame-picker thumbnails (with a synthetic element).
  static void paintRect(
    Canvas canvas,
    Rect rect,
    FrameKind kind,
    double pxPerMm,
    DocElement style,
  ) {
    final strokeW = (style.strokeWidthMm * pxPerMm).clamp(0.6, 12.0);
    final main = Paint()
      ..color = style.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    final thin = Paint()
      ..color = style.strokeColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.45).clamp(0.5, 6.0);
    final gap = (style.frameInnerGapMm * pxPerMm).clamp(strokeW, rect.shortestSide / 6);

    switch (kind) {
      case FrameKind.doubleLine:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width > 2 && inner.height > 2) {
          canvas.drawRect(inner, thin);
        }
        break;

      case FrameKind.ornateCorners:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width > 2 && inner.height > 2) {
          canvas.drawRect(inner, thin);
        }
        _cornerSquares(canvas, rect, style, pxPerMm);
        break;

      case FrameKind.roundedSoft:
        final radius = Radius.circular(
          (rect.shortestSide * 0.035).clamp(4.0, 28.0),
        );
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), main);
        final inner = rect.deflate(gap * 1.4);
        if (inner.width > 2 && inner.height > 2) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              inner,
              Radius.circular((radius.x * 0.6).clamp(2.0, 18.0)),
            ),
            thin,
          );
        }
        break;

      case FrameKind.goldDouble:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width > 2 && inner.height > 2) {
          canvas.drawRect(inner, main);
        }
        final inner2 = rect.deflate(gap * 2.1);
        if (inner2.width > 2 && inner2.height > 2) {
          canvas.drawRect(inner2, thin);
        }
        _cornerSquares(canvas, rect, style, pxPerMm, sizeFactor: 0.8);
        break;

      case FrameKind.georgian:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width <= 6 || inner.height <= 6) break;
        canvas.drawRect(inner, thin);
        _georgianTeeth(canvas, inner, style, pxPerMm);
        break;

      case FrameKind.dhaka:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width <= 6 || inner.height <= 6) break;
        canvas.drawRect(inner, thin);
        _dhakaDiamonds(canvas, rect.deflate(gap * 0.5), style);
        break;

      case FrameKind.scallops:
        _scallops(canvas, rect, style, pxPerMm);
        break;

      case FrameKind.ribbonCorners:
        canvas.drawRect(rect, main);
        _ribbonCorners(canvas, rect, style, pxPerMm);
        break;

      case FrameKind.guilloche:
        canvas.drawRect(rect, main);
        final inner = rect.deflate(gap);
        if (inner.width <= 6 || inner.height <= 6) break;
        canvas.drawRect(inner, thin);
        _guilloche(canvas, inner, style);
        break;

      case FrameKind.minimalThin:
        final hairline = Paint()
          ..color = style.strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = (strokeW * 0.55).clamp(0.5, 3.0);
        canvas.drawRect(rect, hairline);
        break;
    }
  }

  static void _cornerSquares(
    Canvas canvas,
    Rect rect,
    DocElement style,
    double pxPerMm, {
    double sizeFactor = 1.0,
  }) {
    final size = (rect.shortestSide * 0.06).clamp(5.0, 26.0) * sizeFactor;
    final fill = Paint()..color = style.strokeColor;
    final innerGap = size * 0.28;
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final pt in [
      rect.topLeft,
      Offset(rect.right - size, rect.top),
      Offset(rect.left, rect.bottom - size),
      Offset(rect.right - size, rect.bottom - size),
    ]) {
      canvas.drawRect(Rect.fromLTWH(pt.dx, pt.dy, size, size), fill);
      // Knock out a small square so the ornament reads as a frame corner.
      canvas.saveLayer(Rect.fromLTWH(pt.dx, pt.dy, size, size), Paint());
      canvas.drawRect(
        Rect.fromLTWH(
          pt.dx + innerGap,
          pt.dy + innerGap,
          size - innerGap * 2,
          size - innerGap * 2,
        ),
        clear,
      );
      canvas.restore();
    }
  }

  static void _georgianTeeth(
    Canvas canvas,
    Rect inner,
    DocElement style,
    double pxPerMm,
  ) {
    final paint = Paint()
      ..color = style.strokeColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (style.strokeWidthMm * pxPerMm * 0.5).clamp(0.5, 4.0);
    final step = (inner.shortestSide * 0.045).clamp(4.0, 18.0);
    final depth = step * 0.6;
    // Alternating tooth pattern along all four edges.
    for (double x = inner.left + step; x < inner.right - step; x += step) {
      canvas.drawLine(
        Offset(x, inner.top),
        Offset(x + step / 2, inner.top + depth),
        paint,
      );
      canvas.drawLine(
        Offset(x + step / 2, inner.top + depth),
        Offset(x + step, inner.top),
        paint,
      );
      canvas.drawLine(
        Offset(x, inner.bottom),
        Offset(x + step / 2, inner.bottom - depth),
        paint,
      );
      canvas.drawLine(
        Offset(x + step / 2, inner.bottom - depth),
        Offset(x + step, inner.bottom),
        paint,
      );
    }
    for (double y = inner.top + step; y < inner.bottom - step; y += step) {
      canvas.drawLine(
        Offset(inner.left, y),
        Offset(inner.left + depth, y + step / 2),
        paint,
      );
      canvas.drawLine(
        Offset(inner.left + depth, y + step / 2),
        Offset(inner.left, y + step),
        paint,
      );
      canvas.drawLine(
        Offset(inner.right, y),
        Offset(inner.right - depth, y + step / 2),
        paint,
      );
      canvas.drawLine(
        Offset(inner.right - depth, y + step / 2),
        Offset(inner.right, y + step),
        paint,
      );
    }
  }

  static void _dhakaDiamonds(Canvas canvas, Rect rect, DocElement style) {
    final paint = Paint()
      ..color = style.strokeColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    final step = (rect.shortestSide * 0.08).clamp(6.0, 26.0);
    final r = step / 2.3;
    for (double y = rect.top + step / 2; y < rect.bottom; y += step) {
      for (double x = rect.left + step / 2; x < rect.right; x += step) {
        final path = Path()
          ..moveTo(x, y - r)
          ..lineTo(x + r, y)
          ..lineTo(x, y + r)
          ..lineTo(x - r, y)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  static void _scallops(
    Canvas canvas,
    Rect rect,
    DocElement style,
    double pxPerMm,
  ) {
    final main = Paint()
      ..color = style.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (style.strokeWidthMm * pxPerMm).clamp(0.6, 8.0);
    final band = (rect.shortestSide * 0.03).clamp(4.0, 16.0);
    final radius = band * 1.35;
    // Outer rounded frame.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      main,
    );
    // Inner scallops chain along each edge.
    final step = radius * 2.1;
    for (double x = rect.left + step / 2;
        x < rect.right - step / 4;
        x += step) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, rect.top), radius: radius),
        0,
        math.pi,
        false,
        main,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, rect.bottom), radius: radius),
        math.pi,
        math.pi,
        false,
        main,
      );
    }
    for (double y = rect.top + step / 2;
        y < rect.bottom - step / 4;
        y += step) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(rect.left, y), radius: radius),
        -math.pi / 2,
        math.pi,
        false,
        main,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(rect.right, y), radius: radius),
        math.pi / 2,
        math.pi,
        false,
        main,
      );
    }
  }

  static void _ribbonCorners(
    Canvas canvas,
    Rect rect,
    DocElement style,
    double pxPerMm,
  ) {
    final size = (rect.shortestSide * 0.13).clamp(10.0, 46.0);
    final paint = Paint()
      ..color = style.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (style.strokeWidthMm * pxPerMm * 1.6).clamp(0.8, 8.0)
      ..strokeJoin = StrokeJoin.miter;
    final fillPaint = Paint()..color = style.strokeColor.withValues(alpha: 0.12);

    void corner(Offset origin, double sx, double sy) {
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(origin.dx + sx * size, origin.dy)
        ..lineTo(origin.dx + sx * size * 0.55, origin.dy + sy * size * 0.18)
        ..lineTo(origin.dx + sx * size * 0.18, origin.dy + sy * size * 0.55)
        ..lineTo(origin.dx, origin.dy + sy * size)
        ..close();
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, paint);
    }

    corner(rect.topLeft, 1, 1);
    corner(rect.topRight, -1, 1);
    corner(rect.bottomLeft, 1, -1);
    corner(rect.bottomRight, -1, -1);
  }

  static void _guilloche(Canvas canvas, Rect inner, DocElement style) {
    final paint = Paint()
      ..color = style.strokeColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (inner.shortestSide * 0.006).clamp(0.5, 3.0);
    final amplitude = (inner.shortestSide * 0.018).clamp(1.5, 8.0);
    final step = amplitude * 3.4;

    void wave(Offset start, Offset end, bool horizontal) {
      final length = horizontal ? (end.dx - start.dx) : (end.dy - start.dy);
      if (length.abs() < 1) return;
      final path = Path()..moveTo(start.dx, start.dy);
      final segments = (length / step).ceil().clamp(1, 400);
      for (var i = 0; i < segments; i++) {
        final point = (double t) => horizontal
            ? Offset(start.dx + length * t, start.dy)
            : Offset(start.dx, start.dy + length * t);
        final sign = i.isEven ? 1.0 : -1.0;
        final mid = horizontal
            ? Offset(
                start.dx + length * (i + 0.5) / segments,
                start.dy + amplitude * sign,
              )
            : Offset(
                start.dx + amplitude * sign,
                start.dy + length * (i + 0.5) / segments,
              );
        final from = point(i / segments);
        final to = point((i + 1) / segments);
        path.quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy);
        if (from == to) break;
      }
      canvas.drawPath(path, paint);
    }

    wave(inner.topLeft, inner.topRight, true);
    wave(inner.bottomLeft, inner.bottomRight, true);
    wave(inner.topLeft, inner.bottomLeft, false);
    wave(inner.topRight, inner.bottomRight, false);
  }
}
