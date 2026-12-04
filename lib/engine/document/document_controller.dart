import 'package:flutter/foundation.dart';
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
    _isDirty = true;
    notifyListeners();
  }

  void renameDocument(String newName) {
    if (newName.trim().isEmpty) return;
    _commit(_document.copyWith(name: newName.trim()));
  }

  // View settings
  void setZoom(double value) {
    _zoom = value.clamp(0.25, 4.0);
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
    notifyListeners();
  }

  void startEditingText(String id) {
    final matches = activePage.elements.where((e) => e.id == id);
    final el = matches.isEmpty ? null : matches.first;
    if (el == null || el.locked || el.type != ElementType.text) return;
    _selectedIds
      ..clear()
      ..add(id);
    _editingElementId = id;
    notifyListeners();
  }

  void stopEditingText() {
    if (_editingElementId != null) {
      _editingElementId = null;
      notifyListeners();
    }
  }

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
