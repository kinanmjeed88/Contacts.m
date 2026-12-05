import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';

/// Contextual top bar shown while a table is selected.
///
/// * The first five buttons act on the row of the active cell (or the last row
///   when no cell is open): insert above/below, delete, copy and paste.
/// * The next group does the same for columns.
/// * The counter reports the live grid size so users see the growth instantly.
/// * "إنهاء التحرير" commits the floating cell editor with a single undo step.
class TableEditingBar extends StatelessWidget {
  final DocumentController controller;
  final DocElement table;

  const TableEditingBar({
    super.key,
    required this.controller,
    required this.table,
  });

  bool get _cellEditorOpen =>
      controller.isEditingTableCell &&
      controller.tableEditingElementId == table.id;

  int get _activeRow => controller.tableEditingElementId == table.id
      ? (controller.tableEditingRow ?? 0)
      : table.safeTableRows - 1;

  int get _activeCol => controller.tableEditingElementId == table.id
      ? (controller.tableEditingCol ?? 0)
      : table.safeTableCols - 1;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final row = _activeRow;
    final col = _activeCol;

    return Container(
      height: 52,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _pill(
            context,
            icon: Icons.edit_note,
            label: _cellEditorOpen
                ? 'تحرير الخلية (R${row + 1} · C${col + 1})'
                : 'تحرير الخلايا',
            active: _cellEditorOpen,
            onTap: () => controller.startEditingTableCell(table.id, row, col),
          ),
          const VerticalDivider(indent: 10, endIndent: 10),
          _iconBtn(
            icon: Icons.add_box_outlined,
            tooltip: 'إدراج صف أعلى الخلية',
            onTap: () => controller.insertTableRow(table.id, row),
          ),
          _iconBtn(
            icon: Icons.playlist_add,
            tooltip: 'إدراج صف أسفل الخلية',
            onTap: () => controller.insertTableRow(table.id, row + 1),
          ),
          _iconBtn(
            icon: Icons.horizontal_split_outlined,
            tooltip: 'حذف الصف',
            onTap: table.safeTableRows <= 1
                ? null
                : () => controller.deleteTableRow(table.id, row),
          ),
          _iconBtn(
            icon: Icons.content_copy,
            tooltip: 'نسخ الصف',
            onTap: () => controller.copyTableRow(table.id, row),
          ),
          _iconBtn(
            icon: Icons.content_paste,
            tooltip: 'لصق الصف',
            onTap: controller.hasRowClipboard
                ? () => controller.pasteTableRow(table.id, row)
                : null,
          ),
          const VerticalDivider(indent: 10, endIndent: 10),
          _iconBtn(
            icon: Icons.view_column_outlined,
            tooltip: 'إدراج عمود قبل الخلية',
            onTap: () => controller.insertTableColumn(table.id, col),
          ),
          _iconBtn(
            icon: Icons.view_column,
            tooltip: 'إدراج عمود بعد الخلية',
            onTap: () => controller.insertTableColumn(table.id, col + 1),
          ),
          _iconBtn(
            icon: Icons.vertical_split_outlined,
            tooltip: 'حذف العمود',
            onTap: table.safeTableCols <= 1
                ? null
                : () => controller.deleteTableColumn(table.id, col),
          ),
          const VerticalDivider(indent: 10, endIndent: 10),
          _iconBtn(
            icon: Icons.auto_fix_high,
            tooltip: 'ملاءمة الجدول لنص الخلايا',
            onTap: () =>
                controller.updateElement(controller.fitTableToContent(table)),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${table.safeTableRows} صفوف × ${table.safeTableCols} أعمدة',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colors.secondaryText,
                ),
              ),
            ),
          ),
          if (_cellEditorOpen)
            _pill(
              context,
              icon: Icons.check_circle_outline,
              label: 'إنهاء تحرير الخلية',
              active: true,
              onTap: controller.commitTableCellEdit,
            ),
        ],
      ),
    );
  }

  Widget _pill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: active ? Colors.green.shade700 : colors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _iconBtn({
    required IconData icon,
    required String tooltip,
    VoidCallback? onTap,
  }) {
    return IconButton(
      icon: Icon(icon, size: 19),
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}
