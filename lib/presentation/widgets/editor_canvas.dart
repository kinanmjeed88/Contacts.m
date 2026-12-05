import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/rendering/document_renderer.dart';

class EditorCanvas extends StatefulWidget {
  final DocumentController controller;

  const EditorCanvas({super.key, required this.controller});

  @override
  State<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<EditorCanvas> {
  final TextEditingController _inlineTextController = TextEditingController();
  final FocusNode _inlineFocusNode = FocusNode();
  String? _lastEditingId;

  @override
  void dispose() {
    _inlineTextController.dispose();
    _inlineFocusNode.dispose();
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

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final page = ctrl.activePage;
    final pxPerMm = AppConstants.basePxPerMm * ctrl.zoom;
    final pageW = page.widthMm * pxPerMm;
    final pageH = page.heightMm * pxPerMm;

    final editingMatches = ctrl.editingElementId == null
        ? const <DocElement>[]
        : page.elements.where((e) => e.id == ctrl.editingElementId);
    final editingEl = editingMatches.isEmpty ? null : editingMatches.first;
    _syncInlineController(editingEl);

    return Container(
      color: AppTheme.canvasBackdrop,
      child: InteractiveViewer(
        minScale: 0.4,
        maxScale: 3.0,
        boundaryMargin: const EdgeInsets.all(120),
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
                    onTapDown: (_) => ctrl.clearSelection(),
                    child: Container(
                      width: pageW,
                      height: pageH,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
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
                              ),
                            ),
                          ),

                          // Interactive hit targets & selection handles
                          for (final el in page.sortedElements)
                            if (el.visible)
                              _buildElementOverlay(el, pxPerMm, ctrl),

                          // Live In-Place Arabic Text Editor
                          if (editingEl != null)
                            Positioned(
                              left: editingEl.x * pxPerMm,
                              top: editingEl.y * pxPerMm,
                              width: editingEl.width * pxPerMm,
                              height: (editingEl.height * pxPerMm)
                                  .clamp(36.0, pageH),
                              child: Material(
                                color: const Color(0xEEFFFFFF),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: AppTheme.accentGold,
                                      width: 2,
                                    ),
                                  ),
                                  child: TextField(
                                    controller: _inlineTextController,
                                    focusNode: _inlineFocusNode,
                                    maxLines: null,
                                    expands: true,
                                    textDirection: editingEl.textStyle.isRtl
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                    textAlign:
                                        editingEl.textStyle.flutterTextAlign,
                                    style: TextStyle(
                                      fontFamily:
                                          editingEl.textStyle.fontFamily,
                                      fontSize: editingEl.textStyle.fontSizeMm *
                                          pxPerMm,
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
                                    ),
                                    onChanged: (value) {
                                      ctrl.updateElement(
                                        editingEl.copyWith(text: value),
                                        recordHistory: false,
                                      );
                                    },
                                  ),
                                ),
                              ),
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
    );
  }

  Widget _buildElementOverlay(
    DocElement el,
    double pxPerMm,
    DocumentController ctrl,
  ) {
    final isSelected = ctrl.selectedIds.contains(el.id);
    final isEditing = ctrl.editingElementId == el.id;
    if (isEditing) return const SizedBox.shrink();

    final outOfBounds = ctrl.isElementOutOfBounds(el);
    final borderColor = outOfBounds
        ? Colors.red
        : (el.locked ? Colors.orange : const Color(0xFF1976D2));

    return Positioned(
      left: el.x * pxPerMm,
      top: el.y * pxPerMm,
      width: (el.width * pxPerMm).clamp(12.0, 4000.0),
      height: (el.height * pxPerMm).clamp(10.0, 4000.0),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => ctrl.selectElement(el.id),
        onDoubleTap: () {
          if (el.type == ElementType.text && !el.locked) {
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
          final currentMatches =
              ctrl.activePage.elements.where((e) => e.id == el.id);
          final current =
              currentMatches.isEmpty ? null : currentMatches.first;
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
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: borderColor,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            if (isSelected && !el.locked)
              Positioned(
                right: -5,
                bottom: -5,
                child: GestureDetector(
                  onPanStart: (_) => ctrl.recordSnapshotForDragStart(),
                  onPanUpdate: (details) {
                    final nextW = (el.width + details.delta.dx / pxPerMm)
                        .clamp(6.0, 300.0);
                    final nextH = (el.height + details.delta.dy / pxPerMm)
                        .clamp(4.0, 350.0);
                    ctrl.updateElement(
                      el.copyWith(width: nextW, height: nextH),
                      recordHistory: false,
                    );
                  },
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: borderColor, width: 2),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final double lengthMm;
  final double pxPerMm;
  final bool isHorizontal;

  const _RulerPainter({
    required this.lengthMm,
    required this.pxPerMm,
    required this.isHorizontal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF1F5F9),
    );
    final tickPaint = Paint()
      ..color = const Color(0xFF64748B)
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
              style: const TextStyle(fontSize: 8, color: Color(0xFF475569)),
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
              style: const TextStyle(fontSize: 7, color: Color(0xFF475569)),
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
      oldDelegate.lengthMm != lengthMm || oldDelegate.pxPerMm != pxPerMm;
}
