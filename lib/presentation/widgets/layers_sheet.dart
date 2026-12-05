import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../engine/document/document_controller.dart';
import 'layers_panel.dart';

/// Full-height sheet hosting the layers list.
///
/// The layers button in the editor app bar opens this sheet directly, and
/// selecting a layer closes it so the canvas regains focus immediately.
class LayersSheet extends StatelessWidget {
  final DocumentController controller;

  const LayersSheet({super.key, required this.controller});

  static Future<void> show(
    BuildContext context,
    DocumentController controller,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => LayersSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final height = MediaQuery.of(context).size.height;
    return SizedBox(
      height: height * 0.78,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final count = controller.activePage.elements.length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
                child: Row(
                  children: [
                    Icon(Icons.layers_outlined, size: 18, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      'الطبقات ($count)',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'إغلاق',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: LayersPanel(
                  controller: controller,
                  onElementSelected: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
