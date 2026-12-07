import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// True whenever the currently focused widget is (or lives inside) an
/// [EditableText] — inline canvas editor, table cell bubble, inspector field,
/// search bar or quick-fill form.
///
/// Custom canvas intents are distinct from Flutter's `UndoTextIntent` /
/// `CopySelectionTextIntent`, so they would otherwise bubble past a focused
/// `TextField` up to the canvas `Actions`. Every canvas shortcut handler must
/// return early when this is true (except explicit screen-level commands such
/// as Save / Search / Focus mode).
bool isTextInputFocused() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = false;
  context.visitAncestorElements((element) {
    if (element.widget is EditableText) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

/// Shift / Ctrl / Cmd — used for additive selection & marquee union.
bool isSelectionModifierPressed() {
  final pressed = HardwareKeyboard.instance.logicalKeysPressed;
  return pressed.contains(LogicalKeyboardKey.shiftLeft) ||
      pressed.contains(LogicalKeyboardKey.shiftRight) ||
      pressed.contains(LogicalKeyboardKey.controlLeft) ||
      pressed.contains(LogicalKeyboardKey.controlRight) ||
      pressed.contains(LogicalKeyboardKey.metaLeft) ||
      pressed.contains(LogicalKeyboardKey.metaRight);
}

class CanvasUndoIntent extends Intent {
  const CanvasUndoIntent();
}

class CanvasRedoIntent extends Intent {
  const CanvasRedoIntent();
}

class CanvasCopyIntent extends Intent {
  const CanvasCopyIntent();
}

class CanvasCutIntent extends Intent {
  const CanvasCutIntent();
}

class CanvasPasteIntent extends Intent {
  const CanvasPasteIntent();
}

class CanvasDuplicateIntent extends Intent {
  const CanvasDuplicateIntent();
}

class CanvasSelectAllIntent extends Intent {
  const CanvasSelectAllIntent();
}

class CanvasGroupIntent extends Intent {
  const CanvasGroupIntent();
}

class CanvasUngroupIntent extends Intent {
  const CanvasUngroupIntent();
}

class CanvasDeleteIntent extends Intent {
  const CanvasDeleteIntent();
}

class CanvasEscapeIntent extends Intent {
  const CanvasEscapeIntent();
}

class CanvasSelectToolIntent extends Intent {
  const CanvasSelectToolIntent();
}

class CanvasPanToolIntent extends Intent {
  const CanvasPanToolIntent();
}

class CanvasNudgeIntent extends Intent {
  final double dxMm;
  final double dyMm;

  const CanvasNudgeIntent(this.dxMm, this.dyMm);
}

class EditorSaveIntent extends Intent {
  const EditorSaveIntent();
}

class EditorExportIntent extends Intent {
  const EditorExportIntent();
}

class EditorGlobalSearchIntent extends Intent {
  const EditorGlobalSearchIntent();
}

class EditorDocumentSearchIntent extends Intent {
  const EditorDocumentSearchIntent();
}

class EditorToggleFocusIntent extends Intent {
  const EditorToggleFocusIntent();
}

class EditorQuickFillIntent extends Intent {
  const EditorQuickFillIntent();
}

class EditorPhraseBankIntent extends Intent {
  const EditorPhraseBankIntent();
}

/// Cross-platform modifier bindings (Ctrl on Windows/Linux/Android, Cmd on
/// macOS) generated once so no shortcut ever drifts between platforms.
Map<ShortcutActivator, Intent> buildPrimaryModifierShortcuts(
  Intent Function(LogicalKeyboardKey key, {bool shift}) builder,
  List<LogicalKeyboardKey> keys, {
  bool includeShiftVariant = false,
}) {
  final map = <ShortcutActivator, Intent>{};
  for (final key in keys) {
    for (final useMeta in [false, true]) {
      map[SingleActivator(key, control: !useMeta, meta: useMeta)] =
          builder(key);
      if (includeShiftVariant) {
        map[SingleActivator(
          key,
          control: !useMeta,
          meta: useMeta,
          shift: true,
        )] = builder(key, shift: true);
      }
    }
  }
  return map;
}

Map<ShortcutActivator, Intent> canvasSelectionShortcuts() {
  return <ShortcutActivator, Intent>{
    const SingleActivator(LogicalKeyboardKey.delete): const CanvasDeleteIntent(),
    const SingleActivator(LogicalKeyboardKey.backspace):
        const CanvasDeleteIntent(),
    const SingleActivator(LogicalKeyboardKey.escape): const CanvasEscapeIntent(),
    const SingleActivator(LogicalKeyboardKey.keyV): const CanvasSelectToolIntent(),
    const SingleActivator(LogicalKeyboardKey.keyH): const CanvasPanToolIntent(),
    ...buildPrimaryModifierShortcuts(
      (key, {shift = false}) {
        if (key == LogicalKeyboardKey.keyZ) {
          return shift ? const CanvasRedoIntent() : const CanvasUndoIntent();
        }
        if (key == LogicalKeyboardKey.keyY) return const CanvasRedoIntent();
        if (key == LogicalKeyboardKey.keyC) return const CanvasCopyIntent();
        if (key == LogicalKeyboardKey.keyX) return const CanvasCutIntent();
        if (key == LogicalKeyboardKey.keyV) return const CanvasPasteIntent();
        if (key == LogicalKeyboardKey.keyD) return const CanvasDuplicateIntent();
        if (key == LogicalKeyboardKey.keyA) return const CanvasSelectAllIntent();
        if (key == LogicalKeyboardKey.keyG) {
          return shift ? const CanvasUngroupIntent() : const CanvasGroupIntent();
        }
        return const CanvasUndoIntent();
      },
      const [
        LogicalKeyboardKey.keyZ,
        LogicalKeyboardKey.keyY,
        LogicalKeyboardKey.keyC,
        LogicalKeyboardKey.keyX,
        LogicalKeyboardKey.keyV,
        LogicalKeyboardKey.keyD,
        LogicalKeyboardKey.keyA,
        LogicalKeyboardKey.keyG,
      ],
      includeShiftVariant: true,
    ),
    // Arrow-key nudging: 1 mm, Shift = 5 mm, Alt = 0.2 mm fine adjust.
    for (final (key, dx, dy) in const [
      (LogicalKeyboardKey.arrowLeft, -1.0, 0.0),
      (LogicalKeyboardKey.arrowRight, 1.0, 0.0),
      (LogicalKeyboardKey.arrowUp, 0.0, -1.0),
      (LogicalKeyboardKey.arrowDown, 0.0, 1.0),
    ]) ...{
      SingleActivator(key): CanvasNudgeIntent(dx, dy),
      SingleActivator(key, shift: true): CanvasNudgeIntent(dx * 5, dy * 5),
      SingleActivator(key, alt: true): CanvasNudgeIntent(dx * 0.2, dy * 0.2),
    },
  };
}
