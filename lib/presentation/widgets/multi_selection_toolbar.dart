import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../engine/document/document_controller.dart';

/// Alignment & arrangement strip shown whenever two or more elements are
/// selected (via marquee drag, Ctrl/Shift+click, group selection or Ctrl+A).
class MultiSelectionToolbar extends StatefulWidget {
  final DocumentController controller;
  final VoidCallback? onOpenInspector;

  const MultiSelectionToolbar({
    super.key,
    required this.controller,
    this.onOpenInspector,
  });

  @override
  State<MultiSelectionToolbar> createState() => _MultiSelectionToolbarState();
}

class _MultiSelectionToolbarState extends State<MultiSelectionToolbar> {
  AlignmentTarget _target = AlignmentTarget.selectionBounds;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final colors = context.appColors;
    final selectedCount = ctrl.selectedIds.length;
    final movableCount =
        ctrl.selectedElements.where((e) => !e.locked).length;
    final hasGroup = ctrl.selectedElements.any((e) => e.groupId != null);

    void align(AlignmentAction action) =>
        ctrl.alignSelected(action, target: _target);

    return Container(
      key: const ValueKey('multi-selection-toolbar'),
      height: 48,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                '$selectedCount عناصر محددة',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
              ),
            ),
          ),
          Center(
            child: SegmentedButton<AlignmentTarget>(
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 11),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: AlignmentTarget.selectionBounds,
                  label: Text('للتحديد'),
                  icon: Icon(Icons.select_all, size: 15),
                ),
                ButtonSegment(
                  value: AlignmentTarget.pageMargins,
                  label: Text('للصفحة'),
                  icon: Icon(Icons.crop_free, size: 15),
                ),
              ],
              selected: {_target},
              onSelectionChanged: (s) => setState(() => _target = s.first),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),
          _icon(Icons.align_horizontal_right, 'محاذاة لليمين',
              () => align(AlignmentAction.right)),
          _icon(Icons.align_horizontal_center, 'توسيط أفقي',
              () => align(AlignmentAction.centerH)),
          _icon(Icons.align_horizontal_left, 'محاذاة لليسار',
              () => align(AlignmentAction.left)),
          _icon(Icons.align_vertical_top, 'محاذاة للأعلى',
              () => align(AlignmentAction.top)),
          _icon(Icons.align_vertical_center, 'توسيط عمودي',
              () => align(AlignmentAction.centerV)),
          _icon(Icons.align_vertical_bottom, 'محاذاة للأسفل',
              () => align(AlignmentAction.bottom)),
          const VerticalDivider(indent: 8, endIndent: 8),
          _icon(
            Icons.horizontal_distribute,
            'توزيع أفقي بمسافات متساوية (3 عناصر فأكثر)',
            movableCount >= 3
                ? () => ctrl.distributeSelected(DistributeAxis.horizontal)
                : null,
          ),
          _icon(
            Icons.vertical_distribute,
            'توزيع عمودي بمسافات متساوية (3 عناصر فأكثر)',
            movableCount >= 3
                ? () => ctrl.distributeSelected(DistributeAxis.vertical)
                : null,
          ),
          _icon(
            Icons.swap_horiz,
            'مطابقة العرض مع العنصر الأول',
            movableCount >= 2
                ? () => ctrl.matchSelectedSize(width: true)
                : null,
          ),
          _icon(
            Icons.swap_vert,
            'مطابقة الارتفاع مع العنصر الأول',
            movableCount >= 2
                ? () => ctrl.matchSelectedSize(width: false, height: true)
                : null,
          ),
          const VerticalDivider(indent: 8, endIndent: 8),
          _icon(
            Icons.workspaces_outline,
            'تجميع (Ctrl+G)',
            ctrl.groupSelected,
          ),
          _icon(
            Icons.layers_clear_outlined,
            'فك التجميع (Ctrl+Shift+G)',
            hasGroup ? ctrl.ungroupSelected : null,
          ),
          _icon(Icons.copy, 'تكرار (Ctrl+D)', ctrl.duplicateSelected),
          _icon(
            Icons.delete_outline,
            'حذف المحدد',
            movableCount > 0 ? ctrl.deleteSelected : null,
            color: Colors.red,
          ),
          if (widget.onOpenInspector != null)
            _icon(Icons.tune, 'الخصائص', widget.onOpenInspector),
          _icon(Icons.close, 'إلغاء التحديد (Esc)', ctrl.deselectAndCommit),
        ],
      ),
    );
  }

  Widget _icon(
    IconData icon,
    String tooltip,
    VoidCallback? onTap, {
    Color? color,
  }) {
    return IconButton(
      icon: Icon(icon, size: 18, color: color),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }
}
