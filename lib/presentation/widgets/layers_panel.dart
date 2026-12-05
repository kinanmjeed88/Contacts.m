import 'package:flutter/material.dart';
import '../../domain/document_models.dart';
import '../../core/theme.dart';
import '../../engine/document/document_controller.dart';

class LayersPanel extends StatelessWidget {
  final DocumentController controller;

  /// When set, the panel is rendered inside a scrollable sheet and must size
  /// itself to its content instead of expanding to the parent height.
  final bool shrinkWrap;

  /// Called after an element is selected (used to close mobile sheets).
  final VoidCallback? onElementSelected;

  const LayersPanel({
    super.key,
    required this.controller,
    this.shrinkWrap = false,
    this.onElementSelected,
  });

  IconData _iconForType(ElementType type) {
    switch (type) {
      case ElementType.text:
        return Icons.text_fields;
      case ElementType.image:
        return Icons.image_outlined;
      case ElementType.shape:
        return Icons.crop_square;
      case ElementType.line:
        return Icons.horizontal_rule;
      case ElementType.table:
        return Icons.table_chart_outlined;
      case ElementType.frame:
        return Icons.filter_none;
      case ElementType.group:
        return Icons.workspaces_outline;
      case ElementType.background:
        return Icons.wallpaper;
    }
  }

  @override
  Widget build(BuildContext context) {
    final elements = controller.activePage.sortedElements.reversed.toList();
    final colors = context.appColors;

    return Column(
      mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.layers_outlined, size: 18),
              const SizedBox(width: 6),
              Text(
                'الطبقات (${elements.length})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: elements.isEmpty
              ? const Center(
                  child: Text(
                    'لا توجد عناصر في هذه الصفحة',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: shrinkWrap,
                  physics: shrinkWrap
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemCount: elements.length,
                  itemBuilder: (context, index) {
                    final el = elements[index];
                    final selected = controller.selectedIds.contains(el.id);
                    return Material(
                      color: selected
                          ? colors.primary.withValues(alpha: 0.1)
                          : Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          controller.selectElement(el.id);
                          onElementSelected?.call();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _iconForType(el.type),
                                size: 16,
                                color: selected
                                    ? colors.primary
                                    : colors.secondaryText,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  el.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: el.visible
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                        : colors.secondaryText,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_upward, size: 15),
                                tooltip: 'تقديم للأمام',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 24,
                                ),
                                onPressed: () =>
                                    controller.bringForward(el.id),
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.arrow_downward, size: 15),
                                tooltip: 'إرسال للخلف',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 24,
                                ),
                                onPressed: () =>
                                    controller.sendBackward(el.id),
                              ),
                              IconButton(
                                icon: Icon(
                                  el.visible
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 15,
                                ),
                                tooltip: el.visible ? 'إخفاء' : 'إظهار',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 24,
                                ),
                                onPressed: () =>
                                    controller.toggleElementVisibility(el.id),
                              ),
                              IconButton(
                                icon: Icon(
                                  el.locked
                                      ? Icons.lock_outline
                                      : Icons.lock_open_outlined,
                                  size: 15,
                                ),
                                tooltip: el.locked ? 'فتح القفل' : 'قفل',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 24,
                                ),
                                onPressed: () =>
                                    controller.toggleElementLock(el.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
