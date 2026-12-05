import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled;
import 'package:flutter/services.dart';
import '../../core/theme_controller.dart';

/// Flip-coin day/night switch.
///
/// Behaviour ported from the "Flip Coin" moment of the UI Moments gallery
/// (https://github.com/guanmo-ai/ui-moments, MIT License, © 2026 guanmo-ai):
/// the coin tosses, rotates on the Y axis and lands on the sun (light theme)
/// or the moon (dark theme). The shadow squashes and fades while the coin is
/// airborne, exactly like the original, and scales with the coin's height.
///
/// Adaptation notes for Flutter/desktop:
/// * the coin is a real button: it is focusable (Tab) and activated by
///   Enter/Space through [ActivateIntent], draws a visible focus ring and
///   exposes an equivalent semantic label plus a toggled state;
/// * touch and mouse both work (single tap, plus drag-up to toss);
/// * reduced-motion users get an instant state swap instead of the toss;
/// * the layout is a 54×54 logical-pixel plate (44 px coin + 5 px inset), so it
///   fits the 56 px `AppBar` toolbar on every phone without vertical overflow.
class FlipCoinThemeSwitch extends StatefulWidget {
  final ThemeController controller;
  final double size;
  final bool showLabel;

  const FlipCoinThemeSwitch({
    super.key,
    required this.controller,
    this.size = 44,
    this.showLabel = false,
  });

  /// The [size] value is the coin diameter; the surrounding plate is a little
  /// larger so it reads as a button against the navy app bar.
  static const double plateInset = 5;

  @override
  State<FlipCoinThemeSwitch> createState() => _FlipCoinThemeSwitchState();
}

class _FlipCoinThemeSwitchState extends State<FlipCoinThemeSwitch>
    with SingleTickerProviderStateMixin {
  static const Duration _tossDuration = Duration(milliseconds: 900);

  late final AnimationController _toss = AnimationController(
    vsync: this,
    duration: _tossDuration,
  );

  /// 180° half-turns travelled by the current toss: the coin rests on the sun
  /// (even) for the light theme and on the moon (odd) for the dark theme.
  double _fromHalfTurns = 0;
  double _toHalfTurns = 0;
  bool _busy = false;
  bool _showFocus = false;

  @override
  void dispose() {
    _toss.dispose();
    super.dispose();
  }

  /// Resting face for [isDark]: odd half-turns show the moon.
  static double _faceFor(bool isDark) => isDark ? 1.0 : 0.0;

  /// Applies [target] after [duration] so the theme changes while the coin is
  /// still airborne. The target is captured up-front: recomputing it from the
  /// controller later would flip the theme twice if the platform changed it
  /// mid-toss.
  Future<void> _applyThemeAt(ThemeMode target, Duration duration) async {
    await Future<void>.delayed(duration);
    if (!mounted) return;
    await widget.controller.setMode(target);
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  Future<void> _flip() async {
    if (_busy) return;
    final isDark = widget.controller.isDarkMode;
    final goToDark = !isDark;
    final from = _faceFor(isDark);
    // Land exactly on the requested face while still spinning 3 extra halves,
    // i.e. 1080°–1260° of travel (the original demo does 4–6 half turns).
    final parity = (_faceFor(goToDark) - from) % 2; // 0 or 1
    final to = from + 6 + parity;

    if (_reduceMotion) {
      await widget.controller.setMode(goToDark ? ThemeMode.dark : ThemeMode.light);
      return;
    }

    HapticFeedback.selectionClick();
    _fromHalfTurns = from;
    _toHalfTurns = to;
    setState(() => _busy = true);
    // Apply the theme halfway through the toss so the interface changes while
    // the coin is still airborne, then finish the animation.
    unawaited(
      _applyThemeAt(
        goToDark ? ThemeMode.dark : ThemeMode.light,
        const Duration(milliseconds: 420),
      ),
    );
    try {
      // `orCancel` turns a disposal mid-toss into a catchable error instead of
      // a future that never completes (which would pin the disposed state).
      await _toss.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Widget removed mid-flight; the theme delay is mounted-guarded.
    }
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.size;
    final plateSize = diameter + FlipCoinThemeSwitch.plateInset * 2;
    // The box is exactly the plate: with the default 44 px coin plus the 5 px
    // inset it is 54 px, i.e. it fits the 56 px `AppBar` toolbar of every
    // phone/desktop build without vertical overflow.
    final wrapHeight = plateSize;

    return Semantics(
      button: true,
      toggled: widget.controller.isDarkMode,
      onTap: _flip,
      label: widget.controller.isDarkMode
          ? 'الوضع الليلي مفعّل، اضغط للتبديل إلى الوضع النهاري'
          : 'الوضع النهاري مفعّل، اضغط للتبديل إلى الوضع الليلي',
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) {
          if (value != _showFocus) setState(() => _showFocus = value);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _flip();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _flip,
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -180) _flip();
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([widget.controller, _toss]),
            builder: (context, _) {
              final t = _toss.isAnimating ? _toss.value : 0.0;
              // Shadow shrinks while the coin is airborne.
              final shadowScale = lerpDouble(1.0, 0.45, _shadowCurve(t))!;
              final shadowOpacity = lerpDouble(1.0, 0.35, _shadowCurve(t))!;

              // Idle: the face always follows the real theme (restored
              // preference or system change), not a stale local counter.
              final halfTurns = _toss.isAnimating
                  ? lerpDouble(
                      _fromHalfTurns,
                      _toHalfTurns,
                      Curves.easeInOutCubic.transform(t),
                    )!
                  : _faceFor(widget.controller.isDarkMode);
              final rotation = halfTurns * 3.141592653589793;
              final showSun = halfTurns.round().isEven;
              final isDark = widget.controller.isDarkMode;
              final sunColor = isDark
                  ? const Color(0xFFFFC46B)
                  : const Color(0xFFE09A2B);
              final moonColor = isDark
                  ? const Color(0xFFBCC4FF)
                  : const Color(0xFF6B74C9);

              return SizedBox(
                width: plateSize,
                height: wrapHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Soft plate behind the coin (keeps contrast on navy bars).
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.07),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                    ),
                    // Visible keyboard-focus ring (WCAG 2.4.7).
                    if (_showFocus)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFFFD79A),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    // Coin: the flip is a perspective rotation in place, so it
                    // never leaves the 54 px box the toolbar allocated.
                    Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0016)
                        ..rotateY(rotation),
                      child: Container(
                        width: diameter,
                        height: diameter,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: showSun
                                ? [sunColor, _shade(sunColor)]
                                : [moonColor, _shade(moonColor)],
                          ),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.08),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: showSun
                              ? Container(
                                  width: diameter * 0.36,
                                  height: diameter * 0.36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.92),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.white.withValues(alpha: 0.35),
                                        spreadRadius: 2,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                )
                              : Transform.rotate(
                                  angle: -0.35,
                                  child: Container(
                                    width: diameter * 0.34,
                                    height: diameter * 0.34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.9),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.white
                                              .withValues(alpha: 0.9),
                                          offset: const Offset(-5, 3),
                                          blurRadius: 0,
                                          spreadRadius: 0,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    // Contact shadow: squashes and fades while the coin is
                    // airborne, mirroring the original 820 ms CSS animation.
                    Positioned(
                      bottom: 0,
                      child: Opacity(
                        opacity: shadowOpacity,
                        child: Transform.scale(
                          scaleX: shadowScale,
                          child: Container(
                            width: diameter * 0.6,
                            height: 3,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(diameter),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 0..1 envelope of the toss at [t]: it drives the shadow squash only, the
  /// coin itself stays inside its plate (no vertical translation).
  double _liftCurve(double t) {
    if (t <= 0 || t >= 1) return 0;
    if (t < 0.55) {
      final p = t / 0.55;
      return Curves.easeOutCubic.transform(p);
    }
    if (t < 0.9) {
      final p = (t - 0.55) / 0.35;
      return 1 - Curves.easeInCubic.transform(p);
    }
    // Tiny landing bounce.
    final p = (t - 0.9) / 0.1;
    return 0.08 * (1 - (2 * p - 1).abs());
  }

  double _shadowCurve(double t) {
    if (t <= 0) return 0;
    return (_liftCurve(t) * 1.05).clamp(0.0, 1.0);
  }

  Color _shade(Color color) =>
      Color.lerp(color, Colors.black, 0.18) ?? color;
}
