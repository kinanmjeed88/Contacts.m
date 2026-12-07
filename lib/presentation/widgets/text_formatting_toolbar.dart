import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/document/text_flow_engine.dart';

/// Contextual top formatting bar that appears ONLY when a text element
/// is selected or actively being edited.
class TextFormattingToolbar extends StatelessWidget {
  final DocumentController controller;
  final DocElement element;

  const TextFormattingToolbar({
    super.key,
    required this.controller,
    required this.element,
  });

  @override
  Widget build(BuildContext context) {
    final s = element.textStyle;
    final isEditing = controller.editingElementId == element.id;
    final currentFont = AppConstants.availableFonts.contains(s.fontFamily)
        ? s.fontFamily
        : AppConstants.availableFonts.first;

    final colors = context.appColors;
    return Container(
      height: 48,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // Toggle In-Place Text Editing
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    isEditing ? Colors.green.shade700 : AppTheme.primaryNavy,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                if (isEditing) {
                  controller.stopEditingText();
                } else {
                  controller.startEditingText(element.id);
                }
              },
              icon: Icon(isEditing ? Icons.check : Icons.edit, size: 15),
              label: Text(
                isEditing ? 'إنهاء الكتابة' : 'تعديل النص',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Font Family Selector (6 Official Arabic Fonts)
          Center(
            child: SizedBox(
              width: 200,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: currentFont,
                  isDense: true,
                  isExpanded: true,
                  style: TextStyle(fontSize: 12, color: colors.primary),
                  items: AppConstants.availableFonts
                      .map(
                        (f) => DropdownMenuItem<String>(
                          value: f,
                          child: Text(
                            AppConstants.fontLabels[f] ?? f,
                            style: TextStyle(fontFamily: f, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      controller.updateElement(
                        element.copyWith(
                          textStyle: s.copyWith(fontFamily: val),
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Font Size - / value / +
          IconButton(
            icon: const Icon(Icons.text_decrease, size: 18),
            tooltip: 'تصغير الخط',
            onPressed: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(
                  fontSizeMm: (s.fontSizeMm - 0.5).clamp(2.5, 16.0),
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              s.fontSizeMm.toStringAsFixed(1),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.text_increase, size: 18),
            tooltip: 'تكبير الخط',
            onPressed: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(
                  fontSizeMm: (s.fontSizeMm + 0.5).clamp(2.5, 16.0),
                ),
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Bold / Italic / Underline
          _toggleIcon(
            icon: Icons.format_bold,
            tooltip: 'عريض',
            active: s.bold,
            onTap: () => controller.updateElement(
              element.copyWith(textStyle: s.copyWith(bold: !s.bold)),
            ),
          ),
          _toggleIcon(
            icon: Icons.format_italic,
            tooltip: 'مائل',
            active: s.italic,
            onTap: () => controller.updateElement(
              element.copyWith(textStyle: s.copyWith(italic: !s.italic)),
            ),
          ),
          _toggleIcon(
            icon: Icons.format_underline,
            tooltip: 'تسطير',
            active: s.underline,
            onTap: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(underline: !s.underline),
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Alignment
          _toggleIcon(
            icon: Icons.format_align_right,
            tooltip: 'محاذاة لليمين',
            active: s.align == DocTextAlign.right,
            onTap: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(align: DocTextAlign.right),
              ),
            ),
          ),
          _toggleIcon(
            icon: Icons.format_align_center,
            tooltip: 'توسيط',
            active: s.align == DocTextAlign.center,
            onTap: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(align: DocTextAlign.center),
              ),
            ),
          ),
          _toggleIcon(
            icon: Icons.format_align_left,
            tooltip: 'محاذاة لليسار',
            active: s.align == DocTextAlign.left,
            onTap: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(align: DocTextAlign.left),
              ),
            ),
          ),
          _toggleIcon(
            icon: Icons.format_align_justify,
            tooltip: 'ضبط',
            active: s.align == DocTextAlign.justify,
            onTap: () => controller.updateElement(
              element.copyWith(
                textStyle: s.copyWith(align: DocTextAlign.justify),
              ),
            ),
          ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Color Picker Popup
          PopupMenuButton<Color>(
            tooltip: 'لون النص',
            icon: Icon(Icons.format_color_text, size: 18, color: s.color),
            onSelected: (c) {
              final argb = ((c.a * 255).round() << 24) |
                  ((c.r * 255).round() << 16) |
                  ((c.g * 255).round() << 8) |
                  (c.b * 255).round();
              controller.updateElement(
                element.copyWith(textStyle: s.copyWith(colorValue: argb)),
              );
            },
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

          // RTL / LTR
          _toggleIcon(
            icon: s.isRtl
                ? Icons.format_textdirection_r_to_l
                : Icons.format_textdirection_l_to_r,
            tooltip: s.isRtl ? 'اتجاه عربي RTL' : 'اتجاه إنجليزي LTR',
            active: s.isRtl,
            onTap: () => controller.updateElement(
              element.copyWith(textStyle: s.copyWith(isRtl: !s.isRtl)),
            ),
          ),
          if (!TextFlowEngine.isManagedFlowElement(element))
            _toggleIcon(
              icon: Icons.view_stream_outlined,
              tooltip: 'تدفق تلقائي إلى صفحة تالية عند تجاوز مربع النص',
              active: TextFlowEngine.isFlowable(element),
              onTap: () => controller.setElementFlowable(
                element.id,
                !TextFlowEngine.isFlowable(element),
              ),
            ),
          const VerticalDivider(indent: 8, endIndent: 8),

          // Duplicate & Delete
          IconButton(
            icon: const Icon(Icons.copy, size: 17),
            tooltip: 'تكرار',
            onPressed: controller.duplicateSelected,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
            tooltip: 'حذف النص',
            onPressed: element.locked ? null : controller.deleteSelected,
          ),
        ],
      ),
    );
  }

  Widget _toggleIcon({
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final colors = context.appColors;
        return IconButton(
          icon: Icon(
            icon,
            size: 18,
            color: active ? colors.primary : colors.secondaryText,
          ),
          style: IconButton.styleFrom(
            backgroundColor: active
                ? colors.primary.withValues(alpha: 0.13)
                : Colors.transparent,
          ),
          tooltip: tooltip,
          onPressed: onTap,
        );
      },
    );
  }
}
