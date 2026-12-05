import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/rendering/document_renderer.dart';

/// Which sides of the selection are being dragged.
enum ResizeEdge { left, top, right, bottom }

class EditorCanvas extends StatefulWidget {
  final DocumentController controller;

  const EditorCanvas({super.key, required this.controller});

  @override
  State<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<EditorCanvas> {
  final TextEditingController _inlineTextController = TextEditingController();
  final FocusNode _inlineFocusNode = FocusNode();
  final TextEditingController _cellTextController = TextEditingController();
  final FocusNode _cellFocusNode = FocusNode();

  String? _lastEditingId;
  String? _lastCellKey;

  @override
  void dispose() {
    _inlineTextController.dispose();
    _inlineFocusNode.dispose();
    _cellTextController.dispose();
    _cellFocusNode.dispose();
    super.dispose();
  }

  void _syncInlineController(DocElement? editingEl) {
    if (editingEl != null && _lastEditingId != editingEl.id) {
      _lastEditingId = editingEl.id;
      _inlineTextController.text = editingEl.text;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _inlineFocusNode.requestFocus();
      });
    } else if (editingEl == null) {
      _lastEditingId = null;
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
      _lastCellKey = null;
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

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final page = ctrl.activePage;
    final pxPerMm = AppConstants.basePxPerMm * ctrl.zoom;
    final pageW = page.widthMm * pxPerMm;
    final pageH = page.heightMm * pxPerMm;
    final colors = context.appColors;

    final editingMatches = ctrl.editingElementId == null
        ? const <DocElement>[]
        : page.elements.where((e) => e.id == ctrl.editingElementId);
    final editingEl = editingMatches.isEmpty ? null : editingMatches.first;
    _syncInlineController(editingEl);

    final editingTable = _tableBeingEdited(ctrl, page);
    _syncCellController(editingTable, ctrl);

    return Container(
      key: const ValueKey('editor-canvas'),
      color: colors.canvasBackdrop,
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.delete): _DeleteSelectionIntent(),
          SingleActivator(LogicalKeyboardKey.backspace):
              _DeleteSelectionIntent(),
          SingleActivator(LogicalKeyboardKey.escape): _StopEditingIntent(),
        },
        child: Actions(
          actions: {
            _DeleteSelectionIntent: CallbackAction<_DeleteSelectionIntent>(
              onInvoke: (_) {
                if (ctrl.editingElementId != null ||
                    ctrl.isEditingTableCell) {
                  return null;
                }
                ctrl.deleteSelected();
                return null;
              },
            ),
            _StopEditingIntent: CallbackAction<_StopEditingIntent>(
              onInvoke: (_) {
                ctrl.stopEditingText();
                return null;
              },
            ),
          },
          child: InteractiveViewer(
            minScale: 0.4,
            maxScale: 3.0,
            boundaryMargin: const EdgeInsets.all(160),
            constrained: false,
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ctrl.showRulers)
                    Padding(
                      padding: const EdgeInsets.only(right: 22),
                      child: _HorizontalRuler(
                        widthMm: page.widthMm,
                        pxPerMm: pxPerMm,
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ctrl.showRulers)
                        _VerticalRuler(
                          heightMm: page.heightMm,
                          pxPerMm: pxPerMm,
                        ),
                      GestureDetector(
                        onTapDown: (_) => ctrl.stopEditingText(),
                        child: Container(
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
                              // Unified Rendering Engine output
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: DocumentPagePainter(
                                    page: page,
                                    pxPerMm: pxPerMm,
                                    includeEditorGuides: true,
                                    showGrid: ctrl.showGrid,
                                    gridSizeMm: ctrl.gridSizeMm,
                                    showMargins: ctrl.showMargins,
                                    editingElementId: ctrl.editingElementId,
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

                              // Interactive hit targets & selection handles
                              // Hidden elements are skipped, but the table
                              // that owns the open cell editor is always kept
                              // so the floating editor cannot be orphaned.
                              for (final el in page.sortedElements)
                                if (el.visible || editingTable?.id == el.id)
                                  ..._buildElementOverlay(
                                    el,
                                    pxPerMm,
                                    ctrl,
                                  ),

                              // Live In-Place Arabic Text Editor
                              if (editingEl != null)
                                _buildInlineTextEditor(
                                  editingEl,
                                  pxPerMm,
                                  ctrl,
                                  pageH,
                                ),

                              // Floating table cell editor + typing bubble
                              if (editingTable != null)
                                _buildCellEditorBubble(
                                  editingTable,
                                  pxPerMm,
                                  ctrl,
                                  pageH,
                                  pageW,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
        color: Colors.white.withValues(alpha: 0.93),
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
              ctrl.updateElement(
                editingEl.copyWith(text: value),
                recordHistory: false,
              );
            },
            onTapOutside: (_) {},
          ),
        ),
      ),
    );
  }

  /// Floating editor for the active table cell.
  ///
  /// The editor is wider than the cell itself (min 260 px on screen) and grows
  /// with the typed text, so long values never disappear behind the neighbouring
  /// grid lines while typing — requirement 8.3.
  Widget _buildCellEditorBubble(
    DocElement table,
    double pxPerMm,
    DocumentController ctrl,
    double pageH,
    double pageW,
  ) {
    final row = ctrl.tableEditingRow ?? 0;
    final col = ctrl.tableEditingCol ?? 0;
    final cell = table.tableCellRectMm(row, col);
    final baseFont = (table.tableFontSizeMm * pxPerMm).clamp(11.0, 42.0);
    // Keep the bubble inside the viewport, not merely inside the page: zooming
    // in shrinks the page the user perceives, so a 300px bubble would overflow.
    final viewport = MediaQuery.maybeSizeOf(context) ?? Size(pageW, pageH);
    const bubbleWidth = 300.0;
    const bubbleMaxHeight = 190.0;
    final maxLeft =
        math.max(0.0, viewport.width - bubbleWidth - 16).clamp(0.0, pageW).toDouble();
    // The bubble is clipped by the page Stack, so its top must leave room for
    // its own height. Clamping to `pageH` alone overflowed the canvas whenever
    // the edited cell sat low on the sheet.
    final maxTop =
        math.max(0.0, pageH - bubbleMaxHeight - 6).toDouble();
    final bubbleLeft = (cell.left * pxPerMm).clamp(0.0, maxLeft).toDouble();
    // Prefer below the cell; flip above it when there is no room.
    final below = cell.bottom * pxPerMm + 6;
    final above = cell.top * pxPerMm - bubbleMaxHeight - 6;
    final bubbleTop = (below <= maxTop || above < 0 ? below : above)
        .clamp(0.0, maxTop)
        .toDouble();

    final colors = Theme.of(context).colorScheme;

    return Positioned(
      key: ValueKey('cell-editor-${table.id}-$row-$col'),
      left: bubbleLeft,
      top: bubbleTop,
      width: bubbleWidth,
      child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(10),
          color: colors.surface,
          shadowColor: Colors.black45,
          child: Container(
            padding: const EdgeInsets.all(8),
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
                // The live cell face: perfectly matches the grid cell style.
                Container(
                  constraints: const BoxConstraints(
                    minHeight: 30,
                    maxHeight: bubbleMaxHeight - 70,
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
                const SizedBox(height: 6),
                Text(
                  'يزداد حجم الجدول تلقائياً بحسب النص — التعديل يعود للمحرر بعد إنهاء التحرير.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ),
    );
  }

  List<Widget> _buildElementOverlay(
    DocElement el,
    double pxPerMm,
    DocumentController ctrl,
  ) {
    final isSelected = ctrl.selectedIds.contains(el.id);
    final isEditing = ctrl.editingElementId == el.id;
    final overlay = <Widget>[];
    if (isEditing) return overlay;

    // While a cell of this table is being edited, keep the hit target alive
    // (so neighbouring cells stay clickable) but do not steal focus.
    final outOfBounds = ctrl.isElementOutOfBounds(el);
    final borderColor = outOfBounds
        ? Colors.red
        : (el.locked ? Colors.orange : const Color(0xFF1976D2));

    overlay.add(
      Positioned(
        left: el.x * pxPerMm,
        top: el.y * pxPerMm,
        width: (el.width * pxPerMm).clamp(12.0, 6000.0),
        height: (el.height * pxPerMm).clamp(10.0, 6000.0),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapDown: (_) {
            if (!isSelected) ctrl.selectElement(el.id);
          },
          onTapUp: (details) {
            // Tables: a tap directly opens the floating cell editor on the
            // cell under the finger — no hidden dialog needed. Using `onTapUp`
            // (not `onTapDown`) keeps drags for moving the table instead.
            if (el.type == ElementType.table && !el.locked) {
              final local = details.localPosition / pxPerMm;
              final cell = _cellAt(el, local.dx, local.dy);
              ctrl.selectElement(el.id);
              ctrl.startEditingTableCell(el.id, cell.$1, cell.$2);
            } else {
              ctrl.selectElement(el.id);
            }
          },
          onDoubleTap: () {
            if (el.locked) return;
            if (el.type == ElementType.text) {
              ctrl.startEditingText(el.id);
            }
          },
          onPanStart: (_) {
            if (!isSelected) ctrl.selectElement(el.id);
            if (!el.locked) ctrl.recordSnapshotForDragStart();
          },
          onPanUpdate: (details) {
            if (el.locked) return;
            ctrl.moveSelectedBy(
              details.delta.dx / pxPerMm,
              details.delta.dy / pxPerMm,
              recordHistory: false,
            );
          },
          onPanEnd: (_) {
            if (el.locked || !ctrl.snapToGrid) return;
            final current = ctrl.activePage.elements
                .where((e) => e.id == el.id)
                .firstOrNull;
            if (current != null) {
              ctrl.updateElement(
                current.copyWith(
                  x: ctrl.snapValue(current.x),
                  y: ctrl.snapValue(current.y),
                ),
                recordHistory: false,
              );
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (isSelected)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: borderColor, width: 1.5),
                      ),
                    ),
                  ),
                ),
              if (isSelected && !el.locked) ..._resizeHandles(el, ctrl, borderColor),
            ],
          ),
        ),
      ),
    );
    return overlay;
  }

  (int, int) _cellAt(DocElement table, double dx, double dy) {
    final widths = table.effectiveTableColWidthsMm();
    final heights = table.effectiveTableRowHeightsMm();
    var acc = 0.0;
    var col = 0;
    for (var i = 0; i < widths.length; i++) {
      acc += widths[i];
      if (dx <= acc) {
        col = i;
        break;
      }
      col = i;
    }
    acc = 0.0;
    var row = 0;
    for (var i = 0; i < heights.length; i++) {
      acc += heights[i];
      if (dy <= acc) {
        row = i;
        break;
      }
      row = i;
    }
    return (row, col);
  }

  /// Eight free-form resize handles (four corners + four edges).
  List<Widget> _resizeHandles(
    DocElement el,
    DocumentController ctrl,
    Color borderColor,
  ) {
    const double handle = 13.0;
    const double b = handle / 2;

    Widget dot(Set<ResizeEdge> edges, {MouseCursor? cursor, double size = handle}) {
      return MouseRegion(
        cursor: cursor ?? SystemMouseCursors.resizeUpLeftDownRight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => ctrl.recordSnapshotForDragStart(),
          onPanUpdate: (d) => _applyResize(el, ctrl, edges, d.delta),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: borderColor, width: 2),
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }

    return [
      Positioned(left: -b, top: -b, child: dot({ResizeEdge.left, ResizeEdge.top},
          cursor: SystemMouseCursors.resizeUpLeft)),
      Positioned(
        right: -b,
        top: -b,
        child: dot({ResizeEdge.right, ResizeEdge.top},
            cursor: SystemMouseCursors.resizeUpRight),
      ),
      Positioned(
        left: -b,
        bottom: -b,
        child: dot({ResizeEdge.left, ResizeEdge.bottom},
            cursor: SystemMouseCursors.resizeDownLeft),
      ),
      Positioned(
        right: -b,
        bottom: -b,
        child: dot({ResizeEdge.right, ResizeEdge.bottom},
            cursor: SystemMouseCursors.resizeDownRight),
      ),
      Positioned(
        left: -b,
        top: 0,
        bottom: 0,
        child: Center(
          child: dot({ResizeEdge.left},
              cursor: SystemMouseCursors.resizeLeftRight,
              size: 10),
        ),
      ),
      Positioned(
        right: -b,
        top: 0,
        bottom: 0,
        child: Center(
          child: dot({ResizeEdge.right},
              cursor: SystemMouseCursors.resizeLeftRight,
              size: 10),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: -b,
        child: Center(
          child: dot({ResizeEdge.top},
              cursor: SystemMouseCursors.resizeUpDown, size: 10),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: -b,
        child: Center(
          child: dot({ResizeEdge.bottom},
              cursor: SystemMouseCursors.resizeUpDown, size: 10),
        ),
      ),
    ];
  }

  void _applyResize(
    DocElement el,
    DocumentController ctrl,
    Set<ResizeEdge> edges,
    Offset deltaPx,
  ) {
    final pxPerMm = AppConstants.basePxPerMm * ctrl.zoom;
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
    } else if (right) {
      w = (w + dx).clamp(minSize, page.widthMm * 4);
    }
    if (top) {
      final next = (h - dy).clamp(minSize, page.heightMm * 4);
      y = el.y + (h - next);
      h = next;
    } else if (bottom) {
      h = (h + dy).clamp(minSize, page.heightMm * 4);
    }
    if (x < 0) {
      w += x;
      x = 0;
    }
    if (y < 0) {
      h += y;
      y = 0;
    }

    if (el.type == ElementType.table) {
      // Tables keep proportional rows/columns while free-resized.
      ctrl.resizeTableTo(el, x: x, y: y, width: w, height: h);
      return;
    }
    ctrl.updateElement(
      el.copyWith(x: x, y: y, width: w, height: h),
      recordHistory: false,
    );
  }
}

class _DeleteSelectionIntent extends Intent {
  const _DeleteSelectionIntent();
}

class _StopEditingIntent extends Intent {
  const _StopEditingIntent();
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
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
