import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/rendering/frame_renderer.dart';

/// Header strip shown whenever any non-text element is selected.
///
/// It mirrors the behaviour of [TextFormattingToolbar]: the most relevant
/// properties become a single horizontal bar directly under the app bar, and a
/// final button opens the full inspector for the long tail of options.
class ElementPropertiesToolbar extends StatelessWidget {
  final DocumentController controller;
  final DocElement element;
  final VoidCallback? onOpenInspector;

  const ElementPropertiesToolbar({
    super.key,
    required this.controller,
    required this.element,
    this.onOpenInspector,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final el = element;
    return Container(
      height: 48,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(_iconFor(el), size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      el.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _typeLabel(el),
                    style: TextStyle(fontSize: 11, color: colors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),
          // Alignment
          _icon(
            context,
            Icons.align_horizontal_right,
            'محاذاة لليمين',
            () => controller.alignSelected(AlignmentAction.right),
          ),
          _icon(
            context,
            Icons.align_horizontal_center,
            'توسيط أفقي',
            () => controller.alignSelected(AlignmentAction.centerH),
          ),
          _icon(
            context,
            Icons.align_horizontal_left,
            'محاذاة لليسار',
            () => controller.alignSelected(AlignmentAction.left),
          ),
          _icon(
            context,
            Icons.align_vertical_top,
            'أعلى الصفحة',
            () => controller.alignSelected(AlignmentAction.top),
          ),
          _icon(
            context,
            Icons.align_vertical_center,
            'توسيط عمودي',
            () => controller.alignSelected(AlignmentAction.centerV),
          ),
          _icon(
            context,
            Icons.align_vertical_bottom,
            'أسفل الصفحة',
            () => controller.alignSelected(AlignmentAction.bottom),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),
          // Layer ordering
          _icon(
            context,
            Icons.flip_to_front,
            'تقديم للأمام',
            () => controller.bringForward(el.id),
          ),
          _icon(
            context,
            Icons.flip_to_back,
            'إرسال للخلف',
            () => controller.sendBackward(el.id),
          ),
          // Stroke colour for framed / shape / line elements
          if (el.type == ElementType.shape ||
              el.type == ElementType.frame ||
              el.type == ElementType.line) ...[
            const VerticalDivider(indent: 8, endIndent: 8),
            PopupMenuButton<Color>(
              tooltip: 'لون الإطار / الحد',
              icon: Icon(
                Icons.border_color_outlined,
                size: 18,
                color: el.strokeColor,
              ),
              onSelected: (c) => controller.updateElement(
                el.copyWith(strokeColorValue: _argb(c)),
              ),
              itemBuilder: (_) => [
                PopupMenuItem<Color>(
                  enabled: false,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in AppConstants.officialPalette)
                        InkWell(
                          onTap: () => Navigator.of(context).pop(c),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.grey),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Center(
              child: Text(
                '${el.strokeWidthMm.toStringAsFixed(1)} ملم',
                style: TextStyle(fontSize: 11, color: colors.secondaryText),
              ),
            ),
            _icon(
              context,
              Icons.remove,
              'تقليل سماكة الحد',
              () => controller.updateElement(
                el.copyWith(
                  strokeWidthMm: (el.strokeWidthMm - 0.2).clamp(0.1, 6.0),
                ),
              ),
            ),
            _icon(
              context,
              Icons.add,
              'زيادة سماكة الحد',
              () => controller.updateElement(
                el.copyWith(
                  strokeWidthMm: (el.strokeWidthMm + 0.2).clamp(0.1, 6.0),
                ),
              ),
            ),
          ],
          if (el.type == ElementType.frame) ...[
            Center(
              child: Text(
                FrameRenderer.labels[el.frameKind] ?? 'إطار',
                style: TextStyle(fontSize: 11, color: colors.secondaryText),
              ),
            ),
            _icon(
              context,
              Icons.space_bar,
              'تقليل المسافة الداخلية',
              () => controller.updateElement(
                el.copyWith(
                  frameInnerGapMm: (el.frameInnerGapMm - 0.4).clamp(0.4, 12),
                ),
              ),
            ),
            _icon(
              context,
              Icons.space_dashboard_outlined,
              'زيادة المسافة الداخلية',
              () => controller.updateElement(
                el.copyWith(
                  frameInnerGapMm: (el.frameInnerGapMm + 0.4).clamp(0.4, 12),
                ),
              ),
            ),
          ],
          if (el.type == ElementType.table) ...[
            const VerticalDivider(indent: 8, endIndent: 8),
            Center(
              child: Text(
                '${el.safeTableRows} × ${el.safeTableCols}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _icon(
              context,
              Icons.add_box_outlined,
              'إدراج صف',
              () => controller.insertTableRow(el.id, el.safeTableRows),
            ),
            _icon(
              context,
              Icons.view_column_outlined,
              'إدراج عمود',
              () => controller.insertTableColumn(el.id, el.safeTableCols),
            ),
            _icon(
              context,
              Icons.auto_fix_high,
              'ملاءمة الجدول للنص',
              () => controller.updateElement(
                controller.fitTableToContent(el),
              ),
            ),
          ],
          const VerticalDivider(indent: 8, endIndent: 8),
          // Opacity
          _icon(
            context,
            Icons.opacity,
            'تقليل الشفافية',
            () => controller.updateElement(
              el.copyWith(opacity: (el.opacity - 0.1).clamp(0.1, 1.0)),
            ),
          ),
          _icon(
            context,
            Icons.contrast,
            'زيادة العتامة',
            () => controller.updateElement(
              el.copyWith(opacity: (el.opacity + 0.1).clamp(0.1, 1.0)),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),
          _icon(
            context,
            el.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            el.visible ? 'إخفاء' : 'إظهار',
            () => controller.toggleElementVisibility(el.id),
          ),
          _icon(
            context,
            el.locked ? Icons.lock_outline : Icons.lock_open_outlined,
            el.locked ? 'فتح القفل' : 'قفل',
            () => controller.toggleElementLock(el.id),
          ),
          _icon(context, Icons.copy, 'تكرار', controller.duplicateSelected),
          _icon(
            context,
            Icons.delete_outline,
            'حذف',
            el.locked ? null : controller.deleteSelected,
            color: Colors.red,
          ),
          if (onOpenInspector != null) ...[
            const VerticalDivider(indent: 8, endIndent: 8),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: OutlinedButton.icon(
                onPressed: onOpenInspector,
                icon: const Icon(Icons.tune, size: 15),
                label: const Text(
                  'كل الخصائص',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _icon(
    BuildContext context,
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

  static IconData _iconFor(DocElement el) {
    switch (el.type) {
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

  static String _typeLabel(DocElement el) {
    switch (el.type) {
      case ElementType.text:
        return 'نص';
      case ElementType.image:
        return 'صورة';
      case ElementType.shape:
        return 'شكل';
      case ElementType.line:
        return 'خط';
      case ElementType.table:
        return 'جدول';
      case ElementType.frame:
        return 'إطار';
      case ElementType.group:
        return 'مجموعة';
      case ElementType.background:
        return 'خلفية';
    }
  }

  static int _argb(Color c) {
    final a = (c.a * 255.0).round().clamp(0, 255);
    final r = (c.r * 255.0).round().clamp(0, 255);
    final g = (c.g * 255.0).round().clamp(0, 255);
    final b = (c.b * 255.0).round().clamp(0, 255);
    return (a << 24) | (r << 16) | (g << 8) | b;
  }
}
