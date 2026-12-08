import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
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
/// Rendering notes:
/// * the coin has two real 3D faces (like CSS `backface-visibility: hidden`):
///   the moon face is pre-rotated 180° so it is never horizontally mirrored
///   when the coin lands on dark mode;
/// * the crescent moon is cut out with `PathOperation.difference` (matching the
///   original CSS `inset -8px 4px 0 0 #fff; rotate: -20deg`), because Flutter's
///   `BoxShadow` has no `inset` mode — the previous outer white shadow produced
///   two overlapping white blobs instead of a crescent;
/// * the coin is a real accessible button: focusable (Tab), activated by
///   Enter/Space, with a visible focus ring and Arabic semantic label;
/// * reduced-motion users get an instant state swap instead of the toss;
/// * the layout is a `size + 2 * plateInset` logical-pixel plate so it fits any
///   `AppBar`; the default coin diameter is a compact 30px (34px plate) so the
///   switch sits quietly next to the standard 48px icon buttons.
class FlipCoinThemeSwitch extends StatefulWidget {
  final ThemeController controller;
  final double size;
  final bool showLabel;

  const FlipCoinThemeSwitch({
    super.key,
    required this.controller,
    this.size = 30,
    this.showLabel = false,
  });

  /// The [size] value is the coin diameter; the surrounding plate is a little
  /// larger so it reads as a button against the navy app bar.
  static const double plateInset = 2;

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
    // i.e. 1080°–1260° of travel.
    final parity = (_faceFor(goToDark) - from) % 2; // 0 or 1
    final to = from + 6 + parity;

    if (_reduceMotion) {
      await widget.controller
          .setMode(goToDark ? ThemeMode.dark : ThemeMode.light);
      return;
    }

    HapticFeedback.selectionClick();
    _fromHalfTurns = from;
    _toHalfTurns = to;
    setState(() => _busy = true);
    unawaited(
      _applyThemeAt(
        goToDark ? ThemeMode.dark : ThemeMode.light,
        const Duration(milliseconds: 420),
      ),
    );
    try {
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

    return Semantics(
      button: true,
      toggled: widget.controller.isDarkMode,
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
              final shadowScale = lerpDouble(1.0, 0.45, _shadowCurve(t))!;
              final shadowOpacity = lerpDouble(1.0, 0.35, _shadowCurve(t))!;

              final halfTurns = _toss.isAnimating
                  ? lerpDouble(
                      _fromHalfTurns,
                      _toHalfTurns,
                      Curves.easeInOutCubic.transform(t),
                    )!
                  : _faceFor(widget.controller.isDarkMode);
              final rotation = halfTurns * math.pi;

              // True two-sided coin: cos(rotation) >= 0 means the sun (front)
              // faces the viewer; otherwise the moon (back, pre-rotated by π)
              // faces the viewer. The swap happens exactly edge-on, so neither
              // face ever appears mirrored at rest.
              final facingCos = _toss.isAnimating
                  ? math.cos(rotation)
                  : (widget.controller.isDarkMode ? -1.0 : 1.0);
              final showSun = facingCos >= 0;
              final flipAmount = facingCos.abs();

              final isDark = widget.controller.isDarkMode;
              final sunColor = isDark
                  ? const Color(0xFFFFC46B)
                  : const Color(0xFFE09A2B);
              final moonColor = isDark
                  ? const Color(0xFF8F9BE8)
                  : const Color(0xFF6B74C9);

              return SizedBox(
                key: const ValueKey('flip-coin-theme-switch'),
                width: plateSize,
                height: plateSize,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Compact visual plate (roughly half the previous 54px
                    // circle) that still reads as a button against the bar.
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
                    if (_showFocus)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFFFD79A),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(0, -_liftCurve(t) * diameter * 0.55),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0016)
                          ..rotateY(rotation),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..rotateY(showSun ? 0.0 : math.pi),
                          child: Container(
                            key: ValueKey(showSun ? 'coin-sun' : 'coin-moon'),
                            width: diameter,
                            height: diameter,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: showSun
                                    ? [sunColor, _shade(sunColor)]
                                    : [moonColor, _shade(moonColor, 0.28)],
                              ),
                              border: Border.all(
                                color: Colors.black.withValues(alpha: 0.08),
                                width: (diameter * 0.07).clamp(1.0, 3.0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: 0.18 * flipAmount,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: CustomPaint(
                              painter: showSun
                                  ? const _SunFacePainter()
                                  : const _CrescentMoonPainter(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Contact shadow sits on the plate, not on the spinning coin.
                    Positioned(
                      bottom: 0,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: shadowOpacity,
                          child: Transform.scale(
                            scaleX: shadowScale,
                            child: Container(
                              width: diameter * 0.55,
                              height: 2,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(diameter),
                              ),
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

  double _liftCurve(double t) {
    if (t <= 0 || t >= 1) return 0;
    if (t < 0.55) {
      return Curves.easeOutCubic.transform(t / 0.55);
    }
    if (t < 0.9) {
      return 1 - Curves.easeInCubic.transform((t - 0.55) / 0.35);
    }
    final p = (t - 0.9) / 0.1;
    return 0.08 * (1 - (2 * p - 1).abs());
  }

  double _shadowCurve(double t) {
    if (t <= 0) return 0;
    return (_liftCurve(t) * 1.05).clamp(0.0, 1.0);
  }

  Color _shade(Color color, [double amount = 0.18]) =>
      Color.lerp(color, Colors.black, amount) ?? color;
}

/// Crisp vector crescent moon with two small stars on the night coin face.
///
/// Uses a boolean path subtraction (outer disc minus an offset inner disc)
/// rotated by -20°, reproducing the original CSS `inset` crescent exactly.
class _CrescentMoonPainter extends CustomPainter {
  const _CrescentMoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.27;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.96)
      ..isAntiAlias = true;

    // Soft night glow behind the crescent.
    canvas.drawCircle(
      center,
      radius * 1.35,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-20 * math.pi / 180);

    final outer = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius));
    final cutout = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(radius * 0.46, -radius * 0.24),
          radius: radius * 0.86,
        ),
      );
    final crescent = Path.combine(PathOperation.difference, outer, cutout);
    canvas.drawPath(crescent, paint);
    canvas.restore();

    // Two tiny four-point stars in the open sky of the crescent.
    final starPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..isAntiAlias = true;
    _drawStar(
      canvas,
      center + Offset(radius * 0.62, -radius * 0.78),
      radius * 0.22,
      starPaint,
    );
    _drawStar(
      canvas,
      center + Offset(radius * 0.92, -radius * 0.12),
      radius * 0.13,
      starPaint..color = Colors.white.withValues(alpha: 0.75),
    );
  }

  void _drawStar(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CrescentMoonPainter oldDelegate) => false;
}

/// Bright sun disc with a soft halo and eight rounded rays.
class _SunFacePainter extends CustomPainter {
  const _SunFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final core = size.shortestSide * 0.175;

    canvas.drawCircle(
      center,
      core * 1.38,
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );

    final rayPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = size.shortestSide * 0.045
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final inner = Offset(
        center.dx + math.cos(angle) * core * 1.65,
        center.dy + math.sin(angle) * core * 1.65,
      );
      final outer = Offset(
        center.dx + math.cos(angle) * core * 2.05,
        center.dy + math.sin(angle) * core * 2.05,
      );
      canvas.drawLine(inner, outer, rayPaint);
    }

    canvas.drawCircle(
      center,
      core,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _SunFacePainter oldDelegate) => false;
}
