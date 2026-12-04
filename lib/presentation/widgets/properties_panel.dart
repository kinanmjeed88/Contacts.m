import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';

class PropertiesPanel extends StatelessWidget {
  final DocumentController controller;

  const PropertiesPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final el = controller.primarySelectedElement;
    if (el == null) {
      return _buildPageProperties(context);
    }
    return _buildElementProperties(context, el);
  }

  Widget _buildPageProperties(BuildContext context) {
    final page = controller.activePage;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'خصائص الصفحة',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Text(
          'الأبعاد: ${page.widthMm.toStringAsFixed(0)} × ${page.heightMm.toStringAsFixed(0)} ملم (${page.isLandscape ? "أفقي" : "عمودي"})',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: controller.toggleActivePageOrientation,
          icon: const Icon(Icons.screen_rotation_outlined, size: 16),
          label: const Text('تبديل اتجاه الصفحة (عمودي / أفقي)'),
        ),
        const SizedBox(height: 12),
        const Text('لون خلفية الصفحة', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in [
              Colors.white,
              const Color(0xFFFDFBF7),
              const Color(0xFFF5F5F0),
              const Color(0xFFF0F4F8),
            ])
              InkWell(
                onTap: () =>
                    controller.updatePageBackgroundColor(_colorToArgb(c)),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: c,
                    border: Border.all(
                      color: page.backgroundColorValue == _colorToArgb(c)
                          ? Colors.blue
                          : Colors.grey,
                      width: page.backgroundColorValue == _colorToArgb(c)
                          ? 2
                          : 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
        if (page.referenceImagePath != null) ...[
          const Divider(height: 24),
          const Text(
            'الطبقة المرجعية (صورة الأصل)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('إظهار الصورة المرجعية',
                style: TextStyle(fontSize: 12)),
            value: page.showReferenceOverlay,
            onChanged: (v) =>
                controller.updatePageReferenceOverlay(show: v),
          ),
          Text(
            'الشفافية: ${(page.referenceOpacity * 100).round()}%',
            style: const TextStyle(fontSize: 12),
          ),
          Slider(
            value: page.referenceOpacity,
            min: 0.1,
            max: 1.0,
            onChanged: (v) =>
                controller.updatePageReferenceOverlay(opacity: v),
          ),
        ],
        const Divider(height: 24),
        const Text(
          'إعدادات العرض والمحاذاة',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار الشبكة', style: TextStyle(fontSize: 12)),
          value: controller.showGrid,
          onChanged: (_) => controller.toggleGrid(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('التصاق بالشبكة (Snap)',
              style: TextStyle(fontSize: 12)),
          value: controller.snapToGrid,
          onChanged: (_) => controller.toggleSnapToGrid(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار المساطر', style: TextStyle(fontSize: 12)),
          value: controller.showRulers,
          onChanged: (_) => controller.toggleRulers(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار الهوامش', style: TextStyle(fontSize: 12)),
          value: controller.showMargins,
          onChanged: (_) => controller.toggleMargins(),
        ),
      ],
    );
  }

  Widget _buildElementProperties(BuildContext context, DocElement el) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                el.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18),
              tooltip: 'تكرار',
              onPressed: controller.duplicateSelected,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  size: 18, color: Colors.red),
              tooltip: 'حذف',
              onPressed: el.locked ? null : controller.deleteSelected,
            ),
          ],
        ),
        const Divider(),

        // Alignment bar
        const Text('المحاذاة داخل الصفحة', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          children: [
            IconButton(
              icon: const Icon(Icons.align_horizontal_right, size: 18),
              tooltip: 'محاذاة لليمين',
              onPressed: () => controller.alignSelected(AlignmentAction.right),
            ),
            IconButton(
              icon: const Icon(Icons.align_horizontal_center, size: 18),
              tooltip: 'توسيط أفقي',
              onPressed: () =>
                  controller.alignSelected(AlignmentAction.centerH),
            ),
            IconButton(
              icon: const Icon(Icons.align_horizontal_left, size: 18),
              tooltip: 'محاذاة لليسار',
              onPressed: () => controller.alignSelected(AlignmentAction.left),
            ),
            IconButton(
              icon: const Icon(Icons.align_vertical_top, size: 18),
              tooltip: 'أعلى',
              onPressed: () => controller.alignSelected(AlignmentAction.top),
            ),
            IconButton(
              icon: const Icon(Icons.align_vertical_center, size: 18),
              tooltip: 'توسيط عمودي',
              onPressed: () =>
                  controller.alignSelected(AlignmentAction.centerV),
            ),
            IconButton(
              icon: const Icon(Icons.align_vertical_bottom, size: 18),
              tooltip: 'أسفل',
              onPressed: () => controller.alignSelected(AlignmentAction.bottom),
            ),
          ],
        ),

        // Text-specific controls
        if (el.type == ElementType.text) ...[
          const Divider(),
          const Text('محتوى النص', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          TextFormField(
            key: ValueKey('text_${el.id}'),
            initialValue: el.text,
            maxLines: 4,
            textDirection:
                el.textStyle.isRtl ? TextDirection.rtl : TextDirection.ltr,
            onChanged: (val) => controller.updateElement(
              el.copyWith(text: val),
              recordHistory: false,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: AppConstants.availableFonts.contains(el.textStyle.fontFamily)
                ? el.textStyle.fontFamily
                : AppConstants.availableFonts.first,
            decoration: const InputDecoration(labelText: 'الخط العربي'),
            items: AppConstants.availableFonts
                .map(
                  (f) => DropdownMenuItem(
                    value: f,
                    child: Text(AppConstants.fontLabels[f] ?? f),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                controller.updateElement(
                  el.copyWith(textStyle: el.textStyle.copyWith(fontFamily: val)),
                );
              }
            },
          ),
          const SizedBox(height: 8),
          Text('حجم الخط: ${el.textStyle.fontSizeMm.toStringAsFixed(1)} ملم',
              style: const TextStyle(fontSize: 12)),
          Slider(
            value: el.textStyle.fontSizeMm.clamp(2.5, 16.0),
            min: 2.5,
            max: 16.0,
            onChanged: (v) => controller.updateElement(
              el.copyWith(textStyle: el.textStyle.copyWith(fontSizeMm: v)),
              recordHistory: false,
            ),
          ),
          Wrap(
            spacing: 4,
            children: [
              ChoiceChip(
                label: const Text('عريض'),
                selected: el.textStyle.bold,
                onSelected: (v) => controller.updateElement(
                  el.copyWith(textStyle: el.textStyle.copyWith(bold: v)),
                ),
              ),
              ChoiceChip(
                label: const Text('مائل'),
                selected: el.textStyle.italic,
                onSelected: (v) => controller.updateElement(
                  el.copyWith(textStyle: el.textStyle.copyWith(italic: v)),
                ),
              ),
              ChoiceChip(
                label: const Text('تسطير'),
                selected: el.textStyle.underline,
                onSelected: (v) => controller.updateElement(
                  el.copyWith(textStyle: el.textStyle.copyWith(underline: v)),
                ),
              ),
              ChoiceChip(
                label: Text(el.textStyle.isRtl ? 'RTL' : 'LTR'),
                selected: el.textStyle.isRtl,
                onSelected: (v) => controller.updateElement(
                  el.copyWith(textStyle: el.textStyle.copyWith(isRtl: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<DocTextAlign>(
            segments: const [
              ButtonSegment(
                value: DocTextAlign.right,
                icon: Icon(Icons.format_align_right, size: 16),
              ),
              ButtonSegment(
                value: DocTextAlign.center,
                icon: Icon(Icons.format_align_center, size: 16),
              ),
              ButtonSegment(
                value: DocTextAlign.left,
                icon: Icon(Icons.format_align_left, size: 16),
              ),
              ButtonSegment(
                value: DocTextAlign.justify,
                icon: Icon(Icons.format_align_justify, size: 16),
              ),
            ],
            selected: {el.textStyle.align},
            onSelectionChanged: (v) => controller.updateElement(
              el.copyWith(textStyle: el.textStyle.copyWith(align: v.first)),
            ),
          ),
          const SizedBox(height: 10),
          const Text('لون النص', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          _ColorSwatches(
            selectedColorValue: el.textStyle.colorValue,
            onSelect: (cv) => controller.updateElement(
              el.copyWith(textStyle: el.textStyle.copyWith(colorValue: cv)),
            ),
          ),
        ],

        // Shape / Line colors
        if (el.type == ElementType.shape || el.type == ElementType.line) ...[
          const Divider(),
          const Text('لون الإطار / الخط', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          _ColorSwatches(
            selectedColorValue: el.strokeColorValue,
            onSelect: (cv) =>
                controller.updateElement(el.copyWith(strokeColorValue: cv)),
          ),
          const SizedBox(height: 8),
          Text('سماكة الخط: ${el.strokeWidthMm.toStringAsFixed(2)} ملم',
              style: const TextStyle(fontSize: 12)),
          Slider(
            value: el.strokeWidthMm.clamp(0.2, 3.0),
            min: 0.2,
            max: 3.0,
            onChanged: (v) => controller.updateElement(
              el.copyWith(strokeWidthMm: v),
              recordHistory: false,
            ),
          ),
        ],

        // Table editor trigger
        if (el.type == ElementType.table) ...[
          const Divider(),
          ElevatedButton.icon(
            onPressed: () => _openTableEditor(context, el),
            icon: const Icon(Icons.edit_note, size: 18),
            label: const Text('تحرير خلايا الجدول'),
          ),
        ],

        // Geometry & Opacity
        const Divider(),
        Text(
          'الموقع والحجم (ملم): X=${el.x.toStringAsFixed(1)} | Y=${el.y.toStringAsFixed(1)} | W=${el.width.toStringAsFixed(1)} | H=${el.height.toStringAsFixed(1)}',
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Text('الدوران: ${el.rotation.round()}°',
            style: const TextStyle(fontSize: 12)),
        Slider(
          value: el.rotation.clamp(-180, 180),
          min: -180,
          max: 180,
          onChanged: (v) => controller.updateElement(
            el.copyWith(rotation: v),
            recordHistory: false,
          ),
        ),
        Text('الشفافية: ${(el.opacity * 100).round()}%',
            style: const TextStyle(fontSize: 12)),
        Slider(
          value: el.opacity.clamp(0.05, 1.0),
          min: 0.05,
          max: 1.0,
          onChanged: (v) => controller.updateElement(
            el.copyWith(opacity: v),
            recordHistory: false,
          ),
        ),
      ],
    );
  }

  void _openTableEditor(BuildContext context, DocElement el) {
    final data = List.generate(
      el.tableRows,
      (r) => List.generate(
        el.tableCols,
        (c) => (r < el.tableData.length && c < el.tableData[r].length)
            ? el.tableData[r][c]
            : '',
      ),
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحرير خلايا الجدول'),
        content: SizedBox(
          width: 560,
          height: 360,
          child: SingleChildScrollView(
            child: Table(
              border: TableBorder.all(color: Colors.grey.shade400),
              children: List.generate(
                el.tableRows,
                (r) => TableRow(
                  children: List.generate(
                    el.tableCols,
                    (c) => Padding(
                      padding: const EdgeInsets.all(4),
                      child: TextFormField(
                        initialValue: data[r][c],
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontSize: 12),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (v) => data[r][c] = v,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              controller.updateElement(el.copyWith(tableData: data));
              Navigator.of(ctx).pop();
            },
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );
  }
}

class _ColorSwatches extends StatelessWidget {
  final int selectedColorValue;
  final ValueChanged<int> onSelect;

  const _ColorSwatches({
    required this.selectedColorValue,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final color in AppConstants.officialPalette)
          InkWell(
            onTap: () => onSelect(_colorToArgb(color)),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selectedColorValue == _colorToArgb(color)
                      ? Colors.blue
                      : Colors.grey.shade400,
                  width: selectedColorValue == _colorToArgb(color) ? 2.5 : 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

int _colorToArgb(Color c) {
  final a = (c.a * 255.0).round().clamp(0, 255);
  final r = (c.r * 255.0).round().clamp(0, 255);
  final g = (c.g * 255.0).round().clamp(0, 255);
  final b = (c.b * 255.0).round().clamp(0, 255);
  return (a << 24) | (r << 16) | (g << 8) | b;
}
