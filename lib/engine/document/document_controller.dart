import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../domain/document_models.dart';

enum AlignmentAction {
  left,
  centerH,
  right,
  top,
  centerV,
  bottom,
}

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

  // Table editing state — the cell opened by the floating in-place editor.
  String? _tableEditingElementId;
  int? _tableEditingRow;
  int? _tableEditingCol;
  String _tableEditingOriginalText = '';

  // Clipboard used when cutting/pasting table rows & columns.
  List<String>? _rowClipboard;
  String? _cellClipboard;

  DocumentController(OfficialDocument initialDocument)
      : _document = initialDocument;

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

  /// Switches between the Select/Move tool and the Hand/Pan tool.
  ///
  /// Leaving Select mode commits any open inline text/cell editor and clears
  /// the selection so resize handles never intercept panning gestures.
  void setCanvasTool(CanvasTool tool) {
    final hadEditing = _editingElementId != null || isEditingTableCell;
    if (isEditingTableCell) {
      commitTableCellEdit();
    }
    if (tool == CanvasTool.pan) {
      _selectedIds.clear();
    }
    _editingElementId = null;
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

  void _commit(OfficialDocument nextDoc, {bool recordHistory = true}) {
    if (recordHistory) {
      _undoStack.add(_document);
      if (_undoStack.length > _maxHistory) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }
    _document = nextDoc.copyWith(updatedAt: DateTime.now());
    _isDirty = true;
    notifyListeners();
  }

  void undo() {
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
    if (_editingElementId != id) {
      _editingElementId = null;
    }
    notifyListeners();
  }

  void clearSelection() {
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
    final matches = activePage.elements.where((e) => e.id == id);
    final el = matches.isEmpty ? null : matches.first;
    if (el == null || el.locked || el.type != ElementType.text) return;
    _selectedIds
      ..clear()
      ..add(id);
    _editingElementId = id;
    _clearTableCellState();
    notifyListeners();
  }

  void stopEditingText() {
    if (_editingElementId != null || isEditingTableCell) {
      _editingElementId = null;
      _clearTableCellState();
      notifyListeners();
    }
  }

  void _clearTableCellState() {
    _tableEditingElementId = null;
    _tableEditingRow = null;
    _tableEditingCol = null;
    _tableEditingOriginalText = '';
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
    _selectedIds
      ..clear()
      ..add(id);
    _editingElementId = null;
    _tableEditingElementId = id;
    _tableEditingRow = row;
    _tableEditingCol = col;
    _tableEditingOriginalText = el.tableCellText(row, col);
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
    if (!isEditingTableCell) return;
    final id = _tableEditingElementId!;
    final row = _tableEditingRow!;
    final col = _tableEditingCol!;
    final original = _tableEditingOriginalText;
    final el = _elementById(id);
    _clearTableCellState();
    if (el != null) {
      final current = el.tableCellText(row, col);
      if (current != original) {
        // Rewind the live text to the original, snapshot, then re-apply.
        final reverted = _setCellValue(el, row, col, original);
        _document = _replaceElement(_document, reverted);
        recordSnapshotForDragStart();
        _document = _replaceElement(_document, el);
        _isDirty = true;
      }
    }
    notifyListeners();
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
  }) {
    final pages = List<DocPage>.from(_document.pages);
    pages[_activePageIndex] = updater(pages[_activePageIndex]);
    _commit(_document.copyWith(pages: pages), recordHistory: recordHistory);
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
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .map((e) => e.id == updated.id ? updated : e)
            .toList(),
      ),
      recordHistory: recordHistory,
    );
  }

  void moveSelectedBy(double dxMm, double dyMm, {bool recordHistory = false}) {
    if (_selectedIds.isEmpty) return;
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements.map((e) {
          if (!_selectedIds.contains(e.id) || e.locked) return e;
          return e.copyWith(x: e.x + dxMm, y: e.y + dyMm);
        }).toList(),
      ),
      recordHistory: recordHistory,
    );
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
    _updateActivePage(
      (page) => page.copyWith(
        elements: page.elements
            .where((e) => !_selectedIds.contains(e.id) || e.locked)
            .toList(),
      ),
    );
    _selectedIds.clear();
    _editingElementId = null;
  }

  // Clipboard
  void copySelected() {
    _clipboard = selectedElements.map((e) => e.copyWith()).toList();
    notifyListeners();
  }

  void cutSelected() {
    copySelected();
    deleteSelected();
  }

  void pasteClipboard() {
    if (_clipboard.isEmpty) return;
    var z = _nextZIndex();
    final pasted = _clipboard.map((e) {
      return e.copyWith(
        id: _uuid.v4(),
        name: '${e.name} (نسخة)',
        x: e.x + 6,
        y: e.y + 6,
        zIndex: z++,
        locked: false,
      );
    }).toList();
    _updateActivePage(
      (page) => page.copyWith(elements: [...page.elements, ...pasted]),
    );
    _selectedIds
      ..clear()
      ..addAll(pasted.map((e) => e.id));
    notifyListeners();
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

  // Alignment relative to page margins
  void alignSelected(AlignmentAction action) {
    if (_selectedIds.isEmpty) return;
    final page = activePage;
    _updateActivePage(
      (p) => p.copyWith(
        elements: p.elements.map((e) {
          if (!_selectedIds.contains(e.id) || e.locked) return e;
          switch (action) {
            case AlignmentAction.left:
              return e.copyWith(x: page.marginLeftMm);
            case AlignmentAction.centerH:
              return e.copyWith(x: (page.widthMm - e.width) / 2);
            case AlignmentAction.right:
              return e.copyWith(x: page.widthMm - page.marginRightMm - e.width);
            case AlignmentAction.top:
              return e.copyWith(y: page.marginTopMm);
            case AlignmentAction.centerV:
              return e.copyWith(y: (page.heightMm - e.height) / 2);
            case AlignmentAction.bottom:
              return e.copyWith(
                  y: page.heightMm - page.marginBottomMm - e.height);
          }
        }).toList(),
      ),
    );
  }

  // Page management
  void selectPage(int index) {
    if (index < 0 || index >= _document.pages.length) return;
    _activePageIndex = index;
    _selectedIds.clear();
    _editingElementId = null;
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
    final src = activePage;
    final clone = src.copyWith(
      id: _uuid.v4(),
      name: '${src.name} (نسخة)',
      elements: src.elements.map((e) => e.copyWith(id: _uuid.v4())).toList(),
    );
    final pages = List<DocPage>.from(_document.pages)
      ..insert(_activePageIndex + 1, clone);
    _commit(_document.copyWith(pages: pages));
    _activePageIndex += 1;
    _selectedIds.clear();
    notifyListeners();
  }

  void deleteActivePage() {
    if (_document.pages.length <= 1) return;
    final pages = List<DocPage>.from(_document.pages)
      ..removeAt(_activePageIndex);
    _commit(_document.copyWith(pages: pages));
    if (_activePageIndex >= _document.pages.length) {
      _activePageIndex = _document.pages.length - 1;
    }
    _selectedIds.clear();
    notifyListeners();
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
        // Generated ministry templates tag the Arabic header `hd_ar` as
        // `ministry` (HQ letters) or `directorate` (directorate letters);
        // both must follow a directorate switch.
        final isGeneratedArHeader = e.fieldKey == 'directorate' ||
            (e.fieldKey == 'ministry' && e.id.startsWith('hd_'));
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
}
