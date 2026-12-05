import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/rendering/frame_renderer.dart';
import 'frame_picker_dialog.dart';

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
    final colors = context.appColors;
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
          style: TextStyle(fontSize: 12, color: colors.secondaryText),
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
    final colors = context.appColors;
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
          _TextContentField(
            key: ValueKey('text_${el.id}'),
            initialText: el.text,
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
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الخط العربي'),
            items: AppConstants.availableFonts
                .map(
                  (f) => DropdownMenuItem(
                    value: f,
                    child: Text(
                      AppConstants.fontLabels[f] ?? f,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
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
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('خلفية النص', style: TextStyle(fontSize: 12)),
              const Spacer(),
              TextButton(
                onPressed: () => controller.updateElement(
                  el.copyWith(
                    textStyle: el.textStyle.copyWith(backgroundColorValue: 0),
                  ),
                ),
                child: const Text('بلا خلفية', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          _ColorSwatches(
            selectedColorValue: el.textStyle.backgroundColorValue,
            onSelect: (cv) => controller.updateElement(
              el.copyWith(
                textStyle: el.textStyle.copyWith(
                  backgroundColorValue: cv | 0x33000000,
                ),
              ),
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

        // Frame specific controls
        if (el.type == ElementType.frame) ...[
          const Divider(),
          const Text('الإطار الرسمي', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          DropdownButtonFormField<FrameKind>(
            value: el.frameKind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'نوع الإطار'),
            items: FrameRenderer.gallery
                .map(
                  (k) => DropdownMenuItem(
                    value: k,
                    child: Text(
                      FrameRenderer.labels[k] ?? k.name,
                      style: const TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) controller.updateElement(el.copyWith(frameKind: v));
            },
          ),
          const SizedBox(height: 8),
          Text('المسافة الداخلية: ${el.frameInnerGapMm.toStringAsFixed(1)} ملم',
              style: const TextStyle(fontSize: 12)),
          Slider(
            value: el.frameInnerGapMm.clamp(0.4, 12.0),
            min: 0.4,
            max: 12.0,
            onChanged: (v) => controller.updateElement(
              el.copyWith(frameInnerGapMm: v),
              recordHistory: false,
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => controller.updateElement(
                  el.copyWith(
                    x: controller.activePage.marginLeftMm,
                    y: controller.activePage.marginTopMm,
                    width: controller.activePage.widthMm -
                        2 * controller.activePage.marginLeftMm,
                    height: controller.activePage.heightMm -
                        2 * controller.activePage.marginTopMm,
                  ),
                ),
                icon: const Icon(Icons.fit_screen, size: 16),
                label: const Text('ملاءمة الصفحة',
                    style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.bringForward(el.id),
                icon: const Icon(Icons.flip_to_front, size: 16),
                label: const Text('تقديم', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.sendBackward(el.id),
                icon: const Icon(Icons.flip_to_back, size: 16),
                label: const Text('إرسال للخلف', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    FramePickerDialogLauncher.open(context, controller),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('إطار آخر', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],

        // Table editor: always-visible inline cells + grid operations
        if (el.type == ElementType.table) ...[
          const Divider(),
          Row(
            children: [
              const Text(
                'خلايا الجدول',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const Spacer(),
              Text(
                '${el.safeTableRows} × ${el.safeTableCols}',
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'اكتب مباشرة في أي خلية — يتوسع الجدول تلقائياً بحسب النص.',
            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            child: Table(
              columnWidths: {
                for (int c = 0; c < el.safeTableCols; c++)
                  c: FlexColumnWidth(
                    c < el.tableColWidths.length && el.tableColWidths[c] > 0
                        ? el.tableColWidths[c]
                        : 1,
                  ),
              },
              border: TableBorder.all(
                color: Theme.of(context).colorScheme.outline,
                width: 0.6,
              ),
              children: List.generate(
                el.safeTableRows,
                (r) => TableRow(
                  children: List.generate(
                    el.safeTableCols,
                    (c) => _TableCellField(
                      key: ValueKey('cell_${el.id}_${r}_$c'),
                      initialText: el.tableCellText(r, c),
                      isHeader: r == 0,
                      onChanged: (v) => controller.updateTableCellText(
                        el.id,
                        r,
                        c,
                        v,
                      ),
                      onCommit: controller.commitTableCellEdit,
                      onTap: () =>
                          controller.startEditingTableCell(el.id, r, c),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => controller.insertTableRow(
                  el.id,
                  controller.tableEditingRow ?? el.safeTableRows,
                ),
                icon: const Icon(Icons.add_box_outlined, size: 15),
                label: const Text('صف', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.deleteTableRow(
                  el.id,
                  controller.tableEditingRow ?? el.safeTableRows - 1,
                ),
                icon: const Icon(Icons.horizontal_split_outlined, size: 15),
                label: const Text('حذف صف', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.insertTableColumn(
                  el.id,
                  controller.tableEditingCol ?? el.safeTableCols,
                ),
                icon: const Icon(Icons.view_column_outlined, size: 15),
                label: const Text('عمود', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.deleteTableColumn(
                  el.id,
                  controller.tableEditingCol ?? el.safeTableCols - 1,
                ),
                icon: const Icon(Icons.vertical_split_outlined, size: 15),
                label: const Text('حذف عمود', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () => controller.updateElement(
                  controller.fitTableToContent(el),
                ),
                icon: const Icon(Icons.auto_fix_high, size: 15),
                label: const Text('ملاءمة', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    controller.startEditingTableCell(el.id, 0, 0),
                icon: const Icon(Icons.edit_note, size: 15),
                label: const Text('محرر عائم', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],

        // Geometry & Opacity
        const Divider(),
        Text(
          'الموقع والحجم (ملم): X=${el.x.toStringAsFixed(1)} | Y=${el.y.toStringAsFixed(1)} | W=${el.width.toStringAsFixed(1)} | H=${el.height.toStringAsFixed(1)}',
          style: TextStyle(fontSize: 11, color: colors.secondaryText),
        ),
        const SizedBox(height: 4),
        Text(
          'يمكن سحب أي زاوية أو حافة من المقابض الثمانية على اللوحة للتكبير والتصغير الحر.',
          style: TextStyle(fontSize: 10, color: colors.secondaryText),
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
}

/// Local-state text field for the inspector so typing never fights with the
/// controller rebuilds (cursor jumps) while the value is mirrored on change.
class _TextContentField extends StatefulWidget {
  final String initialText;
  final TextDirection textDirection;
  final ValueChanged<String> onChanged;

  const _TextContentField({
    super.key,
    required this.initialText,
    required this.textDirection,
    required this.onChanged,
  });

  @override
  State<_TextContentField> createState() => _TextContentFieldState();
}

class _TextContentFieldState extends State<_TextContentField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      maxLines: 4,
      textDirection: widget.textDirection,
      onChanged: widget.onChanged,
    );
  }
}

/// Inline cell field used by the inspector's mini table.
///
/// Uses a `TextFormField` with a stable key so external row/column operations
/// rebuild it with the fresh server-side value, while local typing stays
/// cursor-stable (no rebuild on each keystroke).
class _TableCellField extends StatefulWidget {
  final String initialText;
  final bool isHeader;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;
  final VoidCallback onTap;

  const _TableCellField({
    super.key,
    required this.initialText,
    required this.isHeader,
    required this.onChanged,
    required this.onCommit,
    required this.onTap,
  });

  @override
  State<_TableCellField> createState() => _TableCellFieldState();
}

class _TableCellFieldState extends State<_TableCellField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) widget.onCommit();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      maxLines: null,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      onTap: widget.onTap,
      style: TextStyle(
        fontSize: 11,
        fontWeight: widget.isHeader ? FontWeight.bold : FontWeight.normal,
      ),
      decoration: const InputDecoration(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        isDense: true,
        filled: false,
        contentPadding: EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      ),
      onChanged: widget.onChanged,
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
