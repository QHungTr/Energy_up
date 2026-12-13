import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../models/hawkins.dart';
import '../models/suggestions.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

/// Realistic crystal-clear 3D Glass Test Tube (`Ống nghiệm năng lượng`).
///
/// Features an elliptical rolled glass rim, transparent refractive glass walls,
/// floor contact shadow, 3D curved liquid body with animated living water
/// ripples, slow pour-in / drain-out streams, and black-outlined level pills.
class EnergyFunnel extends StatelessWidget {
  final Strings s;

  /// Current target score (highlights the matching level pill on the left).
  final int? currentScore;

  /// Today's blended daily energy score.
  final int? avgScore;

  /// Animated liquid level score (`0..1000`). If omitted, falls back to [currentScore].
  final double? animatedScore;

  /// `+1` when pouring water in to raise the level, `-1` when draining water
  /// out to lower the level, `0` when settled.
  final int pourDirection;

  /// Continuous normalized phase (`0..1`) driving realistic water surface ripples & bubbles.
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
      final leftColW = compact ? 104.0 : (availW < 380 ? 120.0 : 134.0);
      final rightColW = compact ? 38.0 : 48.0;
      final gap = compact ? 4.0 : 6.0;
      final labelFontSize = compact ? 11.2 : 12.8;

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
                // Left: 18 Hawkins levels with sharp black-outlined score badges
                SizedBox(
                  width: leftColW,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: levels.map((l) {
                        final on = highlightLevel?.score == l.score;
                        final badgeFill = _badgeColorForLevel(l, on: on);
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
                                    height: 1.08,
                                    weight:
                                        on ? FontWeight.w800 : FontWeight.w600,
                                    color:
                                        on ? AppColors.text : AppColors.textSoft,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Container(
                                constraints:
                                    BoxConstraints(minWidth: compact ? 34 : 40),
                                padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 5 : 6.5,
                                    vertical: 2),
                                decoration: BoxDecoration(
                                  color: badgeFill,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFF1A1715),
                                    width: on ? 1.6 : 1.15,
                                  ),
                                  boxShadow: on
                                      ? [
                                          BoxShadow(
                                            color: l.auraInner.withOpacity(0.45),
                                            blurRadius: 6,
                                          )
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: _OutlinedScoreText(
                                    text: '${l.score}',
                                    fontSize: compact ? 10.5 : 11.5,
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

                // Center: crystal-clear 3D laboratory glass test tube
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, tubeConstraints) {
                      final tubeW = tubeConstraints.maxWidth;
                      final bodyMetrics = _computeTubeMetrics(tubeW, tubeHeight);
                      return Stack(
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
                          if (showMarkers && avgScore != null)
                            ..._markerWidgets(
                              top: _fracForExactScore(avgScore!.toDouble()) *
                                  tubeHeight,
                              tubeLeft: bodyMetrics.left,
                              tubeRight: bodyMetrics.right,
                              color: const Color(0xFF1E1B18),
                              label: _vi ? 'TB cả ngày' : 'Day avg',
                              dashed: false,
                              chipAbove: false,
                            ),
                          if (showMarkers && currentScore != null)
                            ..._markerWidgets(
                              top: _fracForExactScore(
                                      currentScore!.toDouble()) *
                                  tubeHeight,
                              tubeLeft: bodyMetrics.left,
                              tubeRight: bodyMetrics.right,
                              color: AppColors.pink,
                              label: _vi ? 'Hiện tại' : 'Current',
                              dashed: true,
                              chipAbove: true,
                            ),
                        ],
                      );
                    },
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
                        color: const Color(0xFF1E1B18),
                        label: _vi ? 'TB cả ngày' : 'Day avg'),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.touch_app_rounded,
                  size: 16, color: AppColors.muted),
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

  static Color _badgeColorForLevel(HawkinsLevel l, {required bool on}) {
    // 1000 ("Pure Consciousness") uses warm radiant cream in hawkins.dart — deepen it slightly so 1000 stands out crisply.
    final base = l.score >= 1000
        ? const Color(0xFFD6B25E)
        : l.score >= 700
            ? const Color(0xFFC9A23F)
            : l.auraInner;
    return base.withOpacity(on ? 0.96 : 0.72);
  }

  void _showSuggestion(BuildContext context, HawkinsLevel l) {
    final isAbove = l.score >= 200;
    final accent = l.score >= 700 ? const Color(0xFFB0842A) : l.auraInner;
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

class _OutlinedScoreText extends StatelessWidget {
  final String text;
  final double fontSize;
  const _OutlinedScoreText({required this.text, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    final baseStyle = AppText.sans(
      size: fontSize,
      weight: FontWeight.w800,
      height: 1.1,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          maxLines: 1,
          style: baseStyle.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..color = const Color(0xFF14110F),
          ),
        ),
        Text(
          text,
          maxLines: 1,
          style: baseStyle.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}

({double left, double right, double width}) _computeTubeMetrics(
    double w, double h) {
  final tubeWidth = (w * 0.56).clamp(52.0, 96.0);
  final left = (w - tubeWidth) / 2;
  return (left: left, right: left + tubeWidth, width: tubeWidth);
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
  if (score >= levels.last.score) return 0.045;
  for (var i = 0; i < n - 1; i++) {
    final lo = levels[i];
    final hi = levels[i + 1];
    if (score >= lo.score && score <= hi.score) {
      final t = (score - lo.score) / (hi.score - lo.score);
      final idx = i + t;
      return 0.94 - (idx / (n - 1)) * 0.895;
    }
  }
  return 0.5;
}

Color _liquidColorForScore(double score) {
  if (score <= 0) return const Color(0xFF28B5DC);
  final levels = hawkinsLevels;
  if (score <= levels.first.score) return levels.first.auraInner;
  if (score >= levels.last.score) return const Color(0xFF7A3FA0);
  for (var i = 0; i < levels.length - 1; i++) {
    final lo = levels[i];
    final hi = levels[i + 1];
    if (score >= lo.score && score <= hi.score) {
      final t = (score - lo.score) / (hi.score - lo.score);
      final cLo = lo.score >= 700 ? const Color(0xFF8C52B8) : lo.auraInner;
      final cHi = hi.score >= 700 ? const Color(0xFF7A3FA0) : hi.auraInner;
      return Color.lerp(cLo, cHi, t) ?? cLo;
    }
  }
  return const Color(0xFF28B5DC);
}

List<Widget> _markerWidgets({
  required double top,
  required double tubeLeft,
  required double tubeRight,
  required Color color,
  required String label,
  required bool dashed,
  required bool chipAbove,
}) {
  return [
    Positioned(
      top: top - 2,
      left: math.max(0, tubeLeft - 6),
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
          color: const Color(0xEC211E1B),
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
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round;
    final core = Paint()
      ..color = color
      ..strokeWidth = 1.7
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

/// Paints a crystal-clear 3D laboratory glass test tube matching a slim
/// cylindrical borosilicate tube: flared elliptical lip, transparent refractive
/// walls, cylindrical specular glass reflection, floor contact shadow, and
/// living animated undulating water with 3D elliptical meniscus.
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
    final metrics = _computeTubeMetrics(w, h);
    final tubeLeft = metrics.left;
    final tubeRight = metrics.right;
    final tubeWidth = metrics.width;
    final capRadius = tubeWidth / 2;

    const mouthCenterY = 12.0;
    const lipRxExtra = 7.0;
    const lipRy = 6.5;
    final bottomShadowY = h - 4.0;
    final tubeBottom = h - 7.0;

    // 0. Subtle ground contact shadow beneath rounded bottom tip
    final shadowRect = Rect.fromCenter(
      center: Offset(w / 2, bottomShadowY),
      width: tubeWidth * 0.84,
      height: 11.0,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withOpacity(0.24),
            Colors.black.withOpacity(0.0),
          ],
        ).createShader(shadowRect),
    );

    // Main U-bottomed glass cylinder path
    final tubeRect = RRect.fromLTRBAndCorners(
      tubeLeft,
      mouthCenterY,
      tubeRight,
      tubeBottom,
      topLeft: const Radius.circular(3),
      topRight: const Radius.circular(3),
      bottomLeft: Radius.circular(capRadius),
      bottomRight: Radius.circular(capRadius),
    );
    final tubePath = Path()..addRRect(tubeRect);

    // 1. Crystal-clear glass cylinder base (nearly transparent center, crisp glass walls)
    final clearGlassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          const Color(0xFF9C9892).withOpacity(0.24),
          Colors.white.withOpacity(0.26),
          Colors.white.withOpacity(0.06),
          const Color(0xFFDCD6CE).withOpacity(0.10),
          const Color(0xFF7D7871).withOpacity(0.26),
        ],
        stops: const [0.0, 0.14, 0.45, 0.82, 1.0],
      ).createShader(
          Rect.fromLTWH(tubeLeft, mouthCenterY, tubeWidth, tubeBottom - mouthCenterY));
    canvas.drawPath(tubePath, clearGlassPaint);

    // 2. Clipped interior: liquid + 3D meniscus + continuous ripples + pour/drain streams
    canvas.save();
    canvas.clipPath(tubePath);

    final surfaceFrac = _fracForExactScore(liquidScore);
    final surfaceY = (surfaceFrac * tubeBottom).clamp(mouthCenterY + 18, tubeBottom);
    final baseColor = _liquidColorForScore(liquidScore);
    final highlightColor = Color.lerp(baseColor, Colors.white, 0.38) ?? baseColor;
    final deepColor = Color.lerp(baseColor, const Color(0xFF14181F), 0.24) ?? baseColor;
    final meniscusSurfaceColor = Color.lerp(baseColor, Colors.white, 0.18) ?? baseColor;

    // Pour-IN stream falling slowly from open rim into surface
    if (pourDirection > 0 && liquidScore > 0) {
      final streamX = tubeLeft + tubeWidth * 0.5;
      final streamW = 4.2 + math.sin(wavePhase * math.pi * 8) * 0.8;
      final streamH = math.max(0.0, surfaceY - mouthCenterY + 5);
      final streamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            highlightColor.withOpacity(0.75),
            baseColor.withOpacity(0.90),
          ],
        ).createShader(Rect.fromLTWH(streamX - 4, mouthCenterY, 8, streamH));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(streamX - streamW / 2, mouthCenterY, streamW, streamH),
          const Radius.circular(4),
        ),
        streamPaint,
      );
    }

    // Drain / Pour-OUT receding droplets along right inner wall when score drops
    if (pourDirection < 0 && liquidScore >= 0) {
      final drainX = tubeRight - tubeWidth * 0.22;
      final span = math.max(18.0, tubeBottom - surfaceY - 12);
      final dropY = surfaceY + ((wavePhase * 150) % span);
      canvas.drawLine(
        Offset(drainX, surfaceY),
        Offset(drainX + 3, math.min(tubeBottom - 6, surfaceY + 34)),
        Paint()
          ..color = highlightColor.withOpacity(0.6)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(drainX + 2, math.min(tubeBottom - 8, dropY)),
        2.8,
        Paint()..color = highlightColor.withOpacity(0.75),
      );
    }

    // Main 3D colored liquid body + multi-harmonic living water ripples
    if (liquidScore > 0.5 && surfaceY < tubeBottom - 1) {
      final isPouringOrDraining = pourDirection != 0;
      final waveAmp = isPouringOrDraining ? 4.8 : 2.3;
      final ellipseRy = math.max(5.5, tubeWidth * 0.10);

      // Back half of 3D elliptical liquid top disk (visible as darker depth ellipse)
      final backEllipse = Rect.fromCenter(
        center: Offset(
          tubeLeft + tubeWidth / 2,
          surfaceY + math.sin(wavePhase * math.pi * 2) * 0.8,
        ),
        width: tubeWidth,
        height: ellipseRy * 2,
      );
      canvas.drawOval(
        backEllipse,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              highlightColor.withOpacity(0.86),
              meniscusSurfaceColor.withOpacity(0.88),
              deepColor.withOpacity(0.90),
            ],
          ).createShader(backEllipse),
      );

      // Primary undulating water body path (front wave curve -> U bottom)
      final liquidPath = Path()..moveTo(tubeLeft - 2, tubeBottom + 2);
      liquidPath.lineTo(tubeLeft - 2, surfaceY);

      const steps = 36;
      final frontWave = Path();
      final secondaryRipple = Path();
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = tubeLeft - 2 + t * (tubeWidth + 4);
        final w1 = math.sin(wavePhase * math.pi * 2 + t * math.pi * 2.2) * waveAmp;
        final w2 = math.cos(wavePhase * math.pi * 4 - t * math.pi * 3.6) * (waveAmp * 0.42);
        // Gentle elliptical dip across center of glass cylinder
        final meniscusSag = math.sin(t * math.pi) * (ellipseRy * 0.45);
        final y = (surfaceY + meniscusSag + w1 + w2)
            .clamp(mouthCenterY + 6, tubeBottom - 1);
        liquidPath.lineTo(x, y);
        if (i == 0) {
          frontWave.moveTo(x, y);
        } else {
          frontWave.lineTo(x, y);
        }
        final secY = (y - 3.2 + math.sin(wavePhase * math.pi * 6 + t * math.pi * 4) * 1.1)
            .clamp(mouthCenterY + 4, tubeBottom - 2);
        if (i == 0) {
          secondaryRipple.moveTo(x, secY);
        } else {
          secondaryRipple.lineTo(x, secY);
        }
      }
      liquidPath.lineTo(tubeRight + 2, tubeBottom + 2);
      liquidPath.close();

      // 3D cylindrical horizontal + vertical liquid shading
      final liquidRect = Rect.fromLTWH(
        tubeLeft,
        surfaceY,
        tubeWidth,
        math.max(12, tubeBottom - surfaceY),
      );
      canvas.drawPath(
        liquidPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              deepColor.withOpacity(0.88),
              highlightColor.withOpacity(0.92),
              baseColor.withOpacity(0.94),
              deepColor.withOpacity(0.96),
            ],
            stops: const [0.0, 0.24, 0.58, 1.0],
          ).createShader(liquidRect),
      );

      // Secondary subtle shimmer ripple just behind front meniscus
      canvas.drawPath(
        secondaryRipple,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = Colors.white.withOpacity(0.35),
      );

      // Front bright meniscus wave highlight
      canvas.drawPath(
        frontWave,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = Colors.white.withOpacity(0.75),
      );

      // Subtle rising water bubbles (more noticeable while pouring/draining)
      final bubbleCount = isPouringOrDraining ? 7 : 3;
      final bubblePaint = Paint()
        ..color = Colors.white.withOpacity(isPouringOrDraining ? 0.48 : 0.28);
      for (var b = 0; b < bubbleCount; b++) {
        final bx = tubeLeft + tubeWidth * (0.2 + ((b * 0.19) % 0.62));
        final span = math.max(18.0, tubeBottom - surfaceY - 14);
        final by =
            tubeBottom - 10 - (((wavePhase + b * 0.23) % 1.0) * span);
        if (by > surfaceY + 8) {
          canvas.drawCircle(Offset(bx, by), 1.8 + (b % 3) * 0.8, bubblePaint);
        }
      }
    }

    // 3. Subtle graduated glass tick marks along left wall
    final tickPaint = Paint()
      ..color = const Color(0xFF423C36).withOpacity(0.28)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < hawkinsLevels.length; i++) {
      final y = _fracForExactScore(hawkinsLevels[i].score.toDouble()) * tubeBottom;
      final isMajor = hawkinsLevels[i].score == 200 ||
          hawkinsLevels[i].score == 500 ||
          hawkinsLevels[i].score == 1000;
      canvas.drawLine(
        Offset(tubeLeft + 2, y),
        Offset(tubeLeft + (isMajor ? 13 : 7), y),
        tickPaint,
      );
    }

    // 4. Crisp borosilicate glass reflections overlay (left bright ribbon + right edge glint)
    final glassReflection = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withOpacity(0.18),
          Colors.white.withOpacity(0.62),
          Colors.white.withOpacity(0.06),
          Colors.transparent,
          Colors.white.withOpacity(0.24),
          Colors.black.withOpacity(0.10),
        ],
        stops: const [0.0, 0.13, 0.27, 0.72, 0.90, 1.0],
      ).createShader(
          Rect.fromLTWH(tubeLeft, mouthCenterY, tubeWidth, tubeBottom - mouthCenterY));
    canvas.drawRect(
      Rect.fromLTWH(tubeLeft, mouthCenterY, tubeWidth, tubeBottom - mouthCenterY),
      glassReflection,
    );
    canvas.restore();

    // 5. Outer dark-tinted glass wall contour + crisp inner white highlight
    canvas.drawPath(
      tubePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFF6B655E).withOpacity(0.58),
    );

    // 6. 3D Flared Elliptical Rolled Glass Mouth Rim at the top (matching reference photo)
    final lipOuter = Rect.fromCenter(
      center: Offset(w / 2, mouthCenterY),
      width: tubeWidth + lipRxExtra * 2,
      height: lipRy * 2,
    );
    final lipInner = Rect.fromCenter(
      center: Offset(w / 2, mouthCenterY - 0.8),
      width: tubeWidth + lipRxExtra * 0.75,
      height: lipRy * 1.15,
    );
    // Hollow glass mouth backdrop
    canvas.drawOval(
      lipOuter,
      Paint()..color = const Color(0xFFEDE8E1).withOpacity(0.75),
    );
    canvas.drawOval(
      lipInner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF8C867E).withOpacity(0.32),
            Colors.white.withOpacity(0.45),
          ],
        ).createShader(lipInner),
    );
    // Dark crisp glass rim outline + bright specular lip line
    canvas.drawOval(
      lipOuter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFF5D5750).withOpacity(0.75),
    );
    canvas.drawOval(
      lipOuter.deflate(1.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = Colors.white.withOpacity(0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _TestTubePainter oldDelegate) =>
      oldDelegate.liquidScore != liquidScore ||
      oldDelegate.pourDirection != pourDirection ||
      oldDelegate.wavePhase != wavePhase;
}
