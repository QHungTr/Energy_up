import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../models/hawkins.dart';
import '../models/suggestions.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

/// Glass "Map of Consciousness" Test Tube (`Ống nghiệm năng lượng`).
///
/// Displays colored liquid rising to the exact Hawkins level of [animatedScore]
/// (or empty glass when null/0), with pouring-in / draining-out liquid
/// animations and interactive level labels down the left side.
class EnergyFunnel extends StatelessWidget {
  final Strings s;

  /// Current target score (used to highlight the matching level label).
  final int? currentScore;

  /// Today's blended daily energy score.
  final int? avgScore;

  /// Animated liquid level score (`0..1000`). If omitted, falls back to [currentScore].
  final double? animatedScore;

  /// `+1` when pouring water in to raise the level, `-1` when draining water
  /// out to lower the level, `0` when settled.
  final int pourDirection;

  /// Normalized progress `0..1` during an active animation (drives wave & bubbles).
  final double wavePhase;

  /// Controls whether marker lines & chips are revealed (shown after liquid settles).
  final bool showMarkers;

  const EnergyFunnel({
    super.key,
    required this.s,
    this.currentScore,
    this.avgScore,
    this.animatedScore,
    this.pourDirection = 0,
    this.wavePhase = 0,
    this.showMarkers = true,
  });

  bool get _vi => s.lang == Lang.vi;

  List<_Zone> get _zones => [
        _Zone(_vi ? 'Trí tuệ tối cao' : 'Supreme Wisdom', 0.09),
        _Zone(_vi ? 'Thanh khiết' : 'Purity', 0.24),
        _Zone(_vi ? 'Sảng khoái' : 'Bliss', 0.40),
        _Zone(_vi ? 'Tạm ổn' : 'Neutral', 0.61),
        _Zone(_vi ? 'Đau khổ' : 'Suffering', 0.80),
      ];

  @override
  Widget build(BuildContext context) {
    final levels = hawkinsLevels.reversed.toList();
    final effectiveLiquidScore =
        animatedScore ?? (currentScore?.toDouble() ?? 0.0);
    final highlightScore = effectiveLiquidScore > 1
        ? effectiveLiquidScore.round()
        : currentScore;
    final highlightLevel =
        highlightScore == null ? null : getLevelForScore(highlightScore);

    const tubeHeight = 560.0;

    return LayoutBuilder(builder: (context, constraints) {
      final availW = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width - 68;
      final compact = availW < 330;
      final leftColW = compact ? 98.0 : (availW < 380 ? 112.0 : 124.0);
      final rightColW = compact ? 38.0 : 48.0;
      final gap = compact ? 4.0 : 6.0;
      final labelFontSize = compact ? 11.5 : 13.0;
      final zoneFontLarge = compact ? 13.0 : (availW < 380 ? 15.0 : 17.0);
      final zoneFontSmall = compact ? 12.0 : (availW < 380 ? 13.5 : 15.5);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'Omega',
              style: AppText.serif(
                  size: 17,
                  weight: FontWeight.w700,
                  color: const Color(0xFF7A3FA0)),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: tubeHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left: 18 Hawkins level labels aligned with graduation ticks
                SizedBox(
                  width: leftColW,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: levels.map((l) {
                        final on = highlightLevel?.score == l.score;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showSuggestion(context, l),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Flexible(
                                child: Text(
                                  s.levelName(l.name),
                                  textAlign: TextAlign.right,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.sans(
                                    size: labelFontSize,
                                    height: 1.1,
                                    weight:
                                        on ? FontWeight.w800 : FontWeight.w600,
                                    color:
                                        on ? AppColors.text : AppColors.textSoft,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 4.5 : 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: l.auraInner.withOpacity(on ? 0.95 : 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${l.score}',
                                  style: AppText.sans(
                                    size: compact ? 10.5 : 11.5,
                                    weight: FontWeight.w700,
                                    color: on ? Colors.white : l.auraInner,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                SizedBox(width: gap),

                // Center: glass test tube + animated color-matched liquid
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TestTubePainter(
                            liquidScore: effectiveLiquidScore,
                            pourDirection: pourDirection,
                            wavePhase: wavePhase,
                          ),
                        ),
                      ),
                      for (final z in _zones)
                        Align(
                          alignment: Alignment(-0.18, z.frac * 2 - 1),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  z.label,
                                  textAlign: TextAlign.center,
                                  style: AppText.serif(
                                    size: z.frac < 0.5
                                        ? zoneFontLarge
                                        : zoneFontSmall,
                                    weight: FontWeight.w700,
                                  ).copyWith(
                                    foreground: Paint()
                                      ..style = PaintingStyle.stroke
                                      ..strokeWidth = 3.2
                                      ..color = Colors.white.withOpacity(0.88),
                                  ),
                                ),
                                Text(
                                  z.label,
                                  textAlign: TextAlign.center,
                                  style: AppText.serif(
                                    size: z.frac < 0.5
                                        ? zoneFontLarge
                                        : zoneFontSmall,
                                    weight: FontWeight.w700,
                                    color: AppColors.text.withOpacity(0.82),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (showMarkers && avgScore != null)
                        ..._markerWidgets(
                          top: _fracForExactScore(avgScore!.toDouble()) *
                              tubeHeight,
                          color: AppColors.text,
                          label: _vi ? 'TB cả ngày' : 'Day avg',
                          dashed: false,
                          chipAbove: false,
                        ),
                      if (showMarkers && currentScore != null)
                        ..._markerWidgets(
                          top: _fracForExactScore(currentScore!.toDouble()) *
                              tubeHeight,
                          color: AppColors.pink,
                          label: _vi ? 'Hiện tại' : 'Current',
                          dashed: true,
                          chipAbove: true,
                        ),
                    ],
                  ),
                ),
                SizedBox(width: gap),

                // Right: rising / declining indicators
                SizedBox(
                  width: rightColW,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Direction(
                        icon: Icons.arrow_upward_rounded,
                        label: _vi ? 'Rót lên' : 'Fill up',
                        color: AppColors.teal,
                      ),
                      _Direction(
                        icon: Icons.arrow_downward_rounded,
                        label: _vi ? 'Đổ bớt' : 'Drain',
                        color: AppColors.pink,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Alpha',
              style: AppText.serif(
                  size: 17,
                  weight: FontWeight.w700,
                  color: const Color(0xFFC23B2C)),
            ),
          ),
          const SizedBox(height: 12),
          if (showMarkers && (currentScore != null || avgScore != null))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (currentScore != null)
                    _LegendSwatch(
                        dashed: true,
                        color: AppColors.pink,
                        label: _vi ? 'Hiện tại' : 'Current'),
                  if (currentScore != null && avgScore != null)
                    const SizedBox(width: 16),
                  if (avgScore != null)
                    _LegendSwatch(
                        dashed: false,
                        color: AppColors.text,
                        label: _vi ? 'TB cả ngày' : 'Day avg'),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.touch_app_rounded, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _vi
                      ? 'Chạm vào một mức để xem gợi ý'
                      : 'Tap a level for a suggestion',
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                      size: 13, weight: FontWeight.w500, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ],
      );
    });
  }

  void _showSuggestion(BuildContext context, HawkinsLevel l) {
    final isAbove = l.score >= 200;
    final accent = l.auraInner;
    final label = isAbove
        ? (_vi ? 'GỢI Ý DUY TRÌ & PHÁT TRIỂN' : 'TO SUSTAIN & GROW')
        : (_vi ? 'GỢI Ý ĐỂ NÂNG LÊN' : 'TO GENTLY RISE');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF4),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withOpacity(0.18)),
          boxShadow: [
            BoxShadow(
                color: const Color(0xFF7A5A20).withOpacity(0.14),
                blurRadius: 24,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.muted3,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.16),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: accent.withOpacity(0.4), width: 1.4),
                  ),
                  child: Icon(AppIcons.level(l.name), color: accent, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.levelName(l.name),
                          style: AppText.serif(size: 22, color: AppColors.text)),
                      Text(
                        '${l.score} · ${isAbove ? (_vi ? 'Trên ngưỡng 200' : 'Above 200') : (_vi ? 'Dưới ngưỡng 200' : 'Below 200')}',
                        style: AppText.sans(size: 12.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(s.levelDescription(l.name),
                style: AppText.sans(
                    size: 14,
                    color: AppColors.textSoft,
                    height: 1.6,
                    style: FontStyle.italic)),
            const SizedBox(height: 18),
            Row(
              children: [
                Icon(isAbove ? Icons.spa_rounded : Icons.trending_up_rounded,
                    size: 15, color: accent),
                const SizedBox(width: 6),
                Text(label,
                    style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: accent,
                        letterSpacing: 1.2)),
              ],
            ),
            const SizedBox(height: 8),
            Text(suggestionFor(l.name, s.lang),
                style:
                    AppText.sans(size: 15, color: AppColors.text, height: 1.7)),
          ],
        ),
      ),
    );
  }
}

/// Maps an exact floating-point score (0..1000) to vertical fraction inside
/// the test tube (`0.04` = top near Omega, `0.94` = Shame 20 pool, `1.0` = empty).
double _fracForExactScore(double score) {
  if (score <= 0) return 1.0;
  final levels = hawkinsLevels;
  final n = levels.length;
  if (score <= levels.first.score) {
    final t = (score / levels.first.score).clamp(0.0, 1.0);
    return 1.0 - 0.06 * t;
  }
  if (score >= levels.last.score) return 0.04;
  for (var i = 0; i < n - 1; i++) {
    final lo = levels[i];
    final hi = levels[i + 1];
    if (score >= lo.score && score <= hi.score) {
      final t = (score - lo.score) / (hi.score - lo.score);
      final idx = i + t;
      return 0.94 - (idx / (n - 1)) * 0.90;
    }
  }
  return 0.5;
}

Color _liquidColorForScore(double score) {
  if (score <= 0) return AppColors.tealSoft;
  final levels = hawkinsLevels;
  if (score <= levels.first.score) return levels.first.auraInner;
  if (score >= levels.last.score) return levels.last.auraInner;
  for (var i = 0; i < levels.length - 1; i++) {
    final lo = levels[i];
    final hi = levels[i + 1];
    if (score >= lo.score && score <= hi.score) {
      final t = (score - lo.score) / (hi.score - lo.score);
      return Color.lerp(lo.auraInner, hi.auraInner, t) ?? lo.auraInner;
    }
  }
  return AppColors.teal;
}

class _Zone {
  final String label;
  final double frac;
  const _Zone(this.label, this.frac);
}

List<Widget> _markerWidgets({
  required double top,
  required Color color,
  required String label,
  required bool dashed,
  required bool chipAbove,
}) {
  return [
    Positioned(
      top: top - 2,
      left: 0,
      right: 0,
      child: SizedBox(
        height: 4,
        child: CustomPaint(
          size: Size.infinite,
          painter: _MarkerLinePainter(color, dashed: dashed),
        ),
      ),
    ),
    Positioned(
      top: top + (chipAbove ? -24 : 8),
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xE6232323),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color, width: 1.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(label,
                style: AppText.sans(
                    size: 10, weight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      ),
    ),
  ];
}

class _MarkerLinePainter extends CustomPainter {
  final Color color;
  final bool dashed;
  const _MarkerLinePainter(this.color, {required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final halo = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    final core = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), halo);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), core);
      return;
    }
    const dash = 6.0, gap = 4.0;
    for (final paint in [halo, core]) {
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(
            Offset(x, y), Offset((x + dash).clamp(0, size.width), y), paint);
        x += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarkerLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dashed != dashed;
}

class _LegendSwatch extends StatelessWidget {
  final bool dashed;
  final Color color;
  final String label;
  const _LegendSwatch(
      {required this.dashed, required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          Row(
            children: List.generate(
              3,
              (i) => Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Container(width: 4, height: 2, color: color),
              ),
            ),
          )
        else
          Container(width: 18, height: 2, color: color),
        const SizedBox(width: 6),
        Text(label,
            style: AppText.sans(
                size: 11.5, weight: FontWeight.w500, color: AppColors.muted)),
      ],
    );
  }
}

class _Direction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _Direction(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppText.sans(size: 10.5, weight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

/// Paints a laboratory glass test tube with flared rim, etched level ticks,
/// colored liquid filled strictly up to [liquidScore], wave meniscus, and
/// pour-in (`pourDirection > 0`) or drain-out (`pourDirection < 0`) animation.
class _TestTubePainter extends CustomPainter {
  final double liquidScore;
  final int pourDirection;
  final double wavePhase;

  const _TestTubePainter({
    required this.liquidScore,
    required this.pourDirection,
    required this.wavePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final inset = (w * 0.14).clamp(10.0, 26.0);
    final tubeWidth = math.max(36.0, w - inset * 2);
    final tubeLeft = (w - tubeWidth) / 2;
    final tubeRight = tubeLeft + tubeWidth;
    final capRadius = tubeWidth / 2;
    const lipTop = 4.0;
    const lipHeight = 11.0;

    // Main U-bottomed glass tube cylinder path (flat open mouth at lipTop + 6)
    final bodyTop = lipTop + 6;
    final tubeRect = RRect.fromLTRBAndCorners(
      tubeLeft,
      bodyTop,
      tubeRight,
      h,
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
      bottomLeft: Radius.circular(capRadius),
      bottomRight: Radius.circular(capRadius),
    );
    final tubePath = Path()..addRRect(tubeRect);

    // 1. Translucent clear-glass backdrop
    final glassBg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withOpacity(0.68),
          const Color(0xFFF6EFE4).withOpacity(0.45),
          const Color(0xFFE7DDD0).withOpacity(0.55),
        ],
      ).createShader(Rect.fromLTWH(tubeLeft, bodyTop, tubeWidth, h - bodyTop));
    canvas.drawPath(tubePath, glassBg);

    // 2. Clipped interior: liquid level + wave meniscus + bubbles + pour stream
    canvas.save();
    canvas.clipPath(tubePath);

    final surfaceFrac = _fracForExactScore(liquidScore);
    final surfaceY = (surfaceFrac * h).clamp(bodyTop + 6, h);
    final baseColor = _liquidColorForScore(liquidScore);
    final darkerColor = Color.lerp(baseColor, const Color(0xFF2B221D), 0.18) ?? baseColor;
    final brighterColor = Color.lerp(baseColor, Colors.white, 0.25) ?? baseColor;

    // Pouring IN stream from mouth down to current meniscus
    if (pourDirection > 0 && liquidScore > 0) {
      final streamX = tubeLeft + tubeWidth * 0.5;
      final streamW = 4.5 + math.sin(wavePhase * math.pi * 6) * 0.9;
      final streamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            brighterColor.withOpacity(0.85),
            baseColor.withOpacity(0.92),
          ],
        ).createShader(Rect.fromLTWH(streamX - 4, 0, 8, surfaceY));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(streamX - streamW / 2, lipTop, streamW, math.max(0, surfaceY - lipTop + 4)),
          const Radius.circular(4),
        ),
        streamPaint,
      );
    }

    // Draining / Pouring OUT stream below surface when score decreases
    if (pourDirection < 0 && liquidScore >= 0) {
      final drainX = tubeRight - tubeWidth * 0.24;
      final drainTop = math.min(surfaceY + 4, h - 24);
      final dropletY = drainTop + ((wavePhase * 120) % math.max(12, h - drainTop));
      final drainPaint = Paint()
        ..color = brighterColor.withOpacity(0.65)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(drainX, surfaceY),
        Offset(drainX + 4, math.min(h - 4, surfaceY + 34)),
        drainPaint,
      );
      canvas.drawCircle(
        Offset(drainX + 4, math.min(h - 6, dropletY)),
        3.2,
        Paint()..color = brighterColor.withOpacity(0.75),
      );
    }

    // Main colored water body up to sinuous wave surfaceY
    if (liquidScore > 0.5 && surfaceY < h - 1) {
      final activeMotion = pourDirection != 0;
      final waveAmp = activeMotion ? 5.2 : 1.8;
      final freq = activeMotion ? 2.4 : 1.5;

      final liquidPath = Path()..moveTo(tubeLeft - 2, h + 2);
      liquidPath.lineTo(tubeLeft - 2, surfaceY);

      const steps = 28;
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = tubeLeft - 2 + t * (tubeWidth + 4);
        final phase = wavePhase * math.pi * 6 + t * math.pi * freq;
        final dy = math.sin(phase) * waveAmp;
        liquidPath.lineTo(x, (surfaceY + dy).clamp(bodyTop + 2, h - 1));
      }
      liquidPath.lineTo(tubeRight + 2, h + 2);
      liquidPath.close();

      // Vertical gradient matching Hawkins spectrum beneath current score
      final liquidPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            brighterColor.withOpacity(0.92),
            baseColor.withOpacity(0.96),
            darkerColor.withOpacity(0.98),
          ],
          stops: const [0.0, 0.35, 1.0],
        ).createShader(Rect.fromLTWH(tubeLeft, surfaceY, tubeWidth, math.max(10, h - surfaceY)));
      canvas.drawPath(liquidPath, liquidPaint);

      // Meniscus bright highlight line
      final meniscusPath = Path();
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = tubeLeft + t * tubeWidth;
        final phase = wavePhase * math.pi * 6 + t * math.pi * freq;
        final dy = math.sin(phase) * waveAmp;
        final y = (surfaceY + dy).clamp(bodyTop + 2, h - 1);
        if (i == 0) {
          meniscusPath.moveTo(x, y);
        } else {
          meniscusPath.lineTo(x, y);
        }
      }
      canvas.drawPath(
        meniscusPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = Colors.white.withOpacity(0.7),
      );

      // Subtle rising bubbles inside colored liquid while animating
      if (activeMotion) {
        final bubblePaint = Paint()..color = Colors.white.withOpacity(0.42);
        for (var b = 0; b < 6; b++) {
          final bx = tubeLeft + tubeWidth * (0.2 + ((b * 0.17) % 0.65));
          final span = math.max(18.0, h - surfaceY - 12);
          final by = h - 10 - (((wavePhase * 1.4 + b * 0.21) % 1.0) * span);
          if (by > surfaceY + 6) {
            canvas.drawCircle(Offset(bx, by), 2.0 + (b % 3), bubblePaint);
          }
        }
      }
    }

    // 3. Glass volumetric tick marks along left inside wall (18 Hawkins steps)
    final tickPaint = Paint()
      ..color = AppColors.text.withOpacity(0.24)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < hawkinsLevels.length; i++) {
      final y = _fracForExactScore(hawkinsLevels[i].score.toDouble()) * h;
      final isMajor = hawkinsLevels[i].score == 200 ||
          hawkinsLevels[i].score == 500 ||
          hawkinsLevels[i].score == 1000;
      canvas.drawLine(
        Offset(tubeLeft + 2, y),
        Offset(tubeLeft + (isMajor ? 14 : 8), y),
        tickPaint,
      );
    }

    // 4. Glass specular highlight along left side + soft right inner refraction
    final highlightPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withOpacity(0.45),
          Colors.white.withOpacity(0.05),
          Colors.black.withOpacity(0.06),
        ],
        stops: const [0.0, 0.28, 1.0],
      ).createShader(Rect.fromLTWH(tubeLeft, bodyTop, tubeWidth, h - bodyTop));
    canvas.drawRect(
      Rect.fromLTWH(tubeLeft, bodyTop, tubeWidth, h - bodyTop),
      highlightPaint,
    );
    canvas.restore();

    // 5. Outer glass rim & flared test tube mouth lip
    final glassStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const Color(0xFFBBA893).withOpacity(0.75);
    canvas.drawPath(tubePath, glassStroke);

    final lipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(tubeLeft - 6, lipTop, tubeWidth + 12, lipHeight),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      lipRect,
      Paint()..color = Colors.white.withOpacity(0.72),
    );
    canvas.drawRRect(lipRect, glassStroke);
  }

  @override
  bool shouldRepaint(covariant _TestTubePainter oldDelegate) =>
      oldDelegate.liquidScore != liquidScore ||
      oldDelegate.pourDirection != pourDirection ||
      oldDelegate.wavePhase != wavePhase;
}
