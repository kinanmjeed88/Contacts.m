import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/document/text_flow_engine.dart';
import '../../engine/rendering/document_renderer.dart';
import 'editor_shortcuts.dart';
import 'package:collection/collection.dart';

/// Which sides of the selection are being dragged.
enum ResizeEdge { left, top, right, bottom }

class EditorCanvas extends StatefulWidget {
  final DocumentController controller;

  const EditorCanvas({super.key, required this.controller});

  @override
  State<EditorCanvas> createState() => EditorCanvasState();
}

class EditorCanvasState extends State<EditorCanvas> {
  final TextEditingController _inlineTextController = TextEditingController();
  final FocusNode _inlineFocusNode = FocusNode();
  final TextEditingController _cellTextController = TextEditingController();
  final FocusNode _cellFocusNode = FocusNode();
  final FocusNode _canvasFocusNode = FocusNode(debugLabel: 'editor-canvas');

  /// Single source of truth for viewport pan & zoom. The page itself is always
  /// laid out at [AppConstants.basePxPerMm]; zoom lives purely in this matrix,
  /// keeping pinch-zoom, the zoom buttons and the status-bar percentage in
  /// perfect sync.
  final TransformationController _viewController = TransformationController();
  double _lastKnownScale = 1.0;
  Size _viewportSize = Size.zero;
  Size _contentSize = Size.zero;
  bool _didInitialFit = false;

  /// Active touch/mouse pointers on the canvas (used for two-finger pan/pinch
  /// while single-finger page panning is locked during element editing).
  final Map<int, Offset> _activePointers = <int, Offset>{};
  Offset? _multiPrevFocalLocal;
  double? _multiPrevSpan;

  bool _pointerOnElement = false;
  bool _manipulating = false;

  /// True while the *current* pointer press was consumed by an element (body
  /// or resize handle). Unlike [_pointerOnElement] — which `_beginManipulation`
  /// also raises for marquees — this is only set by element handlers, so the
  /// rubber-band marquee can reliably ignore presses that started on an
  /// element. The element hit box is translucent, which lets the same press
  /// reach the empty-paper listener behind the elements; without this guard
  /// dragging an element would also marquee-select everything it crosses.
  bool _pressLandedOnElement = false;
  Offset? _lastDoubleTapLocal;

  // Element moving & handle resizing are driven by raw pointer deltas rather
  // than PanGestureRecognizer: InteractiveViewer always attaches an internal
  // ScaleGestureRecognizer even when panEnabled/scaleEnabled are false, which
  // competes in the gesture arena and swallows short element drags.
  int? _bodyDragPointer;
  String? _bodyDragElementId;
  Offset _bodyDragAccum = Offset.zero;
  bool _bodyDragStarted = false;
  bool _suppressTapAfterDrag = false;
  int? _resizePointer;
  String? _resizeElementId;

  /// Elements locked in when the current body drag started. Only these move
  /// for the rest of the gesture, so a selection change mid-drag (stray
  /// marquee, group update…) can never start dragging other elements.
  Set<String>? _bodySelectionAtDragStart;

  String? _lastEditingId;
  String? _lastCellKey;

  // Rubber-band (marquee) multi-selection on empty paper in Select mode.
  int? _marqueePointer;
  Offset? _marqueeStartLocal;
  Offset? _marqueeCurrentLocal;
  bool _marqueeAdditive = false;
  bool _marqueeActive = false;

  static const double _minScale = 0.2;
  static const double _maxScale = 4.0;

  /// Fits the page inside the viewport (used when toggling Focus mode).
  void fitToPage({bool widthOnly = false, bool retryNextFrame = true}) {
    if (_viewportSize.isEmpty || _contentSize.isEmpty) {
      if (retryNextFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            fitToPage(widthOnly: widthOnly, retryNextFrame: false);
          }
        });
      }
      return;
    }
    _fitPage(widthOnly: widthOnly);
  }

  /// Inserts [text] at the live caret of whichever in-place editor is open.
  /// Returns `false` when no inline text/cell editor currently has focus so the
  /// caller can route the insertion to a semantic field instead.
  bool insertTextAtCaret(String text) {
    if (text.isEmpty) return false;
    if (widget.controller.editingElementId != null) {
      final current = _inlineTextController.value;
      final selection = current.selection;
      final full = current.text;
      final start = selection.isValid ? selection.start : full.length;
      final end = selection.isValid ? selection.end : full.length;
      final safeStart = start.clamp(0, full.length);
      final safeEnd = end.clamp(safeStart, full.length);
      final next = full.replaceRange(safeStart, safeEnd, text);
      final caret = safeStart + text.length;
      _inlineTextController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: caret),
      );
      return true;
    }
    if (widget.controller.isEditingTableCell) {
      final current = _cellTextController.value;
      final selection = current.selection;
      final full = current.text;
      final start = selection.isValid ? selection.start : full.length;
      final end = selection.isValid ? selection.end : full.length;
      final safeStart = start.clamp(0, full.length);
      final safeEnd = end.clamp(safeStart, full.length);
      final next = full.replaceRange(safeStart, safeEnd, text);
      final caret = safeStart + text.length;
      _cellTextController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: caret),
      );
      return true;
    }
    return false;
  }

  /// Restores keyboard focus to the open inline editor after a modal sheet
  /// (phrase bank / quick fill / search) closes.
  void restoreEditorFocus() {
    if (!mounted) return;
    if (widget.controller.editingElementId != null) {
      _inlineFocusNode.requestFocus();
    } else if (widget.controller.isEditingTableCell) {
      _cellFocusNode.requestFocus();
    }
  }

  /// Selects an element and reveals it on screen (used by document search).
  void revealElement(String elementId, {bool retryNextFrame = true}) {
    final el = widget.controller.activePage.elements
        .where((e) => e.id == elementId)
        .firstOrNull;
    if (el == null) return;
    if (_viewportSize.isEmpty) {
      if (retryNextFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) revealElement(elementId, retryNextFrame: false);
        });
      }
      return;
    }
    const pxPerMm = AppConstants.basePxPerMm;
    final centerScene = Offset(
      16 + (el.x + el.width / 2) * pxPerMm,
      16 + (el.y + el.height / 2) * pxPerMm,
    );
    final scale = math.max(_lastKnownScale, 0.85).clamp(_minScale, _maxScale);
    final focal = _viewportSize.center(Offset.zero);
    _setMatrixAround(
      scale: scale,
      viewportFocal: focal,
      sceneFocal: centerScene,
    );
  }

  @override
  void initState() {
    super.initState();
    _viewController.addListener(_onViewTransformChanged);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant EditorCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _viewController.removeListener(_onViewTransformChanged);
    _viewController.dispose();
    _inlineTextController.dispose();
    _inlineFocusNode.dispose();
    _cellTextController.dispose();
    _cellFocusNode.dispose();
    _canvasFocusNode.dispose();
    super.dispose();
  }

  void _onViewTransformChanged() {
    if (!mounted) return;
    final scale = _viewController.value.getMaxScaleOnAxis();
    if ((scale - _lastKnownScale).abs() < 0.0005) return;
    _lastKnownScale = scale;
    // Rebuild selection handles so they keep a constant on-screen touch size.
    setState(() {});
    if ((scale - widget.controller.zoom).abs() > 0.002) {
      widget.controller.setZoom(scale);
    }
  }

  void _syncInlineController(DocElement? editingEl) {
    if (editingEl != null && _lastEditingId != editingEl.id) {
      _lastEditingId = editingEl.id;
      _inlineTextController.text = TextFlowEngine.editableTextOf(editingEl);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _inlineFocusNode.requestFocus();
      });
    } else if (editingEl == null) {
      final hadEditor = _lastEditingId != null;
      _lastEditingId = null;
      if (hadEditor) _refocusCanvasNextFrame();
    }
  }

  DocElement? _tableBeingEdited(DocumentController ctrl, DocPage page) {
    final id = ctrl.tableEditingElementId;
    if (id == null) return null;
    final matches = page.elements.where(
      (e) => e.id == id && e.type == ElementType.table,
    );
    return matches.isEmpty ? null : matches.first;
  }

  void _syncCellController(DocElement? table, DocumentController ctrl) {
    if (table == null) {
      final hadCell = _lastCellKey != null;
      _lastCellKey = null;
      if (hadCell) _refocusCanvasNextFrame();
      return;
    }
    final key = '${table.id}:${ctrl.tableEditingRow}:${ctrl.tableEditingCol}';
    if (_lastCellKey == key) return;
    _lastCellKey = key;
    _cellTextController.text = table.tableCellText(
      ctrl.tableEditingRow ?? 0,
      ctrl.tableEditingCol ?? 0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _cellFocusNode.requestFocus();
      _cellTextController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _cellTextController.text.length,
      );
    });
  }

  // ------------------------------------------------------------ viewport maths

  void _setMatrixAround({
    required double scale,
    required Offset viewportFocal,
    required Offset sceneFocal,
  }) {
    final clamped = scale.clamp(_minScale, _maxScale);
    _viewController.value = Matrix4.identity()
      ..translate(viewportFocal.dx, viewportFocal.dy)
      ..scale(clamped)
      ..translate(-sceneFocal.dx, -sceneFocal.dy);
  }

  void _fitPage({bool widthOnly = false}) {
    if (_viewportSize.isEmpty || _contentSize.isEmpty) return;
    final fitW = (_viewportSize.width - 12) / _contentSize.width;
    final fitH = (_viewportSize.height - 12) / _contentSize.height;
    final scale = (widthOnly ? fitW : math.min(fitW, fitH))
        .clamp(_minScale, 1.0)
        .toDouble();
    final scaledW = _contentSize.width * scale;
    final scaledH = _contentSize.height * scale;
    final dx = math.max(6.0, (_viewportSize.width - scaledW) / 2);
    final dy = scaledH <= _viewportSize.height - 12
        ? math.max(6.0, (_viewportSize.height - scaledH) / 2)
        : 8.0;
    _lastKnownScale = scale;
    _viewController.value = Matrix4.identity()
      ..translate(dx, dy)
      ..scale(scale);
    if ((widget.controller.zoom - scale).abs() > 0.002) {
      widget.controller.setZoom(scale);
    }
    setState(() {});
  }

  void _applyExternalZoom(double zoom) {
    if (_viewportSize.isEmpty) return;
    final focal = _viewportSize.center(Offset.zero);
    final sceneFocal = _viewController.toScene(focal);
    _setMatrixAround(scale: zoom, viewportFocal: focal, sceneFocal: sceneFocal);
  }

  // ------------------------------------------------------------ pointer input

  bool _viewerGesturesEnabled(DocumentController ctrl) {
    if (ctrl.canvasTool == CanvasTool.pan) return true;
    if (_marqueePointer != null) return false;
    // Select mode: whenever an element is selected, touched, or manipulated,
    // single-finger gestures belong exclusively to the element — never the page.
    return ctrl.selectedIds.isEmpty && !_pointerOnElement && !_manipulating;
  }

  void _markElementPointerDown() {
    if (!_pointerOnElement) {
      setState(() => _pointerOnElement = true);
    }
  }

  void _beginManipulation() {
    if (!_manipulating || !_pointerOnElement) {
      setState(() {
        _manipulating = true;
        _pointerOnElement = true;
      });
    }
  }

  void _endManipulation() {
    if (_manipulating) {
      setState(() => _manipulating = false);
    }
  }

  (Offset, double) _focalAndSpan(List<Offset> pts) {
    final a = pts[0];
    final b = pts[1];
    return ((a + b) / 2, (a - b).distance);
  }

  void _refocusCanvasNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !isTextInputFocused()) {
        _canvasFocusNode.requestFocus();
      }
    });
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!isTextInputFocused()) _canvasFocusNode.requestFocus();
    _activePointers[event.pointer] = event.localPosition;
    if (_activePointers.length >= 2) {
      final (focal, span) = _focalAndSpan(
        _activePointers.values.take(2).toList(),
      );
      _multiPrevFocalLocal = focal;
      _multiPrevSpan = span > 0 ? span : 1.0;
      // A second finger means the user wants to move/zoom the page, not drag
      // the element under the first finger.
      _bodyDragPointer = null;
      _bodyDragElementId = null;
      _bodyDragStarted = false;
      _bodySelectionAtDragStart = null;
      _resizePointer = null;
      _resizeElementId = null;
      _marqueePointer = null;
      _marqueeActive = false;
      if (_manipulating) setState(() => _manipulating = false);
    }
  }

  void _onMarqueeDown(
    PointerDownEvent event,
    DocumentController ctrl,
  ) {
    if (ctrl.canvasTool != CanvasTool.select || _activePointers.length > 1) {
      return;
    }
    // A press that lands on an element also bubbles down to this empty-paper
    // listener (the element hit box is translucent). Rubber-band selection must
    // never start from such a press: while the user drags that element the
    // marquee would otherwise sweep across every element it passes and drag
    // them all along, corrupting the layout.
    if (_pressLandedOnElement) return;
    // Mouse primary drags on empty paper always marquee-select in Select mode.
    // Touch drags marquee when a selection already exists (page already locked);
    // with nothing selected, one-finger touch on empty paper still pans.
    final isMousePrimary = event.kind == PointerDeviceKind.mouse &&
        (event.buttons & kPrimaryMouseButton) != 0;
    final isTouchWithSelection = event.kind != PointerDeviceKind.mouse &&
        ctrl.selectedIds.isNotEmpty;
    if (!isMousePrimary && !isTouchWithSelection) return;

    _marqueePointer = event.pointer;
    _marqueeStartLocal = event.localPosition;
    _marqueeCurrentLocal = event.localPosition;
    _marqueeAdditive = isSelectionModifierPressed();
    _marqueeActive = false;
    _suppressTapAfterDrag = false;
    setState(() {});
  }

  void _onMarqueeMove(
    PointerMoveEvent event,
    DocumentController ctrl,
    double pxPerMm,
  ) {
    if (event.pointer != _marqueePointer || _marqueeStartLocal == null) return;
    if (_pressLandedOnElement) return;
    _marqueeCurrentLocal = event.localPosition;
    if (!_marqueeActive) {
      if ((event.localPosition - _marqueeStartLocal!).distance <= 4.0) {
        return;
      }
      _marqueeActive = true;
      // Set before pointer-up: the inner GestureDetector's onTapUp can run
      // ahead of this outer Listener's onPointerUp and would otherwise clear
      // the freshly marquee-selected elements on mouse release.
      _suppressTapAfterDrag = true;
      _beginManipulation();
    }
    final rect = _marqueeRectMm(pxPerMm);
    if (rect != null) {
      ctrl.selectInRect(rect, additive: _marqueeAdditive);
    }
    if (mounted) setState(() {});
  }

  void _onMarqueeUp(
    PointerEvent event,
    DocumentController ctrl,
    double pxPerMm,
  ) {
    if (event.pointer != _marqueePointer) return;
    if (_pressLandedOnElement) {
      // Press started on an element, not on empty paper: no marquee ran.
      _marqueePointer = null;
      _marqueeStartLocal = null;
      _marqueeCurrentLocal = null;
      _marqueeActive = false;
      return;
    }
    final wasActive = _marqueeActive;
    if (wasActive) {
      final rect = _marqueeRectMm(pxPerMm);
      if (rect != null) {
        ctrl.selectInRect(rect, additive: _marqueeAdditive);
      }
      _suppressTapAfterDrag = true;
    }
    _marqueePointer = null;
    _marqueeStartLocal = null;
    _marqueeCurrentLocal = null;
    _marqueeActive = false;
    _endManipulation();
    if (mounted) setState(() {});
  }

  Rect? _marqueeRectMm(double pxPerMm) {
    final a = _marqueeStartLocal;
    final b = _marqueeCurrentLocal;
    if (a == null || b == null) return null;
    return Rect.fromPoints(a / pxPerMm, b / pxPerMm);
  }

  void _finishBodyDrag(
    PointerEvent event,
    DocumentController ctrl, {
    required bool snap,
  }) {
    if (event.pointer != _bodyDragPointer) return;
    final didDrag = _bodyDragStarted;
    final draggedIds = _bodySelectionAtDragStart;
    _bodyDragPointer = null;
    _bodyDragElementId = null;
    _bodyDragStarted = false;
    _bodySelectionAtDragStart = null;
    if (didDrag) {
      _suppressTapAfterDrag = true;
      _endManipulation();
      if (snap) _snapPositions(ctrl, draggedIds);
      ctrl.reflowText();
    }
  }

  void _finishResize(
    PointerEvent event,
    DocumentController ctrl,
    Set<ResizeEdge> edges, {
    required bool snap,
  }) {
    if (event.pointer != _resizePointer) return;
    final id = _resizeElementId;
    _resizePointer = null;
    _resizeElementId = null;
    _endManipulation();
    if (snap && id != null) _snapResizedEdges(ctrl, id, edges);
    if (id != null) ctrl.reflowText();
  }

  void _handlePointerMove(PointerMoveEvent event, bool viewerActive) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.localPosition;
    if (viewerActive || _activePointers.length < 2) return;

    final (focal, span) = _focalAndSpan(
      _activePointers.values.take(2).toList(),
    );
    final prevFocal = _multiPrevFocalLocal ?? focal;
    final prevSpan = _multiPrevSpan ?? span;
    _multiPrevFocalLocal = focal;
    _multiPrevSpan = span > 0 ? span : 1.0;
    if (prevSpan <= 0 || span <= 0) return;

    final currentScale = _viewController.value.getMaxScaleOnAxis();
    final nextScale = (currentScale * (span / prevSpan))
        .clamp(_minScale, _maxScale)
        .toDouble();
    final sceneFocal = _viewController.toScene(prevFocal);
    _setMatrixAround(
      scale: nextScale,
      viewportFocal: focal,
      sceneFocal: sceneFocal,
    );
  }

  void _handlePointerUp(int pointer) {
    _activePointers.remove(pointer);
    if (_activePointers.length < 2) {
      _multiPrevFocalLocal = null;
      _multiPrevSpan = null;
    }
    if (_activePointers.isEmpty) {
      _pressLandedOnElement = false;
      if (_pointerOnElement) {
        setState(() => _pointerOnElement = false);
      }
    }
  }

  void _handlePointerSignal(PointerSignalEvent event, bool viewerActive) {
    if (event is! PointerScrollEvent) return;
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final zoomModifier =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
            pressed.contains(LogicalKeyboardKey.controlRight) ||
            pressed.contains(LogicalKeyboardKey.metaLeft) ||
            pressed.contains(LogicalKeyboardKey.metaRight);

    if (zoomModifier || !viewerActive) {
      final factor = math.exp(-event.scrollDelta.dy * 0.002);
      final currentScale = _viewController.value.getMaxScaleOnAxis();
      final sceneFocal = _viewController.toScene(event.localPosition);
      _setMatrixAround(
        scale: currentScale * factor,
        viewportFocal: event.localPosition,
        sceneFocal: sceneFocal,
      );
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final page = ctrl.activePage;
    const pxPerMm = AppConstants.basePxPerMm;
    final pageW = page.widthMm * pxPerMm;
    final pageH = page.heightMm * pxPerMm;
    final colors = context.appColors;
    final screenScale = _lastKnownScale;

    final editingMatches = ctrl.editingElementId == null
        ? const <DocElement>[]
        : page.elements.where((e) => e.id == ctrl.editingElementId);
    final editingEl = editingMatches.isEmpty ? null : editingMatches.first;
    _syncInlineController(editingEl);

    final editingTable = _tableBeingEdited(ctrl, page);
    _syncCellController(editingTable, ctrl);

    // External zoom buttons (zoomIn / zoomOut / resetZoom) update the matrix.
    if ((ctrl.zoom - _lastKnownScale).abs() > 0.004) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.controller.zoom == 1.0 &&
            (_lastKnownScale - 1.0).abs() > 0.004 &&
            _viewportSize.width < 700) {
          _fitPage(widthOnly: true);
        } else if ((widget.controller.zoom - _lastKnownScale).abs() > 0.004) {
          _applyExternalZoom(widget.controller.zoom);
        }
      });
    }

    final viewerActive = _viewerGesturesEnabled(ctrl);

    final pageContent = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ctrl.showRulers && !ctrl.focusMode)
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: _HorizontalRuler(
                widthMm: page.widthMm,
                pxPerMm: pxPerMm,
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ctrl.showRulers && !ctrl.focusMode)
                _VerticalRuler(
                  heightMm: page.heightMm,
                  pxPerMm: pxPerMm,
                ),
              Container(
                key: const ValueKey('page-paper'),
                width: pageW,
                height: pageH,
                decoration: BoxDecoration(
                  color: page.backgroundColor,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Empty-paper tap & marquee target sits *behind* all
                    // elements so it never fires when touching an element or
                    // resize handle.
                    Positioned.fill(
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) => _onMarqueeDown(e, ctrl),
                        onPointerMove: (e) =>
                            _onMarqueeMove(e, ctrl, pxPerMm),
                        onPointerUp: (e) => _onMarqueeUp(e, ctrl, pxPerMm),
                        onPointerCancel: (e) =>
                            _onMarqueeUp(e, ctrl, pxPerMm),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (_) {
                            if (_suppressTapAfterDrag) {
                              _suppressTapAfterDrag = false;
                              return;
                            }
                            ctrl.deselectAndCommit();
                          },
                        ),
                      ),
                    ),

                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: DocumentPagePainter(
                            page: page,
                            pxPerMm: pxPerMm,
                            includeEditorGuides: true,
                            repaint: DocumentRenderer.cacheRevision,
                            showGrid: ctrl.showGrid,
                            gridSizeMm: ctrl.gridSizeMm,
                            showMargins: ctrl.showMargins,
                            editingElementId: ctrl.editingElementId,
                            pageNumber: ctrl.activePageIndex + 1,
                            totalPages: ctrl.document.pages.length,
                            showPageNumbers: ctrl.document.showPageNumbers,
                            pageNumberFormat: ctrl.document.pageNumberFormat,
                            editorFocusBody:
                                ctrl.focusMode && ctrl.focusDimsNonBody,
                            tableEditState: editingTable == null
                                ? null
                                : TableEditState(
                                    elementId: editingTable.id,
                                    row: ctrl.tableEditingRow ?? 0,
                                    col: ctrl.tableEditingCol ?? 0,
                                  ),
                          ),
                        ),
                      ),
                    ),

                    if (_marqueeActive &&
                        _marqueePointer != null &&
                        !_pressLandedOnElement &&
                        _marqueeStartLocal != null &&
                        _marqueeCurrentLocal != null)
                      Positioned.fromRect(
                        rect: Rect.fromPoints(
                          _marqueeStartLocal!,
                          _marqueeCurrentLocal!,
                        ),
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const ValueKey('marquee-selection-box'),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.10),
                              border: Border.all(
                                color: colors.primary,
                                width: (1.3 / screenScale).clamp(0.8, 4.0),
                              ),
                            ),
                          ),
                        ),
                      ),

                    for (final el in page.sortedElements)
                      if (el.visible || editingTable?.id == el.id)
                        ..._buildElementOverlay(
                          el,
                          pxPerMm,
                          ctrl,
                          screenScale,
                        ),

                    if (editingEl != null)
                      _buildInlineTextEditor(
                        editingEl,
                        pxPerMm,
                        ctrl,
                        pageH,
                      ),

                    if (editingTable != null)
                      _buildCellEditorBubble(
                        editingTable,
                        pxPerMm,
                        ctrl,
                        pageH,
                        pageW,
                        screenScale,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        final showRulers = ctrl.showRulers && !ctrl.focusMode;
        final rulerW = showRulers ? 22.0 : 0.0;
        final rulerH = showRulers ? 20.0 : 0.0;
        _contentSize = Size(pageW + 32 + rulerW, pageH + 32 + rulerH);

        if (!_didInitialFit && _viewportSize.width > 0) {
          _didInitialFit = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fitPage();
          });
        }

        return Container(
          key: const ValueKey('editor-canvas'),
          color: colors.canvasBackdrop,
          child: Shortcuts(
            shortcuts: canvasSelectionShortcuts(),
            child: Actions(
              actions: {
                CanvasDeleteIntent: CallbackAction<CanvasDeleteIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused() ||
                        ctrl.editingElementId != null ||
                        ctrl.isEditingTableCell) {
                      return null;
                    }
                    ctrl.deleteSelected();
                    return null;
                  },
                ),
                CanvasEscapeIntent: CallbackAction<CanvasEscapeIntent>(
                  onInvoke: (_) {
                    if (ctrl.editingElementId != null ||
                        ctrl.isEditingTableCell ||
                        ctrl.selectedIds.isNotEmpty) {
                      ctrl.deselectAndCommit();
                    } else if (ctrl.focusMode) {
                      ctrl.setFocusMode(false);
                    } else if (ctrl.canvasTool == CanvasTool.pan) {
                      ctrl.activateSelectTool();
                    }
                    return null;
                  },
                ),
                CanvasSelectToolIntent: CallbackAction<CanvasSelectToolIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.activateSelectTool();
                    return null;
                  },
                ),
                CanvasPanToolIntent: CallbackAction<CanvasPanToolIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.activatePanTool();
                    return null;
                  },
                ),
                CanvasUndoIntent: CallbackAction<CanvasUndoIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.undo();
                    return null;
                  },
                ),
                CanvasRedoIntent: CallbackAction<CanvasRedoIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.redo();
                    return null;
                  },
                ),
                CanvasCopyIntent: CallbackAction<CanvasCopyIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.copySelected(syncSystemClipboard: true);
                    return null;
                  },
                ),
                CanvasCutIntent: CallbackAction<CanvasCutIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.cutSelected(syncSystemClipboard: true);
                    return null;
                  },
                ),
                CanvasPasteIntent: CallbackAction<CanvasPasteIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.pasteFromSystemClipboard();
                    return null;
                  },
                ),
                CanvasDuplicateIntent: CallbackAction<CanvasDuplicateIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.duplicateSelected();
                    return null;
                  },
                ),
                CanvasSelectAllIntent: CallbackAction<CanvasSelectAllIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.selectAllOnPage();
                    return null;
                  },
                ),
                CanvasGroupIntent: CallbackAction<CanvasGroupIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.groupSelected();
                    return null;
                  },
                ),
                CanvasUngroupIntent: CallbackAction<CanvasUngroupIntent>(
                  onInvoke: (_) {
                    if (isTextInputFocused()) return null;
                    ctrl.ungroupSelected();
                    return null;
                  },
                ),
                CanvasNudgeIntent: CallbackAction<CanvasNudgeIntent>(
                  onInvoke: (intent) {
                    if (isTextInputFocused()) return null;
                    ctrl.nudgeSelected(intent.dxMm, intent.dyMm);
                    return null;
                  },
                ),
              },
              child: Focus(
                focusNode: _canvasFocusNode,
                autofocus: true,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _handlePointerDown,
                onPointerMove: (e) => _handlePointerMove(e, viewerActive),
                  onPointerUp: (e) => _handlePointerUp(e.pointer),
                  onPointerCancel: (e) => _handlePointerUp(e.pointer),
                  onPointerSignal: (e) => _handlePointerSignal(e, viewerActive),
                  child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onDoubleTap: () {
                          if (ctrl.selectedIds.isEmpty ||
                              ctrl.canvasTool == CanvasTool.pan) {
                            _fitPage();
                          }
                        },
                        child: ClipRect(
                          // A single stable InteractiveViewer subtree is kept
                          // at all times so inline text/cell editors never lose
                          // focus when locking the page. When locked, pan/scale
                          // are marked unsupported so the page never moves,
                          // while element moving & resizing run on raw Listener
                          // pointer deltas (immune to InteractiveViewer's
                          // internal ScaleGestureRecognizer). Our outer
                          // Listener still drives two-finger pan/pinch.
                          child: InteractiveViewer(
                            key: const ValueKey('canvas-viewer'),
                            transformationController: _viewController,
                            alignment: Alignment.topLeft,
                            minScale: _minScale,
                            maxScale: _maxScale,
                            boundaryMargin:
                                const EdgeInsets.all(double.infinity),
                            constrained: false,
                            panEnabled: viewerActive,
                            scaleEnabled: viewerActive,
                            child: pageContent,
                          ),
                        ),
                      ),
                    ),
                    if (ctrl.canvasTool == CanvasTool.select &&
                        ctrl.selectedIds.isNotEmpty &&
                        !ctrl.focusMode)
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              key: const ValueKey('page-locked-hint'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.toolbar.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: colors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 12,
                                    color: colors.secondaryText,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'الورقة مثبتة للتحكم بالعنصر • اسحب بإصبعين أو استخدم أداة اليد لتحريكها',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: colors.secondaryText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInlineTextEditor(
    DocElement editingEl,
    double pxPerMm,
    DocumentController ctrl,
    double pageH,
  ) {
    return Positioned(
      key: ValueKey('inline-text-${editingEl.id}'),
      left: editingEl.x * pxPerMm,
      top: editingEl.y * pxPerMm,
      width: editingEl.width * pxPerMm,
      height: (editingEl.height * pxPerMm).clamp(36.0, pageH),
      child: Material(
        color: Colors.white.withValues(alpha: 0.95),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFB89146), width: 2),
          ),
          child: TextField(
            controller: _inlineTextController,
            focusNode: _inlineFocusNode,
            maxLines: null,
            expands: true,
            textDirection: editingEl.textStyle.isRtl
                ? TextDirection.rtl
                : TextDirection.ltr,
            textAlign: editingEl.textStyle.flutterTextAlign,
            style: TextStyle(
              fontFamily: editingEl.textStyle.fontFamily,
              fontSize: (editingEl.textStyle.fontSizeMm * pxPerMm).clamp(9, 96),
              fontWeight: editingEl.textStyle.bold
                  ? FontWeight.bold
                  : FontWeight.normal,
              fontStyle: editingEl.textStyle.italic
                  ? FontStyle.italic
                  : FontStyle.normal,
              color: editingEl.textStyle.color,
              height: editingEl.textStyle.lineHeight,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.all(2),
              isDense: true,
              filled: false,
            ),
            onChanged: (value) {
              ctrl.updateElementTextSlice(
                editingEl,
                value,
                recordHistory: false,
              );
            },
            onTapOutside: (_) {},
          ),
        ),
      ),
    );
  }

  /// Floating editor for the active table cell (constant ~300px screen width).
  Widget _buildCellEditorBubble(
    DocElement table,
    double pxPerMm,
    DocumentController ctrl,
    double pageH,
    double pageW,
    double screenScale,
  ) {
    final row = ctrl.tableEditingRow ?? 0;
    final col = ctrl.tableEditingCol ?? 0;
    final cell = table.tableCellRectMm(row, col);
    final safeScale = screenScale.clamp(0.2, 4.0);
    final baseFont = (table.tableFontSizeMm * pxPerMm).clamp(11.0, 42.0);
    final bubbleWidth =
        math.min(300.0 / safeScale, math.max(120.0, pageW - 12)).toDouble();
    final bubbleMaxHeight = (190.0 / safeScale)
        .clamp(80.0, math.max(80.0, pageH - 12))
        .toDouble();
    final maxLeft = math.max(0.0, pageW - bubbleWidth - 6).toDouble();
    final maxTop = math.max(0.0, pageH - bubbleMaxHeight - 6).toDouble();
    final bubbleLeft = (cell.left * pxPerMm).clamp(0.0, maxLeft).toDouble();
    final below = cell.bottom * pxPerMm + 6 / safeScale;
    final above = cell.top * pxPerMm - bubbleMaxHeight - 6 / safeScale;
    final bubbleTop = (below <= maxTop || above < 0 ? below : above)
        .clamp(0.0, maxTop)
        .toDouble();

    final colors = Theme.of(context).colorScheme;
    final uiScale = (1.0 / safeScale).clamp(0.5, 4.0);

    return Positioned(
      key: ValueKey('cell-editor-${table.id}-$row-$col'),
      left: bubbleLeft,
      top: bubbleTop,
      width: bubbleWidth,
      child: Transform.scale(
        scale: 1.0,
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(10),
          color: colors.surface,
          shadowColor: Colors.black45,
          child: Container(
            padding: EdgeInsets.all(8 * uiScale.clamp(0.7, 2.5)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.primary, width: 1.4),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.edit_note, size: 16, color: colors.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'صف ${row + 1} • عمود ${col + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'إنهاء تحرير الخلية',
                      icon: const Icon(Icons.check, size: 16),
                      onPressed: ctrl.commitTableCellEdit,
                    ),
                  ],
                ),
                Container(
                  constraints: BoxConstraints(
                    minHeight: 30,
                    maxHeight: math.max(40, bubbleMaxHeight - 75),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFF94A3B8)),
                  ),
                  child: TextField(
                    controller: _cellTextController,
                    focusNode: _cellFocusNode,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: table.textStyle.fontFamily,
                      fontSize: baseFont.clamp(11.0, 20.0),
                      fontWeight:
                          row == 0 ? FontWeight.bold : FontWeight.normal,
                      color: const Color(0xFF111827),
                      height: 1.35,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      hintText: 'اكتب نص الخلية…',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: Colors.black38,
                      ),
                    ),
                    onChanged: (value) => ctrl.updateTableCellText(
                      table.id,
                      row,
                      col,
                      value,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildElementOverlay(
    DocElement el,
    double pxPerMm,
    DocumentController ctrl,
    double screenScale,
  ) {
    final isSelected = ctrl.selectedIds.contains(el.id);
    final isEditing = ctrl.editingElementId == el.id;
    final isPanMode = ctrl.canvasTool == CanvasTool.pan;
    final overlay = <Widget>[];
    if (isEditing) return overlay;

    final outOfBounds = ctrl.isElementOutOfBounds(el);
    final borderColor = outOfBounds
        ? Colors.red
        : (el.locked ? Colors.orange : const Color(0xFF1976D2));

    // Full-page decorative frames & unfilled border shapes must not swallow
    // taps meant for the text inside them until the frame itself is selected.
    final borderOnlyHit = !isSelected &&
        (el.type == ElementType.frame ||
            (el.type == ElementType.shape &&
                el.fillColor.a == 0 &&
                (el.shapeKind == ShapeKind.ornateFrame ||
                    el.shapeKind == ShapeKind.doubleFrame)));
    final borderSlop = (18.0 / screenScale).clamp(6.0, 28.0);

    final widthPx = (el.width * pxPerMm).clamp(12.0, 6000.0);
    final heightPx = (el.height * pxPerMm).clamp(10.0, 6000.0);
    final minTouch = 28.0 / screenScale;

    // RenderStack never hit-tests children outside its own bounds (even with
    // Clip.none). To keep all 8 resize handles — including their outer halves
    // and the exact bottom/right corner centres — 100% hittable, a selected,
    // unlocked element gets an interactive outset ring larger than the 18 px
    // handle radius. The inner box still matches the element's exact bounds
    // for dragging, tapping and border drawing.
    final isThin = widthPx < minTouch || heightPx < minTouch;
    final outset = isSelected && !el.locked && !isPanMode
        ? 20.0 / screenScale
        : (!isSelected && isThin && !borderOnlyHit
            ? math.max(0.0, (minTouch - math.min(widthPx, heightPx)) / 2)
            : 0.0);

    final inner = _BorderOnlyHitBox(
      borderOnly: borderOnlyHit,
      slop: borderSlop,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          _pressLandedOnElement = true;
          _markElementPointerDown();
          _suppressTapAfterDrag = false;
          if (isPanMode ||
              el.locked ||
              _bodyDragPointer != null ||
              _resizePointer != null) {
            return;
          }
          _bodyDragPointer = event.pointer;
          _bodyDragElementId = el.id;
          _bodyDragAccum = Offset.zero;
          _bodyDragStarted = false;
        },
        onPointerMove: (event) {
          if (event.pointer != _bodyDragPointer ||
              _bodyDragElementId != el.id) {
            return;
          }
          if (el.locked ||
              ctrl.canvasTool == CanvasTool.pan ||
              _activePointers.length > 1) {
            _finishBodyDrag(event, ctrl, snap: false);
            return;
          }
          _bodyDragAccum += event.delta;
          if (!_bodyDragStarted) {
            // 3 px jitter guard so normal taps & double-taps never move an
            // element or push an undo entry.
            if (_bodyDragAccum.distance <= 3.0) return;
            _bodyDragStarted = true;
            _beginManipulation();
            ctrl.recordSnapshotForDragStart();
            // Authoritative drag target: dragging an element that is *not*
            // part of the current selection makes it the sole selection, so a
            // whole multi-selection only moves when the press really started
            // on one of its members.
            if (!ctrl.selectedIds.contains(el.id)) {
              ctrl.selectElement(el.id);
            }
            _bodySelectionAtDragStart = Set<String>.from(ctrl.selectedIds);
          }
          final delta = event.localDelta;
          final selection = _bodySelectionAtDragStart;
          if (selection == null) {
            ctrl.dragSelectedBy(delta.dx / pxPerMm, delta.dy / pxPerMm);
          } else {
            ctrl.dragElementsBy(
              selection,
              delta.dx / pxPerMm,
              delta.dy / pxPerMm,
            );
          }
        },
        onPointerUp: (event) => _finishBodyDrag(event, ctrl, snap: true),
        onPointerCancel: (event) => _finishBodyDrag(event, ctrl, snap: false),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapDown: (_) => _markElementPointerDown(),
          onTapUp: (details) {
            if (_suppressTapAfterDrag) {
              _suppressTapAfterDrag = false;
              return;
            }
            _endManipulation();
            if (el.type == ElementType.table && !el.locked) {
              if (!isSelected || ctrl.isEditingTableCell) {
                // First tap selects the table (and shows resize handles);
                // a second tap on the already-selected table edits cells.
                if (ctrl.tableEditingElementId != el.id) {
                  ctrl.selectElement(el.id);
                }
                if (isSelected) {
                  final local = details.localPosition / pxPerMm;
                  final cell = _cellAt(el, local.dx, local.dy);
                  ctrl.startEditingTableCell(el.id, cell.$1, cell.$2);
                }
              } else {
                final local = details.localPosition / pxPerMm;
                final cell = _cellAt(el, local.dx, local.dy);
                ctrl.startEditingTableCell(el.id, cell.$1, cell.$2);
              }
            } else if (isSelectionModifierPressed() && !el.locked) {
              ctrl.toggleElementSelection(el.id);
            } else {
              if (!isSelected) ctrl.selectElement(el.id);
            }
          },
          onDoubleTapDown: (d) => _lastDoubleTapLocal = d.localPosition,
          onDoubleTap: () {
            if (_suppressTapAfterDrag) {
              _suppressTapAfterDrag = false;
              return;
            }
            if (el.locked) return;
            if (el.type == ElementType.text) {
              ctrl.startEditingText(el.id);
            } else if (el.type == ElementType.table) {
              final local = (_lastDoubleTapLocal ?? Offset.zero) / pxPerMm;
              final cell = _cellAt(el, local.dx, local.dy);
              ctrl.startEditingTableCell(el.id, cell.$1, cell.$2);
            }
          },
          child: const SizedBox.expand(),
        ),
      ),
    );

    overlay.add(
      Positioned(
        key: ValueKey('element-overlay-${el.id}'),
        left: el.x * pxPerMm - outset,
        top: el.y * pxPerMm - outset,
        width: widthPx + outset * 2,
        height: heightPx + outset * 2,
        child: IgnorePointer(
          ignoring: isPanMode,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: outset,
                top: outset,
                width: widthPx,
                height: heightPx,
                child: inner,
              ),
              if (isSelected)
                Positioned(
                  left: outset,
                  top: outset,
                  width: widthPx,
                  height: heightPx,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: borderColor,
                          width: (1.5 / screenScale).clamp(0.8, 6.0),
                        ),
                      ),
                    ),
                  ),
                ),
              if (isSelected && !el.locked && outset > 0)
                ..._resizeHandles(
                  el,
                  ctrl,
                  borderColor,
                  pxPerMm,
                  screenScale,
                  outset: outset,
                ),
              if (TextFlowEngine.hasFlowRange(el) &&
                  !isPanMode &&
                  editingElHidden(el, ctrl))
                Positioned(
                  left: outset + 2 / screenScale,
                  bottom: outset + 2 / screenScale,
                  child: IgnorePointer(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 5 / screenScale,
                        vertical: 2 / screenScale,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F2744).withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(8 / screenScale),
                      ),
                      child: Text(
                        TextFlowEngine.isFlowBodyChunk(el)
                            ? 'تكملة المتن'
                            : 'يتابع في الصفحة التالية ↓',
                        style: TextStyle(
                          fontSize: 9.5 / screenScale,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return overlay;
  }

  static bool editingElHidden(DocElement el, DocumentController ctrl) =>
      ctrl.editingElementId != el.id;

  /// Grid-snaps exactly the elements that took part in the finished gesture
  /// ([ids]) instead of whatever happens to be selected by then.
  void _snapPositions(DocumentController ctrl, Set<String>? ids) {
    if (!ctrl.snapToGrid) return;
    final targets = ids ?? ctrl.selectedIds;
    if (targets.isEmpty) return;
    final updates = <DocElement>[];
    for (final el in ctrl.activePage.elements) {
      if (!targets.contains(el.id) || el.locked) continue;
      final sx = ctrl.snapValue(el.x);
      final sy = ctrl.snapValue(el.y);
      if ((sx - el.x).abs() > 0.01 || (sy - el.y).abs() > 0.01) {
        updates.add(el.copyWith(x: sx, y: sy));
      }
    }
    for (final u in updates) {
      ctrl.updateElement(u, recordHistory: false);
    }
  }

  (int, int) _cellAt(DocElement table, double dx, double dy) {
    final widths = table.effectiveTableColWidthsMm();
    final heights = table.effectiveTableRowHeightsMm();
    var acc = 0.0;
    var col = 0;
    for (var i = 0; i < widths.length; i++) {
      acc += widths[i];
      col = i;
      if (dx <= acc) break;
    }
    acc = 0.0;
    var row = 0;
    for (var i = 0; i < heights.length; i++) {
      acc += heights[i];
      row = i;
      if (dy <= acc) break;
    }
    return (row, col);
  }

  /// Eight finger-friendly resize handles (four corners + four edges).
  ///
  /// Every handle exposes a ≥ 34 logical-pixel *screen* hit box regardless of
  /// zoom level, while drawing a crisp ~11px dot, so touch resizing works
  /// reliably even when the A4 sheet is fitted to a phone screen.
  List<Widget> _resizeHandles(
    DocElement el,
    DocumentController ctrl,
    Color borderColor,
    double pxPerMm,
    double screenScale, {
    required double outset,
  }) {
    final safeScale = screenScale.clamp(0.2, 4.0);
    final cornerHit = 36.0 / safeScale;
    final edgeHit = 34.0 / safeScale;
    final edgeThin = 28.0 / safeScale;
    final cornerDot = 11.0 / safeScale;
    final edgeDot = 9.0 / safeScale;
    final stroke = (2.0 / safeScale).clamp(1.0, 6.0);

    Widget dot(
      String name,
      Set<ResizeEdge> edges, {
      required MouseCursor cursor,
      required double hitW,
      required double hitH,
      required double visualSize,
      bool circle = true,
    }) {
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          _pressLandedOnElement = true;
          _markElementPointerDown();
          if (_resizePointer != null) return;
          _resizePointer = event.pointer;
          _resizeElementId = el.id;
          _beginManipulation();
          ctrl.recordSnapshotForDragStart();
        },
        onPointerMove: (event) {
          if (event.pointer != _resizePointer || _resizeElementId != el.id) {
            return;
          }
          if (_activePointers.length > 1) {
            _finishResize(event, ctrl, edges, snap: false);
            return;
          }
          final current = ctrl.activePage.elements
                  .where((e) => e.id == el.id)
                  .firstOrNull ??
              el;
          _applyResize(current, ctrl, edges, event.localDelta, pxPerMm);
        },
        onPointerUp: (event) => _finishResize(event, ctrl, edges, snap: true),
        onPointerCancel: (event) =>
            _finishResize(event, ctrl, edges, snap: false),
        child: MouseRegion(
          cursor: cursor,
          child: SizedBox(
            key: ValueKey('resize-handle-${el.id}-$name'),
            width: hitW,
            height: hitH,
            child: Center(
              child: Container(
                width: visualSize,
                height: visualSize,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: borderColor, width: stroke),
                  shape: circle ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius:
                      circle ? null : BorderRadius.circular(2 / safeScale),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 2 / safeScale,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final ch = cornerHit / 2;
    // Edge handles are added FIRST and corner handles LAST: Stack hit-tests
    // children from last to first, so on small elements (where a 34 px edge
    // strip spans the entire side) the 36 px corner boxes always win the touch
    // instead of being shadowed by the edge handles.
    return [
      Positioned(
        left: outset - edgeThin / 2,
        top: outset,
        bottom: outset,
        child: Center(
          child: dot(
            'left',
            const {ResizeEdge.left},
            cursor: SystemMouseCursors.resizeLeftRight,
            hitW: edgeThin,
            hitH: edgeHit,
            visualSize: edgeDot,
            circle: false,
          ),
        ),
      ),
      Positioned(
        right: outset - edgeThin / 2,
        top: outset,
        bottom: outset,
        child: Center(
          child: dot(
            'right',
            const {ResizeEdge.right},
            cursor: SystemMouseCursors.resizeLeftRight,
            hitW: edgeThin,
            hitH: edgeHit,
            visualSize: edgeDot,
            circle: false,
          ),
        ),
      ),
      Positioned(
        left: outset,
        right: outset,
        top: outset - edgeThin / 2,
        child: Center(
          child: dot(
            'top',
            const {ResizeEdge.top},
            cursor: SystemMouseCursors.resizeUpDown,
            hitW: edgeHit,
            hitH: edgeThin,
            visualSize: edgeDot,
            circle: false,
          ),
        ),
      ),
      Positioned(
        left: outset,
        right: outset,
        bottom: outset - edgeThin / 2,
        child: Center(
          child: dot(
            'bottom',
            const {ResizeEdge.bottom},
            cursor: SystemMouseCursors.resizeUpDown,
            hitW: edgeHit,
            hitH: edgeThin,
            visualSize: edgeDot,
            circle: false,
          ),
        ),
      ),
      Positioned(
        left: outset - ch,
        top: outset - ch,
        child: dot(
          'topLeft',
          const {ResizeEdge.left, ResizeEdge.top},
          cursor: SystemMouseCursors.resizeUpLeft,
          hitW: cornerHit,
          hitH: cornerHit,
          visualSize: cornerDot,
        ),
      ),
      Positioned(
        right: outset - ch,
        top: outset - ch,
        child: dot(
          'topRight',
          const {ResizeEdge.right, ResizeEdge.top},
          cursor: SystemMouseCursors.resizeUpRight,
          hitW: cornerHit,
          hitH: cornerHit,
          visualSize: cornerDot,
        ),
      ),
      Positioned(
        left: outset - ch,
        bottom: outset - ch,
        child: dot(
          'bottomLeft',
          const {ResizeEdge.left, ResizeEdge.bottom},
          cursor: SystemMouseCursors.resizeDownLeft,
          hitW: cornerHit,
          hitH: cornerHit,
          visualSize: cornerDot,
        ),
      ),
      Positioned(
        right: outset - ch,
        bottom: outset - ch,
        child: dot(
          'bottomRight',
          const {ResizeEdge.right, ResizeEdge.bottom},
          cursor: SystemMouseCursors.resizeDownRight,
          hitW: cornerHit,
          hitH: cornerHit,
          visualSize: cornerDot,
        ),
      ),
    ];
  }

  void _snapResizedEdges(
    DocumentController ctrl,
    String id,
    Set<ResizeEdge> edges,
  ) {
    if (!ctrl.snapToGrid) return;
    final el = ctrl.activePage.elements.where((e) => e.id == id).firstOrNull;
    if (el == null) return;
    var x1 = el.x;
    var y1 = el.y;
    var x2 = el.x + el.width;
    var y2 = el.y + el.height;
    if (edges.contains(ResizeEdge.left)) x1 = ctrl.snapValue(x1);
    if (edges.contains(ResizeEdge.right)) x2 = ctrl.snapValue(x2);
    if (edges.contains(ResizeEdge.top)) y1 = ctrl.snapValue(y1);
    if (edges.contains(ResizeEdge.bottom)) y2 = ctrl.snapValue(y2);
    final w = math.max(3.0, x2 - x1);
    final h = math.max(3.0, y2 - y1);
    if (el.type == ElementType.table) {
      ctrl.resizeTableTo(el, x: x1, y: y1, width: w, height: h);
    } else {
      ctrl.updateElement(
        el.copyWith(x: x1, y: y1, width: w, height: h),
        recordHistory: false,
      );
    }
  }

  void _applyResize(
    DocElement el,
    DocumentController ctrl,
    Set<ResizeEdge> edges,
    Offset deltaPx,
    double pxPerMm,
  ) {
    final dx = deltaPx.dx / pxPerMm;
    final dy = deltaPx.dy / pxPerMm;
    final page = ctrl.activePage;
    final left = edges.contains(ResizeEdge.left);
    final top = edges.contains(ResizeEdge.top);
    final right = edges.contains(ResizeEdge.right);
    final bottom = edges.contains(ResizeEdge.bottom);
    const minSize = 3.0;

    var x = el.x;
    var y = el.y;
    var w = el.width;
    var h = el.height;

    if (left) {
      final next = (w - dx).clamp(minSize, page.widthMm * 4);
      x = el.x + (w - next);
      w = next;
      if (x < 0) {
        w += x;
        x = 0;
      }
    } else if (right) {
      w = (w + dx).clamp(minSize, page.widthMm * 4);
    }
    if (top) {
      final next = (h - dy).clamp(minSize, page.heightMm * 4);
      y = el.y + (h - next);
      h = next;
      if (y < 0) {
        h += y;
        y = 0;
      }
    } else if (bottom) {
      h = (h + dy).clamp(minSize, page.heightMm * 4);
    }

    if (el.type == ElementType.table) {
      ctrl.resizeTableTo(el, x: x, y: y, width: w, height: h);
      return;
    }
    ctrl.updateElement(
      el.copyWith(x: x, y: y, width: w, height: h),
      recordHistory: false,
    );
  }
}

/// Hit-test proxy that lets taps in the interior of an unselected decorative
/// frame pass straight through to the elements underneath it.
class _BorderOnlyHitBox extends SingleChildRenderObjectWidget {
  final bool borderOnly;
  final double slop;

  const _BorderOnlyHitBox({
    required this.borderOnly,
    required this.slop,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBorderOnlyHitBox(borderOnly: borderOnly, slop: slop);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBorderOnlyHitBox renderObject,
  ) {
    renderObject
      ..borderOnly = borderOnly
      ..slop = slop;
  }
}

class _RenderBorderOnlyHitBox extends RenderProxyBox {
  bool borderOnly;
  double slop;

  _RenderBorderOnlyHitBox({required this.borderOnly, required this.slop});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (borderOnly && size.width > slop * 2 && size.height > slop * 2) {
      final nearHorizontalEdge =
          position.dx <= slop || position.dx >= size.width - slop;
      final nearVerticalEdge =
          position.dy <= slop || position.dy >= size.height - slop;
      if (!nearHorizontalEdge && !nearVerticalEdge) {
        return false;
      }
    }
    return super.hitTest(result, position: position);
  }
}



class _HorizontalRuler extends StatelessWidget {
  final double widthMm;
  final double pxPerMm;

  const _HorizontalRuler({required this.widthMm, required this.pxPerMm});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widthMm * pxPerMm,
      height: 20,
      child: CustomPaint(
        painter: _RulerPainter(
          lengthMm: widthMm,
          pxPerMm: pxPerMm,
          isHorizontal: true,
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _VerticalRuler extends StatelessWidget {
  final double heightMm;
  final double pxPerMm;

  const _VerticalRuler({required this.heightMm, required this.pxPerMm});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: heightMm * pxPerMm,
      child: CustomPaint(
        painter: _RulerPainter(
          lengthMm: heightMm,
          pxPerMm: pxPerMm,
          isHorizontal: false,
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final double lengthMm;
  final double pxPerMm;
  final bool isHorizontal;
  final bool dark;

  const _RulerPainter({
    required this.lengthMm,
    required this.pxPerMm,
    required this.isHorizontal,
    this.dark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = dark;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color =
          isDark ? const Color(0xFF182434) : const Color(0xFFF1F5F9),
    );
    final tickPaint = Paint()
      ..color = isDark ? const Color(0xFF8FA3BD) : const Color(0xFF64748B)
      ..strokeWidth = 0.8;

    for (int mm = 0; mm <= lengthMm; mm += 5) {
      final pos = mm * pxPerMm;
      final isMajor = mm % 20 == 0;
      if (isHorizontal) {
        canvas.drawLine(
          Offset(pos, size.height),
          Offset(pos, size.height - (isMajor ? 10 : 5)),
          tickPaint,
        );
        if (isMajor && mm > 0) {
          final tp = TextPainter(
            text: TextSpan(
              text: '$mm',
              style: TextStyle(
                fontSize: 8,
                color: isDark ? const Color(0xFFB6C6D9) : const Color(0xFF475569),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(pos + 2, 1));
        }
      } else {
        canvas.drawLine(
          Offset(size.width, pos),
          Offset(size.width - (isMajor ? 10 : 5), pos),
          tickPaint,
        );
        if (isMajor && mm > 0) {
          final tp = TextPainter(
            text: TextSpan(
              text: '$mm',
              style: TextStyle(
                fontSize: 7,
                color: isDark ? const Color(0xFFB6C6D9) : const Color(0xFF475569),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(1, pos + 1));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) =>
      oldDelegate.lengthMm != lengthMm ||
      oldDelegate.pxPerMm != pxPerMm ||
      oldDelegate.dark != dark;
}
