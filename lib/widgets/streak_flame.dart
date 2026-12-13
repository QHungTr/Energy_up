import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/hawkins.dart';

/// Vibrant multi-layer flame palette derived from the user's Hawkins score.
class FlamePalette {
  final Color outerDark;
  final Color midBright;
  final Color coreGlow;
  final Color sparkColor;
  final Color auraColor;
  final Color chipBg;
  final Color chipBorder;
  final Color textColor;

  const FlamePalette({
    required this.outerDark,
    required this.midBright,
    required this.coreGlow,
    required this.sparkColor,
    required this.auraColor,
    required this.chipBg,
    required this.chipBorder,
    required this.textColor,
  });
}

/// Maps any Hawkins consciousness score (20..1000) to an expressive Duolingo-like
/// fire palette so the flame visibly reflects the user's emotional/energy state.
FlamePalette flamePaletteForScore(int? score) {
  if (score == null || score <= 0) {
    return const FlamePalette(
      outerDark: Color(0xFFD96B27),
      midBright: Color(0xFFFF9F40),
      coreGlow: Color(0xFFFFF2B2),
      sparkColor: Color(0xFFFFB86B),
      auraColor: Color(0xFFF5A962),
      chipBg: Color(0xFFFFF1E2),
      chipBorder: Color(0xFFE7B98A),
      textColor: Color(0xFF9E4B16),
    );
  }

  final level = getLevelForScore(score);
  switch (level.score) {
    case 20: // Shame
    case 30: // Guilt
    case 50: // Apathy
      return const FlamePalette(
        outerDark: Color(0xFF7543A8),
        midBright: Color(0xFFB37EE8),
        coreGlow: Color(0xFFF5E6FF),
        sparkColor: Color(0xFFD5A8FF),
        auraColor: Color(0xFF9F6AD6),
        chipBg: Color(0xFFF4ECFC),
        chipBorder: Color(0xFFCBB0EA),
        textColor: Color(0xFF5D328A),
      );
    case 75: // Grief
    case 100: // Fear
      return const FlamePalette(
        outerDark: Color(0xFF2E6EC7),
        midBright: Color(0xFF64B5F6),
        coreGlow: Color(0xFFE6F6FF),
        sparkColor: Color(0xFF90D4FF),
        auraColor: Color(0xFF579EE2),
        chipBg: Color(0xFFEBF5FF),
        chipBorder: Color(0xFFA8CFF5),
        textColor: Color(0xFF205298),
      );
    case 125: // Desire
      return const FlamePalette(
        outerDark: Color(0xFFA646BA),
        midBright: Color(0xFFDF7CF0),
        coreGlow: Color(0xFFFFEAFF),
        sparkColor: Color(0xFFF2A6FF),
        auraColor: Color(0xFFC766DA),
        chipBg: Color(0xFFFAECFD),
        chipBorder: Color(0xFFE2AEEB),
        textColor: Color(0xFF7D2E8F),
      );
    case 150: // Anger - intense crimson-orange blaze
      return const FlamePalette(
        outerDark: Color(0xFFD93829),
        midBright: Color(0xFFFF7D3B),
        coreGlow: Color(0xFFFFF2BD),
        sparkColor: Color(0xFFFFA861),
        auraColor: Color(0xFFF05A3E),
        chipBg: Color(0xFFFFECE8),
        chipBorder: Color(0xFFF2ACA2),
        textColor: Color(0xFFA82317),
      );
    case 175: // Pride - amber bronze fire
      return const FlamePalette(
        outerDark: Color(0xFFC97E1D),
        midBright: Color(0xFFF5B74B),
        coreGlow: Color(0xFFFFF7D1),
        sparkColor: Color(0xFFFFD178),
        auraColor: Color(0xFFE59F36),
        chipBg: Color(0xFFFFF4E0),
        chipBorder: Color(0xFFE9C583),
        textColor: Color(0xFF8C550E),
      );
    case 200: // Courage
    case 250: // Neutrality
      return const FlamePalette(
        outerDark: Color(0xFF26935E),
        midBright: Color(0xFF63D996),
        coreGlow: Color(0xFFE8FFF2),
        sparkColor: Color(0xFF92F0BA),
        auraColor: Color(0xFF47BC7F),
        chipBg: Color(0xFFEAF9F0),
        chipBorder: Color(0xFFA2DFBC),
        textColor: Color(0xFF1A6D44),
      );
    case 310: // Willingness
    case 350: // Acceptance
      return const FlamePalette(
        outerDark: Color(0xFF1B8CB5),
        midBright: Color(0xFF56CFE8),
        coreGlow: Color(0xFFE6FCFF),
        sparkColor: Color(0xFF8CE6FA),
        auraColor: Color(0xFF3BB4D6),
        chipBg: Color(0xFFE9F9FD),
        chipBorder: Color(0xFFA0DFEE),
        textColor: Color(0xFF126685),
      );
    case 400: // Reason
      return const FlamePalette(
        outerDark: Color(0xFF544BC2),
        midBright: Color(0xFF8E85F2),
        coreGlow: Color(0xFFEFEEFF),
        sparkColor: Color(0xFFB6B0FF),
        auraColor: Color(0xFF736BDF),
        chipBg: Color(0xFFF0EFFE),
        chipBorder: Color(0xFFBEB9F5),
        textColor: Color(0xFF3E359B),
      );
    case 500: // Love
      return const FlamePalette(
        outerDark: Color(0xFFC23F9D),
        midBright: Color(0xFFF27FD2),
        coreGlow: Color(0xFFFFEBFA),
        sparkColor: Color(0xFFFFADE8),
        auraColor: Color(0xFFE05EB9),
        chipBg: Color(0xFFFEEBF8),
        chipBorder: Color(0xFFEFB1DF),
        textColor: Color(0xFF912774),
      );
    case 540: // Joy - sunlit gold-orange flame
      return const FlamePalette(
        outerDark: Color(0xFFDF7E10),
        midBright: Color(0xFFFFCA3A),
        coreGlow: Color(0xFFFFFCE0),
        sparkColor: Color(0xFFFFE175),
        auraColor: Color(0xFFF5A623),
        chipBg: Color(0xFFFFF6DE),
        chipBorder: Color(0xFFF2CE7A),
        textColor: Color(0xFF995106),
      );
    case 600: // Peace
      return const FlamePalette(
        outerDark: Color(0xFF2FA881),
        midBright: Color(0xFF7EECC4),
        coreGlow: Color(0xFFEDFFF9),
        sparkColor: Color(0xFFA8F7DB),
        auraColor: Color(0xFF56CEAA),
        chipBg: Color(0xFFE9FCF5),
        chipBorder: Color(0xFFA1E6CD),
        textColor: Color(0xFF1C7759),
      );
    case 700: // Enlightenment
    case 1000: // Pure Consciousness
    default:
      return const FlamePalette(
        outerDark: Color(0xFFCE9216),
        midBright: Color(0xFFFFDB58),
        coreGlow: Color(0xFFFFFFFF),
        sparkColor: Color(0xFFFFEA8A),
        auraColor: Color(0xFFEEC140),
        chipBg: Color(0xFFFFF8DF),
        chipBorder: Color(0xFFEAD07A),
        textColor: Color(0xFF8A5D06),
      );
  }
}

/// Animated Duolingo-style blazing streak flame colored by current energy score.
/// Stays unlit/dormant until the user reaches the 3-check-in ignition threshold.
class StreakFlame extends StatefulWidget {
  final int? score;
  final bool isLit;
  final bool animate;
  final Size size;

  const StreakFlame({
    super.key,
    required this.score,
    required this.isLit,
    this.animate = true,
    this.size = const Size(76, 92),
  });

  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
      animationBehavior: AnimationBehavior.preserve,
    );
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant StreakFlame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLit != widget.isLit ||
        oldWidget.animate != widget.animate) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    if (widget.isLit && widget.animate) {
      if (!_ctrl.isAnimating) {
        _ctrl.repeat();
      }
    } else {
      if (_ctrl.isAnimating) {
        _ctrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = flamePaletteForScore(widget.score);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return CustomPaint(
          size: widget.size,
          painter: _DuolingoFlamePainter(
            palette: palette,
            isLit: widget.isLit,
            phase: _ctrl.value,
          ),
        );
      },
    );
  }
}

class _DuolingoFlamePainter extends CustomPainter {
  final FlamePalette palette;
  final bool isLit;
  final double phase;

  const _DuolingoFlamePainter({
    required this.palette,
    required this.isLit,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final baseY = h * 0.89;
    final t = phase * math.pi * 2;

    if (!isLit) {
      _paintDormantFlame(canvas, w, h, cx, baseY);
      return;
    }

    // Gentle sway & scale breathing like Duolingo streak icon
    final mainSway = math.sin(t) * w * 0.055;
    final leftSway = math.sin(t + 1.3) * w * 0.04;
    final rightSway = math.cos(t + 0.7) * w * 0.04;
    final pulse = 1.0 + math.sin(t * 2) * 0.025;

    // Soft glowing floor shadow + halo aura behind the fire
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, baseY + h * 0.03),
        width: w * 0.54 * pulse,
        height: h * 0.09,
      ),
      Paint()
        ..color = palette.outerDark.withOpacity(0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.drawCircle(
      Offset(cx, h * 0.58),
      w * 0.44 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.auraColor.withOpacity(0.42),
            palette.midBright.withOpacity(0.16),
            palette.auraColor.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(
          center: Offset(cx, h * 0.58),
          radius: w * 0.44 * pulse,
        )),
    );

    // Outer blazing Duolingo silhouette (main center peak + dynamic side licks)
    final outerPath = Path()
      ..moveTo(cx, baseY)
      // Left belly sweeping up into left flame tongue
      ..cubicTo(
        cx - w * 0.36,
        baseY - h * 0.02,
        cx - w * 0.38,
        h * 0.52,
        cx - w * 0.25 + leftSway,
        h * 0.34,
      )
      // Dip between left lick and rising central peak
      ..quadraticBezierTo(
        cx - w * 0.19,
        h * 0.43,
        cx - w * 0.14,
        h * 0.36,
      )
      // Main tall tip dancing cleanly
      ..cubicTo(
        cx - w * 0.12,
        h * 0.21,
        cx - w * 0.04 + mainSway,
        h * 0.12,
        cx + mainSway * 1.15,
        h * 0.06,
      )
      // Down right side of central peak to right tongue pocket
      ..cubicTo(
        cx + w * 0.13 + mainSway * 0.5,
        h * 0.17,
        cx + w * 0.16,
        h * 0.29,
        cx + w * 0.18,
        h * 0.39,
      )
      // Right smaller tongue flickering upward
      ..quadraticBezierTo(
        cx + w * 0.24 + rightSway,
        h * 0.28,
        cx + w * 0.29 + rightSway,
        h * 0.33,
      )
      // Sweep around warm rounded right belly back to base
      ..cubicTo(
        cx + w * 0.39,
        h * 0.50,
        cx + w * 0.35,
        baseY - h * 0.02,
        cx,
        baseY,
      )
      ..close();

    final outerRect = Rect.fromLTWH(0, h * 0.05, w, h * 0.86);
    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            palette.outerDark,
            palette.midBright,
            palette.coreGlow,
          ],
          stops: const [0.0, 0.64, 1.0],
        ).createShader(outerRect),
    );

    // Mid-layer inner flame tongue for 3D depth
    final midSway = math.sin(t + 0.9) * w * 0.035;
    final midPath = Path()
      ..moveTo(cx, baseY - h * 0.03)
      ..cubicTo(
        cx - w * 0.23,
        baseY - h * 0.05,
        cx - w * 0.24,
        h * 0.58,
        cx - w * 0.12 + midSway * 0.5,
        h * 0.44,
      )
      ..cubicTo(
        cx - w * 0.04 + midSway,
        h * 0.32,
        cx + midSway,
        h * 0.25,
        cx + midSway * 1.1,
        h * 0.22,
      )
      ..cubicTo(
        cx + w * 0.10 + midSway * 0.6,
        h * 0.31,
        cx + w * 0.24,
        h * 0.54,
        cx + w * 0.22,
        baseY - h * 0.05,
      )
      ..cubicTo(
        cx + w * 0.14,
        baseY - h * 0.03,
        cx + w * 0.06,
        baseY - h * 0.03,
        cx,
        baseY - h * 0.03,
      )
      ..close();

    canvas.drawPath(
      midPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            palette.midBright,
            palette.coreGlow.withOpacity(0.95),
          ],
        ).createShader(Rect.fromLTWH(w * 0.2, h * 0.22, w * 0.6, h * 0.65)),
    );

    // Bright glowing Duolingo-style teardrop heart core
    final coreSway = math.sin(t * 2 + 0.4) * w * 0.018;
    final corePath = Path()
      ..moveTo(cx, baseY - h * 0.06)
      ..cubicTo(
        cx - w * 0.11,
        baseY - h * 0.07,
        cx - w * 0.12,
        h * 0.68,
        cx + coreSway,
        h * 0.49,
      )
      ..cubicTo(
        cx + w * 0.12,
        h * 0.68,
        cx + w * 0.11,
        baseY - h * 0.07,
        cx,
        baseY - h * 0.06,
      )
      ..close();

    canvas.drawPath(
      corePath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.2),
          radius: 0.9,
          colors: [
            Colors.white,
            palette.coreGlow,
          ],
        ).createShader(Rect.fromLTWH(w * 0.3, h * 0.48, w * 0.4, h * 0.38)),
    );

    // Subtle rising sparks above the blazing tongues
    final sparkOffsets = <List<double>>[
      [-0.22, 0.0],
      [0.24, 0.28],
      [-0.08, 0.52],
      [0.14, 0.76],
    ];
    for (final s in sparkOffsets) {
      final p = (phase + s[1]) % 1.0;
      final opacity = math.sin(p * math.pi).clamp(0.0, 1.0) * 0.92;
      final sx = cx +
          w * s[0] +
          math.sin((p + s[1]) * math.pi * 2) * (w * 0.045);
      final sy = h * 0.30 - p * (h * 0.25);
      final radius = (w * 0.032) * (1.0 - p * 0.45);
      canvas.drawCircle(
        Offset(sx, sy),
        radius,
        Paint()..color = palette.sparkColor.withOpacity(opacity),
      );
    }
  }

  void _paintDormantFlame(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double baseY,
  ) {
    final outerPath = Path()
      ..moveTo(cx, baseY)
      ..cubicTo(
        cx - w * 0.33,
        baseY - h * 0.02,
        cx - w * 0.34,
        h * 0.54,
        cx - w * 0.21,
        h * 0.37,
      )
      ..quadraticBezierTo(cx - w * 0.15, h * 0.44, cx - w * 0.11, h * 0.37)
      ..cubicTo(cx - w * 0.08, h * 0.22, cx - w * 0.02, h * 0.13, cx, h * 0.10)
      ..cubicTo(cx + w * 0.09, h * 0.20, cx + w * 0.13, h * 0.32, cx + w * 0.15, h * 0.40)
      ..quadraticBezierTo(cx + w * 0.22, h * 0.33, cx + w * 0.25, h * 0.37)
      ..cubicTo(cx + w * 0.34, h * 0.52, cx + w * 0.32, baseY - h * 0.02, cx, baseY)
      ..close();

    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Color(0xFFB5AA98),
            Color(0xFFD5CCB9),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.1, w, h * 0.8)),
    );

    final innerCore = Path()
      ..moveTo(cx, baseY - h * 0.07)
      ..cubicTo(cx - w * 0.11, baseY - h * 0.08, cx - w * 0.11, h * 0.68, cx, h * 0.50)
      ..cubicTo(cx + w * 0.11, h * 0.68, cx + w * 0.11, baseY - h * 0.08, cx, baseY - h * 0.07)
      ..close();
    canvas.drawPath(
      innerCore,
      Paint()..color = const Color(0xFFEDE6D9),
    );
  }

  @override
  bool shouldRepaint(covariant _DuolingoFlamePainter oldDelegate) =>
      oldDelegate.isLit != isLit ||
      oldDelegate.phase != phase ||
      oldDelegate.palette.outerDark != palette.outerDark ||
      oldDelegate.palette.midBright != palette.midBright;
}
