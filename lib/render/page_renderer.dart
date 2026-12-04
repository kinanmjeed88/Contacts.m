import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../model/document.dart';

/// Paints document coordinates independently of the editor viewport.
class PageRenderer {
  static void paint(Canvas canvas, LetterPage page, ui.Image? background) {
    canvas.drawRect(Rect.fromLTWH(0, 0, page.width, page.height),
        Paint()..color = Colors.white);
    if (background != null) {
      canvas.drawImageRect(
          background,
          Rect.fromLTWH(
              0, 0, background.width.toDouble(), background.height.toDouble()),
          Rect.fromLTWH(0, 0, page.width, page.height),
          Paint());
    }
    for (final e in page.elements) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(e.x, e.y, e.width, e.height));
      final painter = TextPainter(
          text: TextSpan(
              text: e.text,
              style: TextStyle(
                  color: Colors.black,
                  fontSize: e.fontSize,
                  fontWeight: e.bold ? FontWeight.bold : FontWeight.normal,
                  height: 1.3)),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right)
        ..layout(maxWidth: e.width);
      painter.paint(canvas, Offset(e.x, e.y));
      canvas.restore();
    }
  }

  static Future<ui.Image> render(
      LetterPage page, ui.Image? background, double scale) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    paint(canvas, page, background);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(
          (page.width * scale).round(), (page.height * scale).round());
    } finally {
      picture.dispose();
    }
  }
}

class DocumentPainter extends CustomPainter {
  final LetterPage page;
  final ui.Image? background;
  DocumentPainter(this.page, this.background);
  @override
  void paint(Canvas canvas, Size size) =>
      PageRenderer.paint(canvas, page, background);
  @override
  bool shouldRepaint(covariant DocumentPainter oldDelegate) => true;
}
