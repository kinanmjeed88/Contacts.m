import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/rendering/frame_renderer.dart';

/// Gallery of the ten decorative official frames.
///
/// Choosing a frame inserts it at page margins and selects it, so the free-form
/// resize handles are immediately available.
/// Helper kept in the same file so the properties panel can launch the gallery
/// without importing the dialog implementation everywhere.
class FramePickerDialogLauncher {
  FramePickerDialogLauncher._();

  static Future<void> open(
    BuildContext context,
    DocumentController controller,
  ) =>
      FramePickerDialog.show(context, controller);
}

class FramePickerDialog extends StatelessWidget {
  final DocumentController controller;

  const FramePickerDialog({super.key, required this.controller});

  static Future<void> show(
    BuildContext context,
    DocumentController controller,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => FramePickerDialog(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final page = controller.activePage;
    final m = page.marginLeftMm;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.filter_none, size: 20),
          SizedBox(width: 8),
          Expanded(child: Text('مكتبة الإطارات الرسمية (10 إطارات)')),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'اضغط على الإطار لإضافته إلى الصفحة، ثم كبّر أو صغّر بحرية من أي زاوية أو حافة.',
                style: TextStyle(fontSize: 12, color: colors.secondaryText),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 170,
                  childAspectRatio: 0.85,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: FrameRenderer.gallery.length,
                itemBuilder: (context, index) {
                  final kind = FrameRenderer.gallery[index];
                  return _FrameCard(
                    kind: kind,
                    index: index + 1,
                    onTap: () {
                      Navigator.of(context).pop();
                      controller.addFrameElement(
                        frameKind: kind,
                        name: 'إطار ${index + 1} — ${FrameRenderer.labels[kind]}',
                        x: m,
                        y: page.marginTopMm,
                        width: page.widthMm - 2 * m,
                        height: page.heightMm - 2 * page.marginTopMm,
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}

class _FrameCard extends StatelessWidget {
  final FrameKind kind;
  final int index;
  final VoidCallback onTap;

  const _FrameCard({
    required this.kind,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: colors.subtleFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.72,
                child: CustomPaint(
                  painter: _FrameThumbPainter(kind, colors.primary),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              FrameRenderer.labels[kind] ?? 'إطار',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
            Text(
              'إطار $index',
              style: TextStyle(fontSize: 10, color: colors.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrameThumbPainter extends CustomPainter {
  final FrameKind kind;
  final Color ink;

  _FrameThumbPainter(this.kind, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    FrameRenderer.paintRect(
      canvas,
      rect,
      kind,
      3.2,
      DocElement(
        id: 'thumb',
        name: 'thumb',
        type: ElementType.frame,
        x: 0,
        y: 0,
        width: size.width / 3.2,
        height: size.height / 3.2,
        frameKind: kind,
        strokeColorValue: _argb(ink),
        strokeWidthMm: 0.8,
        frameInnerGapMm: 2.4,
      ),
    );
  }

  static int _argb(Color c) {
    final a = (c.a * 255.0).round().clamp(0, 255);
    final r = (c.r * 255.0).round().clamp(0, 255);
    final g = (c.g * 255.0).round().clamp(0, 255);
    final b = (c.b * 255.0).round().clamp(0, 255);
    return (a << 24) | (r << 16) | (g << 8) | b;
  }

  @override
  bool shouldRepaint(covariant _FrameThumbPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.ink != ink;
}
