import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../../domain/smart_fields.dart';
import 'text_flow_engine.dart';

enum AlignmentAction {
  left,
  centerH,
  right,
  top,
  centerV,
  bottom,
}

enum AlignmentTarget { pageMargins, selectionBounds }

enum DistributeAxis { horizontal, vertical }

/// Active canvas interaction mode.
///
/// * [select]: single-finger / mouse drags select, move and resize elements;
///   the page itself stays fixed while an element is selected or manipulated
///   (two-finger gestures still pan & pinch-zoom the page).
/// * [pan]: single-finger / mouse drags pan and zoom the page freely without
///   moving any element (hand tool).
enum CanvasTool { select, pan }

class DocumentController extends ChangeNotifier {
  static const _uuid = Uuid();
  static const int _maxHistory = 100;

  OfficialDocument _document;
  int _activePageIndex = 0;
  final Set<String> _selectedIds = {};
  String? _editingElementId;
  List<DocElement> _clipboard = [];

  final List<OfficialDocument> _undoStack = [];
  final List<OfficialDocument> _redoStack = [];

  bool _showGrid = false;
  bool _snapToGrid = true;
  bool _showRulers = true;
  bool _showMargins = true;
  double _gridSizeMm = 5.0;
  double _zoom = 1.0;
  bool _isDirty = false;
  CanvasTool _canvasTool = CanvasTool.select;

  // Focus mode (distraction-free writing; editor-only, never affects export).
  bool _focusMode = false;
  bool _focusDimsNonBody = false;

  // Single undo snapshot captured when an inline text editing session opens.
  OfficialDocument? _textEditSnapshot;

  // Table editing state — the cell opened by the floating in-place editor.
  String? _tableEditingElementId;
  int? _tableEditingRow;
  int? _tableEditingCol;

  // Clipboard used when cutting/pasting table rows & columns.
  List<String>? _rowClipboard;
  String? _cellClipboard;

  DocumentController(OfficialDocument initialDocument)
      : _document = TextFlowEngine.reconcile(initialDocument);

  OfficialDocument get document => _document;
  int get activePageIndex => _activePageIndex;
  DocPage get activePage => _document.pages[_activePageIndex];
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  String? get editingElementId => _editingElementId;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get hasClipboard => _clipboard.isNotEmpty;
  bool get showGrid => _showGrid;
  bool get snapToGrid => _snapToGrid;
  bool get showRulers => _showRulers;
  bool get showMargins => _showMargins;
  double get gridSizeMm => _gridSizeMm;
  double get zoom => _zoom;
  bool get isDirty => _isDirty;
  CanvasTool get canvasTool => _canvasTool;
  bool get focusMode => _focusMode;
  bool get focusDimsNonBody => _focusDimsNonBody;

  /// Toggles distraction-free focus mode. Leaving pan tool & committing any
  /// open editor first keeps selection handles in a consistent state.
  void setFocusMode(bool enabled) {
    if (_focusMode == enabled) return;
    if (isEditingTableCell) commitTableCellEdit();
    if (_editingElementId != null) stopEditingText();
    _focusMode = enabled;
    if (enabled) _canvasTool = CanvasTool.select;
    notifyListeners();
  }

  void toggleFocusMode() => setFocusMode(!_focusMode);

  void setFocusDimsNonBody(bool value) {
    if (_focusDimsNonBody == value) return;
    _focusDimsNonBody = value;
    notifyListeners();
  }

  /// Switches between the Select/Move tool and the Hand/Pan tool.
  ///
  /// Leaving Select mode commits any open inline text/cell editor and clears
  /// the selection so resize handles never intercept panning gestures.
  void setCanvasTool(CanvasTool tool) {
    final hadEditing = _editingElementId != null || isEditingTableCell;
    if (isEditingTableCell) {
      commitTableCellEdit();
    }
    if (_editingElementId != null) {
      stopEditingText();
    }
    if (tool == CanvasTool.pan) {
      _selectedIds.clear();
    }
    _clearTableCellState();
    if (_canvasTool == tool && !hadEditing && tool != CanvasTool.pan) {
      // Still notify so toolbar highlights & status stay in sync.
      notifyListeners();
      return;
    }
    _canvasTool = tool;
    notifyListeners();
  }

  /// Activates the Select & Move tool (the `near_me` arrow button).
  ///
  /// Previously that button only called [stopEditingText], which was a no-op
  /// whenever no text editor was open. Now it always exits any inline/cell
  /// editing session and enters Select mode with immediate visual feedback.
  void activateSelectTool() => setCanvasTool(CanvasTool.select);

  void activatePanTool() => setCanvasTool(CanvasTool.pan);

  String? get tableEditingElementId => _tableEditingElementId;
  int? get tableEditingRow => _tableEditingRow;
  int? get tableEditingCol => _tableEditingCol;
  bool get isEditingTableCell => _tableEditingElementId != null;
  bool get hasRowClipboard => _rowClipboard != null;
  bool get hasCellClipboard => _cellClipboard != null;

  DocElement? get primarySelectedElement {
    if (_selectedIds.isEmpty) return null;
    final id = _selectedIds.first;
    for (final el in activePage.elements) {
      if (el.id == id) return el;
    }
    return null;
  }

  List<DocElement> get selectedElements =>
      activePage.elements.where((e) => _selectedIds.contains(e.id)).toList();

  void markSaved() {
    _isDirty = false;
    notifyListeners();
  }

  void _commit(
    OfficialDocument nextDoc, {
    bool recordHistory = true,
    bool reconcileFlow = true,
  }) {
    if (recordHistory) {
      _undoStack.add(_document);
      if (_undoStack.length > _maxHistory) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }
    final anchorId =
        _document.pages.isNotEmpty && _activePageIndex < _document.pages.length
            ? _document.pages[_activePageIndex].id
            : null;
    final fallbackSourceId = _document.pages.isNotEmpty &&
            _activePageIndex < _document.pages.length
        ? _document.pages[_activePageIndex].flowSourcePageId
        : null;

    _document = (reconcileFlow ? TextFlowEngine.reconcile(nextDoc) : nextDoc)
        .copyWith(updatedAt: DateTime.now());
    if (_document.pages.isEmpty) return;
    var newIndex =
        anchorId == null ? -1 : _document.pages.indexWhere((p) => p.id == anchorId);
    if (newIndex < 0 && fallbackSourceId != null) {
      newIndex =
          _document.pages.indexWhere((p) => p.id == fallbackSourceId);
    }
    _activePageIndex = newIndex >= 0
        ? newIndex
        : _activePageIndex.clamp(0, _document.pages.length - 1);
    if (_selectedIds.isNotEmpty) {
      final validIds = activePage.elements.map((e) => e.id).toSet();
      _selectedIds.removeWhere((id) => !validIds.contains(id));
    }
    _isDirty = true;
    notifyListeners();
  }

  void undo() {
    if (_editingElementId != null || isEditingTableCell) stopEditingText();
    if (!canUndo) return;
    _redoStack.add(_document);
    _document = _undoStack.removeLast();
    if (_activePageIndex >= _document.pages.length) {
      _activePageIndex = _document.pages.length - 1;
    }
    _selectedIds.clear();
    _editingElementId = null;
    _clearTableCellState();
    _isDirty = true;
    notifyListeners();
  }

  void redo() {
    if (_editingElementId != null || isEditingTableCell) stopEditingText();
    if (!canRedo) return;
    _undoStack.add(_document);
    _document = _redoStack.removeLast();
    if (_activePageIndex >= _document.pages.length) {
      _activePageIndex = _document.pages.length - 1;
    }
    _selectedIds.clear();
    _editingElementId = null;
    _clearTableCellState();
    _isDirty = true;
    notifyListeners();
  }

  void renameDocument(String newName) {
    if (newName.trim().isEmpty) return;
    _commit(_document.copyWith(name: newName.trim()));
  }

  // View settings
  void setZoom(double value) {
    _zoom = value.clamp(0.2, 4.0);
    notifyListeners();
  }

  void zoomIn() => setZoom(_zoom + 0.15);
  void zoomOut() => setZoom(_zoom - 0.15);
  void resetZoom() => setZoom(1.0);

  void toggleGrid() {
    _showGrid = !_showGrid;
    notifyListeners();
  }

  void toggleSnapToGrid() {
    _snapToGrid = !_snapToGrid;
    notifyListeners();
  }

  void toggleRulers() {
    _showRulers = !_showRulers;
    notifyListeners();
  }

  void toggleMargins() {
    _showMargins = !_showMargins;
    notifyListeners();
  }

  void setGridSize(double mm) {
    _gridSizeMm = mm.clamp(1.0, 25.0);
    notifyListeners();
  }

  double snapValue(double mm) {
    if (!_snapToGrid) return mm;
    return (mm / _gridSizeMm).round() * _gridSizeMm;
  }

  // Selection
  void selectElement(String id, {bool additive = false}) {
    if (_tableEditingElementId != null && _tableEditingElementId != id) {
      commitTableCellEdit();
    }
    _canvasTool = CanvasTool.select;
    if (!additive) {
      _selectedIds.clear();
    }
    final matches = activePage.elements.where((e) => e.id == id);
    final target = matches.isEmpty ? null : matches.first;
    if (target != null && target.groupId != null) {
      for (final e in activePage.elements) {
        if (e.groupId == target.groupId) {
          _selectedIds.add(e.id);
        }
      }
    } else {
      _selectedIds.add(id);
    }
    if (_editingElementId != null && _editingElementId != id) {
      stopEditingText();
    }
    notifyListeners();
  }

  /// Toggles [id] in the selection (Ctrl/Shift + click behaviour). Grouped
  /// elements are always toggled together as one unit.
  void toggleElementSelection(String id) {
    final matches = activePage.elements.where((e) => e.id == id);
    final target = matches.isEmpty ? null : matches.first;
    if (target == null) return;
    _canvasTool = CanvasTool.select;
    final groupIds = <String>{
      if (target.groupId != null) target.groupId!,
    };
    final related = activePage.elements
        .where((e) => e.id == id || (e.groupId != null && groupIds.contains(e.groupId)))
        .map((e) => e.id)
        .toList();
    final allSelected = related.every(_selectedIds.contains);
    if (allSelected) {
      _selectedIds.removeAll(related);
    } else {
      _selectedIds.addAll(related);
    }
    notifyListeners();
  }

  /// Selects all selectable (visible, unlocked, non-background) elements on
  /// the active page — `Ctrl+A` when no text input has focus.
  void selectAllOnPage() {
    if (_editingElementId != null || isEditingTableCell) return;
    _canvasTool = CanvasTool.select;
    _selectedIds
      ..clear()
      ..addAll(
        activePage.elements
            .where((e) => _isMarqueeSelectable(e))
            .map((e) => e.id),
      );
    notifyListeners();
  }

  /// Rubber-band (marquee) selection in page millimetre coordinates.
  ///
  /// Unlocked visible elements intersecting [rectMm] are selected; page-covering
  /// frames only join when fully enclosed so dragging across body text never
  /// accidentally grabs the page border.
  void selectInRect(Rect rectMm, {bool additive = false}) {
    if (_editingElementId != null) stopEditingText();
    if (isEditingTableCell) commitTableCellEdit();
    _canvasTool = CanvasTool.select;
    if (!additive) _selectedIds.clear();
    if (rectMm.width < 0.3 || rectMm.height < 0.3) {
      notifyListeners();
      return;
    }
    final hitIds = <String>{};
    for (final el in activePage.elements) {
      if (!_isMarqueeSelectable(el)) continue;
      final bounds = Rect.fromLTWH(el.x, el.y, el.width, el.height);
      final isFrame = el.type == ElementType.frame;
      final hit = isFrame
          ? (rectMm.contains(bounds.topLeft) && rectMm.contains(bounds.bottomRight))
          : rectMm.overlaps(bounds);
      if (hit) {
        if (el.groupId != null) {
          hitIds.addAll(
            activePage.elements
                .where((e) => e.groupId == el.groupId && e.visible)
                .map((e) => e.id),
          );
        } else {
          hitIds.add(el.id);
        }
      }
    }
    _selectedIds.addAll(hitIds);
    notifyListeners();
  }

  static bool _isMarqueeSelectable(DocElement e) =>
      e.visible && !e.locked && e.type != ElementType.background;

  /// Bounding box (mm) of all currently selected elements on the active page.
  Rect? get selectionBoundsMm {
    final els = selectedElements;
    if (els.isEmpty) return null;
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final e in els) {
      left = left < e.x ? left : e.x;
      top = top < e.y ? top : e.y;
      final r = e.x + e.width;
      final b = e.y + e.height;
      right = right > r ? right : r;
      bottom = bottom > b ? bottom : b;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void clearSelection() {
    if (_editingElementId != null || isEditingTableCell) {
      stopEditingText();
    }
    _selectedIds.clear();
    _editingElementId = null;
    _clearTableCellState();
    notifyListeners();
  }

  /// Commits any open text/table-cell editor and clears the selection, used
  /// when the user taps empty paper or the canvas backdrop.
  void deselectAndCommit() {
    if (isEditingTableCell) {
      commitTableCellEdit();
    }
    clearSelection();
  }

  void startEditingText(String id) {
    if (_editingElementId != null && _editingElementId != id) {
      stopEditingText();
    }
    final matches = activePage.elements.where((e) => e.id == id);
    final el = matches.isEmpty ? null : matches.first;
    if (el == null || el.locked || el.type != ElementType.text) return;
    if (isEditingTableCell) commitTableCellEdit();
    _textEditSnapshot ??= _document;
    _selectedIds
      ..clear()
      ..add(id);
    _editingElementId = id;
    _clearTableCellState();
    notifyListeners();
  }

  /// Ends the inline text editing session, records **one** undo step for the
  /// entire session, and reconciles multi-page text flow exactly once so the
  /// caret/focus never jumps while typing.
  void stopEditingText() {
    if (_editingElementId != null || isEditingTableCell) {
      _editingElementId = null;
      _clearTableCellState();
      final before = _textEditSnapshot;
      _textEditSnapshot = null;
      if (before != null && _hasTextChanges(before.pages, _document.pages)) {
        _undoStack.add(before);
        if (_undoStack.length > _maxHistory) _undoStack.removeAt(0);
        _redoStack.clear();
        _commit(_document, recordHistory: false);
        return;
      }
      notifyListeners();
    }
  }

  static bool _hasTextChanges(List<DocPage> a, List<DocPage> b) {
    if (a.length != b.length) return true;
    for (var p = 0; p < a.length; p++) {
      if (a[p].elements.length != b[p].elements.length) return true;
      for (var e = 0; e < a[p].elements.length; e++) {
        final ea = a[p].elements[e];
        final eb = b[p].elements[e];
        if (ea.id != eb.id ||
            ea.text != eb.text ||
            ea.width != eb.width ||
            ea.height != eb.height) {
          return true;
        }
        if (ea.tableRows != eb.tableRows || ea.tableCols != eb.tableCols) {
          return true;
        }
        for (var r = 0; r < ea.safeTableRows; r++) {
          for (var c = 0; c < ea.safeTableCols; c++) {
            if (ea.tableCellText(r, c) != eb.tableCellText(r, c)) return true;
          }
        }
      }
    }
    return false;
  }

  void _clearTableCellState() {
    _tableEditingElementId = null;
    _tableEditingRow = null;
    _tableEditingCol = null;
  }

  DocElement? _elementById(String id) {
    for (final el in activePage.elements) {
      if (el.id == id) return el;
    }
    return null;
  }

  // ---------------------------------------------------------------- Tables --

  /// Opens the floating in-place editor for a table cell and selects the table.
  ///
  /// This is what makes "cell editors appear immediately" when a table is
  /// added: [addTableElement] calls it for the top-left cell right away.
  void startEditingTableCell(String id, int row, int col) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.table || el.locked) return;
    if (row < 0 || row >= el.safeTableRows) return;
    if (col < 0 || col >= el.safeTableCols) return;
    if (_editingElementId != null || isEditingTableCell) {
      stopEditingText();
    }
    _textEditSnapshot ??= _document;
    _selectedIds
      ..clear()
      ..add(id);
    _editingElementId = null;
    _tableEditingElementId = id;
    _tableEditingRow = row;
    _tableEditingCol = col;
    notifyListeners();
  }

  void stopEditingTableCell() {
    if (!isEditingTableCell) return;
    stopEditingText();
  }

  /// Writes [text] into the cell and records a single undo step using the value
  /// that existed when the editor was opened.
  void updateTableCellText(String id, int row, int col, String text) {
    final el = _elementById(id);
    if (el == null) return;
    final updated = _setCellValue(el, row, col, text);
    updateElement(updated, recordHistory: false);
    final auto = fitTableToContent(updated);
    if (auto.id != updated.id ||
        auto.width != updated.width ||
        auto.height != updated.height) {
      updateElement(auto, recordHistory: false);
    }
  }

  /// Closes the cell editor and registers one undo entry for the whole edit.
  void commitTableCellEdit() {
    stopEditingText();
  }

  OfficialDocument _replaceElement(OfficialDocument doc, DocElement element) {
    final pages = List<DocPage>.from(doc.pages);
    final page = pages[_activePageIndex];
    pages[_activePageIndex] = page.copyWith(
      elements: page.elements
          .map((e) => e.id == element.id ? element : e)
          .toList(),
    );
    return doc.copyWith(pages: pages);
  }

  DocElement _setCellValue(DocElement el, int row, int col, String text) {
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final data = List<List<String>>.generate(
      rows,
      (r) => List<String>.generate(cols, (c) => el.tableCellText(r, c)),
    );
    data[row][col] = text;
    return el.copyWith(tableData: data, tableRows: rows, tableCols: cols);
  }

  /// Inserts a row at [index] (clamped) and keeps column width factors.
  void insertTableRow(String id, int index) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.table) return;
    if (el.safeTableRows >= 60) return;
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final data = List<List<String>>.generate(
      rows,
      (r) => List<String>.generate(cols, (c) => el.tableCellText(r, c)),
    );
    data.insert(index.clamp(0, rows), List<String>.filled(cols, ''));
    final heights = List<double>.from(el.effectiveTableRowHeightsMm());
    heights.insert(index.clamp(0, heights.length), heights.isEmpty ? 8 : heights.first);
    final sum = heights.fold<double>(0, (a, b) => a + b);
    final factors = [for (final h in heights) h / sum * heights.length];
    final updated = el.copyWith(
      tableRows: rows + 1,
      tableData: data,
      tableRowHeights: factors,
    );
    updateElement(updated);
    final auto = fitTableToContent(updated);
    if (auto.height > updated.height) {
      updateElement(auto, recordHistory: false);
    }
    _editingElementId = null;
  }

  void deleteTableRow(String id, int index) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.table || el.safeTableRows <= 1) {
      return;
    }
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final data = List<List<String>>.generate(
      rows,
      (r) => List<String>.generate(cols, (c) => el.tableCellText(r, c)),
    );
    data.removeAt(index.clamp(0, rows - 1));
    final heights = List<double>.from(el.effectiveTableRowHeightsMm());
    if (heights.length > 1) heights.removeAt(index.clamp(0, heights.length - 1));
    final sum = heights.fold<double>(0, (a, b) => a + b);
    final factors = [for (final h in heights) h / sum * heights.length];
    final updated = el.copyWith(
      tableRows: rows - 1,
      tableData: data,
      tableRowHeights: factors,
    );
    updateElement(updated);
    if (_tableEditingElementId == id) {
      _clearTableCellState();
    }
  }

  void insertTableColumn(String id, int index) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.table) return;
    if (el.safeTableCols >= 20) return;
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final data = List<List<String>>.generate(rows, (r) {
      final row = List<String>.generate(cols, (c) => el.tableCellText(r, c));
      row.insert(index.clamp(0, cols), '');
      return row;
    });
    final widths = List<double>.from(el.effectiveTableColWidthsMm());
    widths.insert(index.clamp(0, widths.length), widths.isEmpty ? 30 : widths.first);
    final sum = widths.fold<double>(0, (a, b) => a + b);
    final factors = [for (final w in widths) w / sum * widths.length];
    final updated = el.copyWith(
      tableCols: cols + 1,
      tableData: data,
      tableColWidths: factors,
    );
    updateElement(updated);
    if (_tableEditingElementId == id) {
      _clearTableCellState();
    }
  }

  void deleteTableColumn(String id, int index) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.table || el.safeTableCols <= 1) {
      return;
    }
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    final data = List<List<String>>.generate(rows, (r) {
      final row = List<String>.generate(cols, (c) => el.tableCellText(r, c));
      row.removeAt(index.clamp(0, cols - 1));
      return row;
    });
    final widths = List<double>.from(el.effectiveTableColWidthsMm());
    if (widths.length > 1) widths.removeAt(index.clamp(0, widths.length - 1));
    final sum = widths.fold<double>(0, (a, b) => a + b);
    final factors = [for (final w in widths) w / sum * widths.length];
    final updated = el.copyWith(
      tableCols: cols - 1,
      tableData: data,
      tableColWidths: factors,
    );
    updateElement(updated);
    if (_tableEditingElementId == id) {
      _clearTableCellState();
    }
  }

  void copyTableRow(String id, int index) {
    final el = _elementById(id);
    if (el == null) return;
    _rowClipboard = List<String>.generate(
      el.safeTableCols,
      (c) => el.tableCellText(index, c),
    );
    notifyListeners();
  }

  void pasteTableRow(String id, int index) {
    final el = _elementById(id);
    final row = _rowClipboard;
    if (el == null || row == null) return;
    final data = List<List<String>>.generate(
      el.safeTableRows,
      (r) => List<String>.generate(
        el.safeTableCols,
        (c) => r == index ? (c < row.length ? row[c] : '') : el.tableCellText(r, c),
      ),
    );
    updateElement(el.copyWith(tableData: data));
  }

  void copyTableCell(String id, int row, int col) {
    final el = _elementById(id);
    if (el == null) return;
    _cellClipboard = el.tableCellText(row, col);
    notifyListeners();
  }

  void pasteTableCell(String id, int row, int col) {
    final el = _elementById(id);
    final text = _cellClipboard;
    if (el == null || text == null) return;
    updateElement(_setCellValue(el, row, col, text));
  }

  /// Grows the table rectangle so every cell fully shows its text.
  ///
  /// Row heights and column widths are measured with the same `TextPainter`
  /// configuration used by the renderer, therefore what fits on screen also
  /// fits in the exported PDF. The table only ever grows here; explicit manual
  /// resizing is still possible afterwards.
  DocElement fitTableToContent(DocElement el) {
    if (el.type != ElementType.table) return el;
    final rows = el.safeTableRows;
    final cols = el.safeTableCols;
    const pxPerMm = 3.2;
    final rowHeights = <double>[];
    final colWidths = List<double>.from(el.effectiveTableColWidthsMm());

    // 1) Row heights from wrapped line counts.
    for (var r = 0; r < rows; r++) {
      var maxLines = 1;
      for (var c = 0; c < cols; c++) {
        final lines = el.tableCellLineCount(r, c, pxPerMmOverride: pxPerMm);
        if (lines > maxLines) maxLines = lines;
      }
      // Line height mirrors the renderer (1.35 em) and the vertical cell
      // padding is counted twice, once per side — the old 2.1 factor left
      // growing tables a hair short of their text.
      final needed =
          maxLines * el.tableFontSizeMm * 1.35 + el.cellPaddingMm * 2 * 1.05;
      rowHeights.add(needed.clamp(4.0, 220.0));
    }

    // 2) Column widths grow for unbroken long words so they never clip.
    for (var c = 0; c < cols; c++) {
      var widest = 0.0;
      for (var r = 0; r < rows; r++) {
        final text = el.tableCellText(r, c);
        if (text.isEmpty) continue;
        final longestWord = text
            .split(RegExp(r'\s+'))
            .fold<String>('', (a, b) => b.length > a.length ? b : a);
        final painter = TextPainter(
          text: TextSpan(
            text: longestWord,
            style: TextStyle(
              fontFamily: el.textStyle.fontFamily,
              fontSize: el.tableFontSizeMm * pxPerMm,
              fontWeight: r == 0 ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          textDirection: TextDirection.rtl,
        )..layout();
        widest = widest > painter.width / pxPerMm ? widest : painter.width / pxPerMm;
      }
      final needed = widest + el.cellPaddingMm * 2 * 1.05;
      if (needed > colWidths[c]) colWidths[c] = needed;
    }

    // 3) Apply only when the content really needs more room.
    final targetHeight = rowHeights.fold<double>(0, (a, b) => a + b);
    final targetWidth = colWidths.fold<double>(0, (a, b) => a + b);
    if (targetHeight <= el.height + 0.15 && targetWidth <= el.width + 0.15) {
      return el;
    }
    // Absolute millimetre row heights / column widths are stored so the table
    // grows exactly as much as its text needs. Manual resizing afterwards
    // re-normalises these lists proportionally (see [resizeTableTo]).
    final page = activePage;
    return el.copyWith(
      height: targetHeight.clamp(el.height, page.heightMm),
      width: targetWidth.clamp(el.width, page.widthMm),
      tableRowHeights: [for (final h in rowHeights) h],
      tableColWidths: [for (final w in colWidths) w],
    );
  }

  /// Applies a free-form rectangle to a table (drag of any edge or corner) and
  /// scales the stored row heights / column widths proportionally.
  void resizeTableTo(
    DocElement el, {
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    final widths = el.effectiveTableColWidthsMm();
    final heights = el.effectiveTableRowHeightsMm();
    final wSum = widths.fold<double>(0, (a, b) => a + b);
    final hSum = heights.fold<double>(0, (a, b) => a + b);
    final updated = el.copyWith(
      x: x,
      y: y,
      width: width,
      height: height,
      tableColWidths: [
        for (final w in widths) wSum <= 0 ? 1 : w / wSum * width,
      ],
      tableRowHeights: [
        for (final h in heights) hSum <= 0 ? 1 : h / hSum * height,
      ],
    );
    updateElement(updated, recordHistory: false);
  }

  // ---------------------------------------------------------------- Frames --

  static const int framesPerRow = 5;

  DocElement addFrameElement({
    FrameKind frameKind = FrameKind.doubleLine,
    String? name,
    double x = 12,
    double y = 12,
    double width = 186,
    double height = 273,
    int strokeColorValue = 0xFF0F2744,
    double strokeWidthMm = 0.9,
    double innerGapMm = 2.4,
    bool selectAfterInsert = true,
  }) {
    // A page frame belongs *behind* the letter content: inserting it on top
    // used to cover the whole sheet and block tapping any text underneath.
    final minZ = activePage.elements.isEmpty
        ? 0
        : activePage.elements
            .map((e) => e.zIndex)
            .reduce((a, b) => a < b ? a : b) - 1;
    final el = DocElement(
      id: _uuid.v4(),
      name: name ?? 'إطار ${FrameKind.values.indexOf(frameKind) + 1}',
      type: ElementType.frame,
      frameKind: frameKind,
      frameInnerGapMm: innerGapMm,
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: minZ,
      strokeColorValue: strokeColorValue,
      strokeWidthMm: strokeWidthMm,
      fillColorValue: 0x00000000,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    _canvasTool = CanvasTool.select;
    if (selectAfterInsert) {
      selectElement(el.id);
    } else {
      notifyListeners();
    }
    return el;
  }

  /// Names of the ten frames, index 0..9 (used by the gallery dialog).
  List<FrameKind> get frameGallery => FrameKind.values;


  // Page update helper
  void _updateActivePage(
    DocPage Function(DocPage page) updater, {
    bool recordHistory = true,
    bool reconcileFlow = true,
  }) {
    final pages = List<DocPage>.from(_document.pages);
    pages[_activePageIndex] = updater(pages[_activePageIndex]);
    _commit(
      _document.copyWith(pages: pages),
      recordHistory: recordHistory,
      reconcileFlow: reconcileFlow,
    );
  }

  // Element CRUD
  DocElement addTextElement({
    String text = 'نص رسمي جديد',
    double x = 40,
    double y = 100,
    double width = 120,
    double height = 16,
    String name = 'نص جديد',
  }) {
    final nextZ = _nextZIndex();
    final el = DocElement(
      id: _uuid.v4(),
      name: name,
      type: ElementType.text,
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: nextZ,
      text: text,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    selectElement(el.id);
    return el;
  }

  DocElement addImageElement({
    required String imagePath,
    required bool isBundledAsset,
    String? assetId,
    String name = 'صورة / شعار',
    double x = 80,
    double y = 30,
    double width = 36,
    double height = 36,
  }) {
    final el = DocElement(
      id: _uuid.v4(),
      name: name,
      type: ElementType.image,
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: _nextZIndex(),
      assetId: assetId,
      imagePath: imagePath,
      isBundledAsset: isBundledAsset,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    selectElement(el.id);
    return el;
  }

  DocElement addShapeElement({
    ShapeKind shapeKind = ShapeKind.rectangle,
    String name = 'شكل',
    double x = 60,
    double y = 90,
    double width = 50,
    double height = 30,
    int strokeColorValue = 0xFF0F2744,
    int fillColorValue = 0x120F2744,
  }) {
    final el = DocElement(
      id: _uuid.v4(),
      name: name,
      type: ElementType.shape,
      shapeKind: shapeKind,
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: _nextZIndex(),
      strokeColorValue: strokeColorValue,
      fillColorValue: fillColorValue,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    selectElement(el.id);
    return el;
  }

  DocElement addLineElement({
    double x = 20,
    double y = 80,
    double width = 170,
    int strokeColorValue = 0xFF000000,
    double strokeWidthMm = 0.6,
  }) {
    final el = DocElement(
      id: _uuid.v4(),
      name: 'خط فاصل',
      type: ElementType.line,
      x: x,
      y: y,
      width: width,
      height: 1.5,
      zIndex: _nextZIndex(),
      strokeColorValue: strokeColorValue,
      strokeWidthMm: strokeWidthMm,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    selectElement(el.id);
    return el;
  }

  DocElement addTableElement({
    int rows = 4,
    int cols = 4,
    double x = 20,
    double y = 130,
    double width = 170,
    double height = 50,
  }) {
    final data = List.generate(
      rows,
      (r) => List.generate(
        cols,
        (c) => r == 0 ? 'عمود ${cols - c}' : '',
      ),
    );
    final el = DocElement(
      id: _uuid.v4(),
      name: 'جدول رسمي',
      type: ElementType.table,
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: _nextZIndex(),
      tableRows: rows,
      tableCols: cols,
      tableData: data,
    );
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, el]),
    );
    selectElement(el.id);
    // Requirement: cell editors must be reachable immediately after adding a
    // table — open the floating editor on the first editable body cell.
    startEditingTableCell(el.id, rows > 1 ? 1 : 0, 0);
    return el;
  }

  void updateElement(
    DocElement updated, {
    bool recordHistory = true,
  }) {
    // Editing a flowed body chunk (on page 1 or a continuation page) writes
    // back into the single source text element so pagination stays lossless.
    if (TextFlowEngine.isFlowBodyChunk(updated)) {
      updateElementTextSlice(updated, updated.text, recordHistory: recordHistory);
      return;
    }
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) => e.id == updated.id ? updated : e)
            .toList(),
      ),
      recordHistory: recordHistory,
      reconcileFlow: recordHistory && _editingElementId == null,
    );
  }

  void moveSelectedBy(double dxMm, double dyMm, {bool recordHistory = false}) {
    moveElementsBy(_selectedIds, dxMm, dyMm, recordHistory: recordHistory);
  }

  /// Live drag of the current selection (no flow reconciliation mid-gesture).
  void dragSelectedBy(double dxMm, double dyMm) =>
      dragElementsBy(_selectedIds, dxMm, dyMm);

  /// Moves exactly [ids] (locked elements excluded) without consulting the
  /// live selection. Live drags capture the set once at drag start and keep
  /// using it for the whole gesture, so a selection change mid-drag — e.g. a
  /// marquee finishing over neighbouring elements — can never drag them too.
  void moveElementsBy(
    Iterable<String> ids,
    double dxMm,
    double dyMm, {
    bool recordHistory = false,
    bool reconcileFlow = true,
  }) {
    final targets = ids.toSet();
    if (targets.isEmpty) return;
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements.map((e) {
          if (!targets.contains(e.id) || e.locked) return e;
          return e.copyWith(x: e.x + dxMm, y: e.y + dyMm);
        }).toList(),
      ),
      recordHistory: recordHistory,
      reconcileFlow: reconcileFlow,
    );
  }

  /// Live geometry update used by canvas drags.
  ///
  /// Text-flow reconciliation is deliberately skipped here: it classifies
  /// elements as the page "tail" by comparing their `y` with the flowed body's
  /// bottom edge and physically relocates them to the last continuation page.
  /// Running it on every pointer delta made elements jump between pages — and
  /// dragged neighbouring elements along — while the finger crossed other
  /// elements. The drag finishes with a single [reflowText] call instead.
  void dragElementsBy(Iterable<String> ids, double dxMm, double dyMm) =>
      moveElementsBy(ids, dxMm, dyMm, reconcileFlow: false);

  /// Live/committed edit of the **visible page slice** of a text element.
  ///
  /// For flowed elements (page-1 source or continuation chunk), [newSlice] is
  /// spliced into the source element's full text range; pagination runs once
  /// when [recordHistory] is true (or when the inline edit session closes).
  void updateElementTextSlice(
    DocElement target,
    String newSlice, {
    bool recordHistory = false,
  }) {
    if (TextFlowEngine.hasFlowRange(target)) {
      final merged = TextFlowEngine.mergeChunkEditIntoSource(
        _document,
        target.copyWith(text: newSlice),
      );
      if (merged != null) {
        final next = TextFlowEngine.isFlowBodyChunk(target)
            ? _replaceElement(merged, target.copyWith(text: newSlice))
            : merged;
        _commit(
          next,
          recordHistory: recordHistory,
          reconcileFlow: recordHistory && _editingElementId == null,
        );
        return;
      }
    }
    updateElement(target.copyWith(text: newSlice), recordHistory: recordHistory);
  }

  /// Keyboard arrow-key nudge with one undo entry per invocation.
  void nudgeSelected(double dxMm, double dyMm) {
    if (_selectedIds.isEmpty || _editingElementId != null || isEditingTableCell) {
      return;
    }
    moveSelectedBy(dxMm, dyMm, recordHistory: true);
  }

  void recordSnapshotForDragStart() {
    _undoStack.add(_document);
    if (_undoStack.length > _maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void deleteSelected() {
    if (_selectedIds.isEmpty) return;
    var doc = _document;
    // Deleting a flowed body chunk removes that text slice from the source.
    final chunks = activePage.elements
        .where(
          (e) =>
              _selectedIds.contains(e.id) &&
              !e.locked &&
              TextFlowEngine.isFlowBodyChunk(e),
        )
        .toList();
    for (final chunk in chunks) {
      final merged = TextFlowEngine.mergeChunkEditIntoSource(
        doc,
        chunk.copyWith(text: ''),
      );
      if (merged != null) doc = merged;
    }
    final pageId = activePage.id;
    final pages = doc.pages.map((p) {
      if (p.id != pageId) return p;
      return p.copyWith(
        elements: p.elements
            .where((e) => !_selectedIds.contains(e.id) || e.locked)
            .toList(),
      );
    }).toList();
    _selectedIds.clear();
    _editingElementId = null;
    _textEditSnapshot = null;
    _commit(doc.copyWith(pages: pages));
  }

  // Clipboard
  void copySelected({bool syncSystemClipboard = false}) {
    final els = selectedElements.where((e) => e.visible).toList();
    if (els.isEmpty) return;
    _clipboard = els.map((e) => e.copyWith()).toList();
    if (syncSystemClipboard) {
      final plain = clipboardPlainText(_clipboard);
      if (plain.isNotEmpty) {
        Clipboard.setData(ClipboardData(text: plain)).catchError(
          (Object error, StackTrace stack) {
            DiagnosticsService.instance
                .captureError('clipboard.copy', error, stack);
          },
        );
      }
    }
    notifyListeners();
  }

  void cutSelected({bool syncSystemClipboard = false}) {
    copySelected(syncSystemClipboard: syncSystemClipboard);
    if (_clipboard.isEmpty) return;
    deleteSelected();
  }

  /// Extracts shareable plain text from copied elements (tables become TSV).
  static String clipboardPlainText(List<DocElement> elements) {
    final parts = <String>[];
    for (final e in elements) {
      if (e.type == ElementType.text && e.text.isNotEmpty) {
        parts.add(e.text);
      } else if (e.type == ElementType.table) {
        for (var r = 0; r < e.safeTableRows; r++) {
          parts.add(
            List.generate(e.safeTableCols, (c) => e.tableCellText(r, c))
                .join('\t'),
          );
        }
      }
    }
    return parts.join('\n');
  }

  void pasteClipboard({Offset? centerMm}) {
    if (_clipboard.isEmpty) return;
    if (_editingElementId != null) stopEditingText();
    if (isEditingTableCell) commitTableCellEdit();
    var z = _nextZIndex();
    final page = activePage;
    final groupRemap = <String, String>{};

    var minX = double.infinity;
    var minY = double.infinity;
    for (final e in _clipboard) {
      if (e.x < minX) minX = e.x;
      if (e.y < minY) minY = e.y;
    }

    final pasted = _clipboard.map((e) {
      var nx = centerMm != null ? centerMm.dx + (e.x - minX) : e.x + 6;
      var ny = centerMm != null ? centerMm.dy + (e.y - minY) : e.y + 6;
      // Keep pasted content on the page whenever its size allows.
      if (nx + e.width > page.widthMm - 4) {
        nx = (page.widthMm - page.marginRightMm - e.width).clamp(2.0, page.widthMm);
      }
      if (ny + e.height > page.heightMm - 4) {
        ny = (page.heightMm - page.marginBottomMm - e.height).clamp(2.0, page.heightMm);
      }
      String? newGroupId;
      final oldGroup = e.groupId;
      if (oldGroup != null) {
        newGroupId = groupRemap.putIfAbsent(oldGroup, _uuid.v4);
      }
      return e.copyWith(
        id: _uuid.v4(),
        name: '${e.name} (نسخة)',
        x: nx < 0 ? 2.0 : nx,
        y: ny < 0 ? 2.0 : ny,
        zIndex: z++,
        locked: false,
        groupId: newGroupId,
        clearGroupId: oldGroup == null,
        metadata: Map<String, dynamic>.from(e.metadata)
          ..remove(TextFlowEngine.managedKey)
          ..remove(TextFlowEngine.sourceElementKey)
          ..remove(TextFlowEngine.roleKey)
          ..remove(TextFlowEngine.startKey)
          ..remove(TextFlowEngine.endKey),
      );
    }).toList();
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, ...pasted]),
    );
    _canvasTool = CanvasTool.select;
    _selectedIds
      ..clear()
      ..addAll(pasted.map((e) => e.id));
    notifyListeners();
  }

  /// Pastes copied elements when available, otherwise inserts system plain
  /// text as a new editable text element near the page centre.
  Future<void> pasteFromSystemClipboard() async {
    if (_clipboard.isNotEmpty) {
      pasteClipboard();
      return;
    }
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return;
      addTextElement(
        text: text,
        name: 'نص ملصوق',
        x: activePage.marginLeftMm + 8,
        y: activePage.heightMm * 0.4,
        width: (activePage.widthMm -
                activePage.marginLeftMm -
                activePage.marginRightMm -
                16)
            .clamp(40.0, activePage.widthMm - 8),
        height: 24,
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('clipboard.paste', error, stack);
    }
  }

  void duplicateSelected() {
    copySelected();
    pasteClipboard();
  }

  // Grouping
  void groupSelected() {
    if (_selectedIds.length < 2) return;
    final gid = _uuid.v4();
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) =>
                _selectedIds.contains(e.id) ? e.copyWith(groupId: gid) : e)
            .toList(),
      ),
    );
  }

  void ungroupSelected() {
    if (_selectedIds.isEmpty) return;
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) => _selectedIds.contains(e.id)
                ? e.copyWith(clearGroupId: true)
                : e)
            .toList(),
      ),
    );
  }

  // Layer ordering
  void bringForward(String id) {
    final sorted = activePage.sortedElements;
    final idx = sorted.indexWhere((e) => e.id == id);
    if (idx < 0 || idx >= sorted.length - 1) return;
    final current = sorted[idx];
    final next = sorted[idx + 1];
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements.map((e) {
          if (e.id == current.id) return e.copyWith(zIndex: next.zIndex + 1);
          return e;
        }).toList(),
      ),
    );
  }

  void sendBackward(String id) {
    final sorted = activePage.sortedElements;
    final idx = sorted.indexWhere((e) => e.id == id);
    if (idx <= 0) return;
    final current = sorted[idx];
    final prev = sorted[idx - 1];
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements.map((e) {
          if (e.id == current.id) return e.copyWith(zIndex: prev.zIndex - 1);
          return e;
        }).toList(),
      ),
    );
  }

  void toggleElementVisibility(String id) {
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) => e.id == id ? e.copyWith(visible: !e.visible) : e)
            .toList(),
      ),
    );
  }

  void toggleElementLock(String id) {
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) => e.id == id ? e.copyWith(locked: !e.locked) : e)
            .toList(),
      ),
    );
  }

  // Alignment relative to page margins (default) or to the selection bounds.
  void alignSelected(
    AlignmentAction action, {
    AlignmentTarget target = AlignmentTarget.pageMargins,
  }) {
    if (_selectedIds.isEmpty) return;
    final page = activePage;
    final bounds = target == AlignmentTarget.selectionBounds
        ? selectionBoundsMm
        : null;
    if (target == AlignmentTarget.selectionBounds &&
        (bounds == null || _selectedIds.length < 2)) {
      return;
    }

    final left = bounds?.left ?? page.marginLeftMm;
    final right = bounds?.right ?? (page.widthMm - page.marginRightMm);
    final top = bounds?.top ?? page.marginTopMm;
    final bottom = bounds?.bottom ?? (page.heightMm - page.marginBottomMm);
    final centerX = bounds != null ? bounds.center.dx : page.widthMm / 2;
    final centerY = bounds != null ? bounds.center.dy : page.heightMm / 2;

    _updateActivePage(
      (p) => p.copyWith(
        elements: p.elements.map((e) {
          if (!_selectedIds.contains(e.id) || e.locked) return e;
          switch (action) {
            case AlignmentAction.left:
              return e.copyWith(x: _roundMm(left));
            case AlignmentAction.centerH:
              return e.copyWith(x: _roundMm(centerX - e.width / 2));
            case AlignmentAction.right:
              return e.copyWith(x: _roundMm(right - e.width));
            case AlignmentAction.top:
              return e.copyWith(y: _roundMm(top));
            case AlignmentAction.centerV:
              return e.copyWith(y: _roundMm(centerY - e.height / 2));
            case AlignmentAction.bottom:
              return e.copyWith(y: _roundMm(bottom - e.height));
          }
        }).toList(),
      ),
    );
  }

  void alignSelectedToSelection(AlignmentAction action) =>
      alignSelected(action, target: AlignmentTarget.selectionBounds);

  /// Distributes >= 3 unlocked selected elements with equal *edge gaps* along
  /// [axis], keeping the outermost pair fixed. When elements overlap (negative
  /// gap sum), falls back to equal centre-to-centre spacing.
  void distributeSelected(DistributeAxis axis) {
    final movable = selectedElements.where((e) => !e.locked).toList();
    if (movable.length < 3) return;
    final horizontal = axis == DistributeAxis.horizontal;
    double start(DocElement e) => horizontal ? e.x : e.y;
    double size(DocElement e) => horizontal ? e.width : e.height;
    double center(DocElement e) => start(e) + size(e) / 2;

    final bounds = selectionBoundsMm!;
    final spanStart = horizontal ? bounds.left : bounds.top;
    final spanEnd = horizontal ? bounds.right : bounds.bottom;
    final totalSize = movable.fold<double>(0, (sum, e) => sum + size(e));
    final freeSpace = (spanEnd - spanStart) - totalSize;

    final sorted = List<DocElement>.from(movable)
      ..sort((a, b) => start(a).compareTo(start(b)));
    final targets = <String, double>{};

    if (freeSpace >= -0.01) {
      final gap = freeSpace / (sorted.length - 1);
      var cursor = spanStart;
      for (final e in sorted) {
        targets[e.id] = cursor;
        cursor += size(e) + gap;
      }
    } else {
      sorted.sort((a, b) => center(a).compareTo(center(b)));
      final firstCenter = center(sorted.first);
      final lastCenter = center(sorted.last);
      final step = (lastCenter - firstCenter) / (sorted.length - 1);
      for (var i = 0; i < sorted.length; i++) {
        targets[sorted[i].id] = firstCenter + step * i - size(sorted[i]) / 2;
      }
    }

    _updateActivePage(
      (p) => p.copyWith(
        elements: p.elements.map((e) {
          final target = targets[e.id];
          if (target == null) return e;
          final rounded = _roundMm(target);
          return horizontal ? e.copyWith(x: rounded) : e.copyWith(y: rounded);
        }).toList(),
      ),
    );
  }

  /// Matches width and/or height of all unlocked selected elements to the
  /// primary (first-selected) element.
  void matchSelectedSize({bool width = true, bool height = false}) {
    if (!width && !height) return;
    final reference = primarySelectedElement;
    if (reference == null || _selectedIds.length < 2) return;
    _updateActivePage(
      (p) => p.copyWith(
        elements: p.elements.map((e) {
          if (!_selectedIds.contains(e.id) || e.locked || e.id == reference.id) {
            return e;
          }
          var updated = e;
          if (width) updated = updated.copyWith(width: reference.width);
          if (height) updated = updated.copyWith(height: reference.height);
          if (updated.type == ElementType.table) {
            final colWidths = e.effectiveTableColWidthsMm();
            final rowHeights = e.effectiveTableRowHeightsMm();
            final wSum = colWidths.fold<double>(0, (a, b) => a + b);
            final hSum = rowHeights.fold<double>(0, (a, b) => a + b);
            updated = updated.copyWith(
              tableColWidths: [
                for (final w in colWidths)
                  wSum <= 0 ? 1.0 : w / wSum * updated.width,
              ],
              tableRowHeights: [
                for (final h in rowHeights)
                  hSum <= 0 ? 1.0 : h / hSum * updated.height,
              ],
            );
          }
          return updated;
        }).toList(),
      ),
    );
  }

  static double _roundMm(double value) => (value * 100).roundToDouble() / 100;

  // Page management
  void selectPage(int index) {
    if (index < 0 || index >= _document.pages.length) return;
    if (_editingElementId != null || isEditingTableCell) stopEditingText();
    _activePageIndex = index;
    _selectedIds.clear();
    _editingElementId = null;
    _clearTableCellState();
    notifyListeners();
  }

  void addPage() {
    final newPage = DocPage(
      id: _uuid.v4(),
      name: 'صفحة ${_document.pages.length + 1}',
    );
    _commit(_document.copyWith(pages: [..._document.pages, newPage]));
    _activePageIndex = _document.pages.length - 1;
    _selectedIds.clear();
    notifyListeners();
  }

  void duplicateActivePage() {
    if (_editingElementId != null) stopEditingText();
    final src = activePage;
    final groupRemap = <String, String>{};
    final clone = src.copyWith(
      id: _uuid.v4(),
      name: 'صفحة منسوخة',
      clearFlowSource: true,
      flowSequence: 0,
      elements: src.elements.map((e) {
        final oldGroup = e.groupId;
        final newGroup =
            oldGroup == null ? null : groupRemap.putIfAbsent(oldGroup, _uuid.v4);
        return e.copyWith(
          id: _uuid.v4(),
          locked: TextFlowEngine.isManagedFlowElement(e) &&
                  e.metadata[TextFlowEngine.roleKey] == 'chrome'
              ? e.locked
              : false,
          groupId: newGroup,
          clearGroupId: oldGroup == null,
          clearFieldKey: e.fieldKey == TextFlowEngine.continuationFieldKey,
          metadata: Map<String, dynamic>.from(e.metadata)
            ..remove(TextFlowEngine.managedKey)
            ..remove(TextFlowEngine.sourceElementKey)
            ..remove(TextFlowEngine.roleKey)
            ..remove(TextFlowEngine.startKey)
            ..remove(TextFlowEngine.endKey),
        );
      }).toList(),
    );
    final pages = List<DocPage>.from(_document.pages)
      ..insert(_activePageIndex + 1, clone);
    _commit(_document.copyWith(pages: pages));
    _activePageIndex =
        _document.pages.indexWhere((p) => p.id == clone.id);
    _selectedIds.clear();
    notifyListeners();
  }

  void deleteActivePage() {
    if (_document.pages.length <= 1) return;
    if (_editingElementId != null) stopEditingText();
    var doc = _document;
    final target = doc.pages[_activePageIndex];

    if (target.flowSourcePageId != null) {
      // Deleting an auto-flow continuation page removes its body slice from
      // the source text and reflows the remaining pages.
      for (final el in target.elements.where(TextFlowEngine.isFlowBodyChunk)) {
        final merged = TextFlowEngine.mergeChunkEditIntoSource(
          doc,
          el.copyWith(text: ''),
        );
        if (merged != null) doc = merged;
      }
      final hasUserExtras =
          target.elements.any((e) => !TextFlowEngine.isManagedFlowElement(e));
      if (!hasUserExtras) {
        _selectedIds.clear();
        _commit(doc);
        return;
      }
    }

    final removedIds = <String>{target.id};
    if (target.flowSourcePageId == null) {
      removedIds.addAll(
        doc.pages
            .where((p) => p.flowSourcePageId == target.id)
            .map((p) => p.id),
      );
    }
    final pages = doc.pages.where((p) => !removedIds.contains(p.id)).toList();
    if (pages.isEmpty) return;
    _selectedIds.clear();
    _commit(doc.copyWith(pages: pages));
  }

  void toggleActivePageOrientation() {
    _updateActivePage(
      (p) => p.copyWith(widthMm: p.heightMm, heightMm: p.widthMm),
    );
  }

  void updatePageReferenceOverlay({
    String? imagePath,
    bool? isBundled,
    double? opacity,
    bool? show,
  }) {
    _updateActivePage(
      (p) => p.copyWith(
        referenceImagePath: imagePath,
        referenceIsBundled: isBundled,
        referenceOpacity: opacity,
        showReferenceOverlay: show,
      ),
    );
  }

  void updatePageBackgroundColor(int colorValue) {
    _updateActivePage(
      (p) => p.copyWith(backgroundColorValue: colorValue),
    );
  }

  /// Replaces the affiliated directorate in all header fields of the active
  /// page (`directorate`, `ministry`, `ministry_en`) so any ministry letter can
  /// be reissued from another directorate in one tap.
  void applyDirectorateHeader({
    String? directorateId,
    String? directorateAr,
    String? directorateLabelAr,
    String? ministryAr,
    String? headerEn,
    String? footerText,
  }) {
    final pages = List<DocPage>.from(_document.pages);
    final p = pages[_activePageIndex];
    pages[_activePageIndex] = p.copyWith(
      elements: p.elements.map((e) {
        // Generated ministry templates tag their Arabic header as `issuer_ar`
        // (both HQ and directorate letters); `fieldKey` survives template ID
        // cloning and project save/load, unlike element IDs.
        final isGeneratedArHeader =
            e.fieldKey == 'issuer_ar' || e.fieldKey == 'directorate';
        if (isGeneratedArHeader && directorateAr != null) {
          return e.copyWith(text: directorateAr);
        }
        if (e.fieldKey == 'ministry' && ministryAr != null) {
          return e.copyWith(text: ministryAr);
        }
        if (e.fieldKey == 'ministry_en' && headerEn != null) {
          return e.copyWith(text: headerEn);
        }
        if (e.fieldKey == 'footer' && footerText != null) {
          return e.copyWith(text: footerText);
        }
        return e;
      }).toList(),
    );
    final nextMeta = Map<String, dynamic>.from(_document.metadata);
    if (directorateId != null) {
      nextMeta['directorateId'] = directorateId;
    }
    if (directorateLabelAr != null) {
      nextMeta['directorateName'] = directorateLabelAr;
    } else if (directorateAr != null) {
      nextMeta['directorateName'] = directorateAr;
    }
    _commit(_document.copyWith(pages: pages, metadata: nextMeta));
  }

  int _nextZIndex() {
    if (activePage.elements.isEmpty) return 1;
    return activePage.elements
            .map((e) => e.zIndex)
            .reduce((a, b) => a > b ? a : b) +
        1;
  }

  bool isElementOutOfBounds(DocElement el) {
    final p = activePage;
    return el.x < 0 ||
        el.y < 0 ||
        el.x + el.width > p.widthMm ||
        el.y + el.height > p.heightMm;
  }

  // ------------------------------------------------- Smart fields & phrases --

  /// Applies semantic quick-fill values (and manual custom fields) in a single
  /// undoable transaction, then re-paginates any overflowing body text.
  void applySmartFields(
    Map<SmartFieldId, String> values, {
    Map<String, String>? manualFields,
    String? targetElementId,
    bool resolveManualTokens = true,
  }) {
    if (_editingElementId != null) stopEditingText();
    if (isEditingTableCell) commitTableCellEdit();
    final next = SmartFieldBinder.applyToDocument(
      _document,
      values: values,
      manualFields: manualFields,
      targetElementId: targetElementId,
      resolveManualTokens: resolveManualTokens,
    );
    _commit(next);
  }

  /// Inserts a ready-made phrase either into a semantic field slot (greeting,
  /// body, outro, closing, addressee, CC) or into a specific text element.
  void insertPhrase(
    PhraseItem phrase, {
    SmartFieldId? targetField,
    String? intoElementId,
    bool append = true,
  }) {
    if (_editingElementId != null) stopEditingText();
    final values = SmartFieldBinder.extractValues(_document);
    final manual = SmartFieldBinder.extractManualFields(_document);
    final resolved =
        SmartFieldBinder.resolveTokens(phrase.text, values, manual);

    if (intoElementId != null) {
      DocElement? target;
      for (final page in _document.pages) {
        for (final el in page.elements) {
          if (el.id == intoElementId && el.type == ElementType.text) {
            target = el;
          }
        }
      }
      if (target != null && !target.locked) {
        final existing = target.text;
        final nextText = !append || existing.trim().isEmpty
            ? resolved
            : '$existing${existing.endsWith('\n') ? '' : '\n'}$resolved';
        updateElement(target.copyWith(text: nextText));
        return;
      }
    }

    var slot = targetField ?? phrase.effectiveTargetField ?? SmartFieldId.body;
    var working = _document;
    var fellBackToBody = false;
    if (!_hasSemanticSlot(working, slot)) {
      final seedKey = _creatableSlotKeys[slot] ??
          (slot == SmartFieldId.greeting ? 'body' : null);
      if (seedKey == null) {
        // Never drop an inserted phrase silently: fall back to the letter body.
        slot = SmartFieldId.body;
        fellBackToBody = true;
      }
      final key = seedKey ?? 'body';
      if (!_hasTemplateKey(working, key)) {
        working = _seedSlotElement(working, key);
      }
    }
    if (fellBackToBody) {
      final current = (values[SmartFieldId.body] ?? '').trim();
      values[SmartFieldId.body] =
          current.isEmpty ? resolved : '$current\n\n$resolved';
    } else if (slot == SmartFieldId.body && append) {
      final current = (values[slot] ?? '').trim();
      values[slot] =
          current.isEmpty ? resolved : '$current\n\n$resolved';
    } else if (slot == SmartFieldId.cc && append) {
      final current = (values[slot] ?? '').trim();
      values[slot] = current.isEmpty ? resolved : '$current\n$resolved';
    } else {
      values[slot] = resolved;
    }
    _commit(
      SmartFieldBinder.applyToDocument(
        working,
        values: values,
        manualFields: manual,
      ),
    );
  }

  static const _creatableSlotKeys = <SmartFieldId, String>{
    SmartFieldId.body: 'body',
    SmartFieldId.cc: 'cc',
    SmartFieldId.closing: 'closing',
    SmartFieldId.subject: 'subject',
    SmartFieldId.addressee: 'addressee',
  };

  static bool _hasSemanticSlot(OfficialDocument doc, SmartFieldId slot) {
    final keys = SmartFieldBinder.definitions
        .where((d) => d.id == slot)
        .expand((d) => d.templateKeys)
        .toSet();
    if (slot == SmartFieldId.greeting) keys.add('body');
    for (final page in doc.pages) {
      if (page.flowSourcePageId != null) continue;
      for (final el in page.elements) {
        if (el.type == ElementType.text &&
            el.fieldKey != null &&
            keys.contains(el.fieldKey)) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _hasTemplateKey(OfficialDocument doc, String key) {
    for (final page in doc.pages) {
      if (page.flowSourcePageId != null) continue;
      if (page.elements.any(
        (e) => e.type == ElementType.text && e.fieldKey == key,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Adds an empty (or prefix-seeded) bound element on the active source page
  /// without committing history; the caller's `_commit` records one undo step.
  OfficialDocument _seedSlotElement(OfficialDocument doc, String key) {
    if (doc.pages.isEmpty) return doc;
    final index = activePageIndex < doc.pages.length &&
            doc.pages[activePageIndex].flowSourcePageId == null
        ? activePageIndex
        : doc.pages.indexWhere((p) => p.flowSourcePageId == null);
    if (index < 0) return doc;
    final page = doc.pages[index];
    final fullW = page.widthMm - page.marginLeftMm - page.marginRightMm;
    final x = page.marginLeftMm;
    final (y, w, h, name, seed) = switch (key) {
      'addressee' => (44.0, fullW, 12.0, 'الجهة المخاطبة', 'إلى / '),
      'subject' => (58.0, fullW, 10.0, 'الموضوع', 'م / '),
      'closing' => (
        page.heightMm - page.marginBottomMm - 56.0,
        fullW,
        10.0,
        'العبارة الختامية',
        '',
      ),
      'cc' => (
        page.heightMm - page.marginBottomMm - 44.0,
        78.0,
        38.0,
        'نسخة منه إلى',
        'نسخة منه إلى:',
      ),
      _ => (74.0, fullW, 120.0, 'متن الكتاب', ''),
    };
    final maxZ = page.elements.fold<int>(
      0,
      (m, e) => e.zIndex > m ? e.zIndex : m,
    );
    final el = DocElement(
      id: _uuid.v4(),
      name: name,
      type: ElementType.text,
      x: key == 'cc' ? page.widthMm - page.marginRightMm - w : x,
      y: y,
      width: w,
      height: h,
      zIndex: maxZ + 1,
      fieldKey: key,
      text: seed,
    );
    final pages = List<DocPage>.from(doc.pages);
    pages[index] = page.copyWith(elements: [...page.elements, el]);
    return doc.copyWith(pages: pages);
  }

  // ------------------------------------------------------- Attachments -----

  void updateAttachments(
    List<DocAttachment> nextAttachments, {
    bool syncSmartField = true,
  }) {
    var next = _document.copyWith(attachments: nextAttachments);
    if (syncSmartField) {
      final values = SmartFieldBinder.extractValues(next);
      values[SmartFieldId.attachments] =
          SmartFieldBinder.summarizeAttachments(next);
      next = SmartFieldBinder.applyToDocument(next, values: values)
          .copyWith(attachments: nextAttachments);
    }
    _commit(next);
  }

  // --------------------------------------------------------- Text flow -----

  void setAutoTextFlow(bool enabled) {
    if (_document.autoTextFlow == enabled) return;
    if (_editingElementId != null) stopEditingText();
    _commit(_document.copyWith(autoTextFlow: enabled));
  }

  void setShowPageNumbers(bool enabled) {
    if (_document.showPageNumbers == enabled) return;
    _commit(_document.copyWith(showPageNumbers: enabled));
  }

  void setPageNumberFormat(PageNumberFormat format) {
    if (_document.pageNumberFormat == format) return;
    _commit(_document.copyWith(pageNumberFormat: format));
  }

  /// Enables/disables automatic pagination on any text element.
  void setElementFlowable(String id, bool flowable) {
    final el = _elementById(id);
    if (el == null || el.type != ElementType.text) return;
    final meta = Map<String, dynamic>.from(el.metadata);
    if (flowable) {
      meta['flowable'] = true;
      meta.remove('noFlow');
    } else {
      meta.remove('flowable');
      if (el.fieldKey == 'body') meta['noFlow'] = true;
    }
    updateElement(el.copyWith(metadata: meta));
  }

  /// Re-runs pagination immediately (e.g. after changing page margins).
  void reflowText() {
    if (_editingElementId != null) stopEditingText();
    _commit(_document, recordHistory: false);
  }
}
