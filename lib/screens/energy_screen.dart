import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/energy_chart.dart';
import '../widgets/energy_funnel.dart';
import '../widgets/lang_toggle.dart';
import '../widgets/paper_background.dart';

class EnergyScreen extends StatefulWidget {
  final bool isActive;
  final int visitSeq;

  const EnergyScreen({
    super.key,
    this.isActive = true,
    this.visitSeq = 0,
  });

  @override
  State<EnergyScreen> createState() => _EnergyScreenState();
}

class _EnergyScreenState extends State<EnergyScreen>
    with TickerProviderStateMixin {
  late final AnimationController _tubeCtrl;
  late final AnimationController _rippleCtrl;

  bool _initialized = false;
  bool _revealAnalysis = false;
  int _lastVisitSeq = -1;
  int? _lastScore;

  double _fromScore = 0;
  double? _midScore;
  double _toScore = 0;

  @override
  void initState() {
    super.initState();
    _tubeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && !_revealAnalysis) {
          setState(() => _revealAnalysis = true);
        }
      });
    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
      animationBehavior: AnimationBehavior.preserve,
    );
    if (widget.isActive) {
      _rippleCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _rippleCtrl.dispose();
    _tubeCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final todayCheckIns = context.read<AppState>().todayCheckIns;
    final curr = todayCheckIns.isNotEmpty ? todayCheckIns.last.score : null;

    if (!_initialized) {
      _initialized = true;
      _lastVisitSeq = widget.visitSeq;
      _lastScore = curr;
      if (widget.isActive) {
        _prepareSequence(todayCheckIns, fromZero: true);
        _tubeCtrl.forward(from: 0);
      } else {
        _toScore = (curr ?? 0).toDouble();
        _fromScore = _toScore;
        _revealAnalysis = true;
      }
      return;
    }

    if (curr != _lastScore) {
      final prevScore = _lastScore;
      _lastScore = curr;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _prepareSequence(
            todayCheckIns,
            fromZero: false,
            explicitFrom: prevScore ?? 0,
          );
        });
        _tubeCtrl.forward(from: 0);
      });
    }
  }

  @override
  void didUpdateWidget(covariant EnergyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_rippleCtrl.isAnimating) {
      _rippleCtrl.repeat();
    } else if (!widget.isActive && _rippleCtrl.isAnimating) {
      _rippleCtrl.stop();
    }
    final enteredTab =
        (widget.visitSeq != _lastVisitSeq && widget.isActive) ||
            (!oldWidget.isActive && widget.isActive);
    if (enteredTab) {
      _lastVisitSeq = widget.visitSeq;
      final todayCheckIns = context.read<AppState>().todayCheckIns;
      _lastScore = todayCheckIns.isNotEmpty ? todayCheckIns.last.score : null;
      _prepareSequence(todayCheckIns, fromZero: true);
      _tubeCtrl.forward(from: 0);
    }
  }

  void _prepareSequence(
    List<CheckIn> todayCheckIns, {
    required bool fromZero,
    int? explicitFrom,
  }) {
    _revealAnalysis = false;
    final curr = todayCheckIns.isNotEmpty ? todayCheckIns.last.score : 0;
    final prev = todayCheckIns.length >= 2
        ? todayCheckIns[todayCheckIns.length - 2].score
        : null;

    if (fromZero) {
      if (prev != null && prev != curr && todayCheckIns.length >= 2) {
        _fromScore = 0;
        _midScore = prev.toDouble();
        _toScore = curr.toDouble();
        _tubeCtrl.duration = const Duration(milliseconds: 3800);
      } else {
        _fromScore = 0;
        _midScore = null;
        _toScore = curr.toDouble();
        _tubeCtrl.duration = Duration(milliseconds: curr > 0 ? 2800 : 1100);
      }
    } else {
      _fromScore = (explicitFrom ?? 0).toDouble();
      _midScore = null;
      _toScore = curr.toDouble();
      _tubeCtrl.duration = const Duration(milliseconds: 2400);
    }
  }

  void _replayAnimation() {
    final todayCheckIns = context.read<AppState>().todayCheckIns;
    setState(() {
      _prepareSequence(todayCheckIns, fromZero: true);
    });
    _tubeCtrl.forward(from: 0);
  }

  ({double score, int pourDir}) _sampleTube(double t) {
    if (_revealAnalysis || !_tubeCtrl.isAnimating && t >= 1.0) {
      return (score: _toScore, pourDir: 0);
    }
    if (_midScore != null) {
      if (t < 0.45) {
        final k = Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0));
        return (
          score: lerpDouble(_fromScore, _midScore!, k) ?? _midScore!,
          pourDir: _midScore! > _fromScore ? 1 : 0,
        );
      }
      if (t < 0.56) {
        return (score: _midScore!, pourDir: 0);
      }
      final k =
          Curves.easeInOutCubic.transform(((t - 0.56) / 0.44).clamp(0.0, 1.0));
      final dir = _toScore > _midScore!
          ? 1
          : (_toScore < _midScore! ? -1 : 0);
      return (
        score: lerpDouble(_midScore!, _toScore, k) ?? _toScore,
        pourDir: t >= 0.98 ? 0 : dir,
      );
    }
    final k = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    final dir = _toScore > _fromScore ? 1 : (_toScore < _fromScore ? -1 : 0);
    return (
      score: lerpDouble(_fromScore, _toScore, k) ?? _toScore,
      pourDir: t >= 0.98 ? 0 : dir,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;
    final todayCheckIns = app.todayCheckIns;
    final allCheckIns = [...mockHistoryCheckIns, ...todayCheckIns];

    final allCheckInsForStats = [...mockHistoryCheckIns, ...todayCheckIns];
    final allScores = allCheckInsForStats.map((c) => c.score).toList();
    final weeklyAvg = allScores.isNotEmpty
        ? (allScores.reduce((a, b) => a + b) / allScores.length).round()
        : 0;
    final weeklyAvgLevel = getLevelForScore(weeklyAvg);

    final avgCheckIns = allScores.isNotEmpty
        ? (allCheckInsForStats.length / 7).toStringAsFixed(1)
        : '0.0';
    final avgLow =
        allScores.isNotEmpty ? allScores.reduce((a, b) => a < b ? a : b) : 0;
    final avgHigh =
        allScores.isNotEmpty ? allScores.reduce((a, b) => a > b ? a : b) : 0;

    final emotionCounts = <String, int>{};
    for (final c in allCheckIns) {
      emotionCounts[c.emotion] = (emotionCounts[c.emotion] ?? 0) + 1;
    }
    final mostCommonEmotion = _topEntry(emotionCounts);

    final timeGroups = <String, List<int>>{};
    for (final c in allCheckIns) {
      timeGroups.putIfAbsent(c.timeOfDay, () => []).add(c.score);
    }
    final timeAvgs = timeGroups.entries
        .map((e) => MapEntry(
            e.key, (e.value.reduce((a, b) => a + b) / e.value.length).round()))
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final lowestTime = timeAvgs.isNotEmpty ? timeAvgs.first : null;

    final triggerCounts = <String, int>{};
    for (final c in allCheckIns) {
      for (final tr in c.triggers) {
        triggerCounts[tr] = (triggerCounts[tr] ?? 0) + 1;
      }
    }
    final mostCommonTrigger = _topEntry(triggerCounts);

    final currentScore =
        todayCheckIns.isNotEmpty ? todayCheckIns.last.score : null;
    final todayAvgScore =
        todayCheckIns.isNotEmpty ? getDailyEnergy(todayCheckIns) : null;

    final points = <EnergyPoint>[];
    if (allCheckInsForStats.isNotEmpty) {
      final checkInsByDate = <String, List<CheckIn>>{};
      for (final c in allCheckInsForStats) {
        checkInsByDate.putIfAbsent(c.date, () => []).add(c);
      }
      for (final date in checkInsByDate.keys.toList()..sort()) {
        final dailyScore = getDailyEnergy(checkInsByDate[date]!);
        points.add(EnergyPoint(date, dailyScore));
      }
    }

    return PaperBackground(
      tint: const Color(0xFFEAEFD8),
      blob: AppColors.tealSoft,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.energyLabel.toUpperCase(),
                            style: AppText.sans(
                                size: 11,
                                color: AppColors.teal,
                                letterSpacing: 1.2)),
                        Text(s.energyTitle,
                            style: AppText.serif(
                                size: 26, color: AppColors.text)),
                        Text(s.energySub,
                            style:
                                AppText.sans(size: 14, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const LangToggle(),
                ],
              ),
            ),

            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 700;
                final rightGap = isWide ? 12.0 : 20.0;

                final funnelCard = Container(
                  margin: EdgeInsets.fromLTRB(isWide ? 0 : 20, 0, 20, 16),
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_tubeCtrl, _rippleCtrl]),
                    builder: (context, _) {
                      final sample = _sampleTube(_tubeCtrl.value);
                      final animScore = sample.score;
                      final pourDir = sample.pourDir;
                      final statusText = _revealAnalysis
                          ? (currentScore == null
                              ? (vi
                                  ? 'Ống nghiệm đang trống · Hãy ghi nhận hôm nay'
                                  : 'Tube is empty · Check in today')
                              : (vi
                                  ? 'Mực năng lượng hiện tại: $currentScore (${s.levelName(getLevelForScore(currentScore).name)})'
                                  : 'Current liquid level: $currentScore (${s.levelName(getLevelForScore(currentScore).name)})'))
                          : (pourDir > 0
                              ? (vi
                                  ? 'Đang rót năng lượng lên mức ${animScore.round()}...'
                                  : 'Pouring energy up to ${animScore.round()}...')
                              : pourDir < 0
                                  ? (vi
                                      ? 'Đang đổ bớt nước xuống mức ${animScore.round()}...'
                                      : 'Draining energy down to ${animScore.round()}...')
                                  : (vi
                                      ? 'Đang ổn định mực nước trong ống nghiệm...'
                                      : 'Settling test tube level...'));

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      vi
                                          ? 'Ống nghiệm Ý thức'
                                          : 'Energy Test Tube',
                                      style: AppText.serif(
                                        size: 21,
                                        weight: FontWeight.w600,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    Text(
                                      vi
                                          ? 'Nước & màu theo mức năng lượng rung động 20–1000'
                                          : 'Colored liquid rises & drains across 20–1000',
                                      style: AppText.sans(
                                          size: 13, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: _replayAnimation,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: AppColors.teal.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                        color:
                                            AppColors.teal.withOpacity(0.28)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.replay_rounded,
                                          size: 14, color: AppColors.teal),
                                      const SizedBox(width: 4),
                                      Text(
                                        vi ? 'Xem lại' : 'Replay',
                                        style: AppText.sans(
                                          size: 11,
                                          weight: FontWeight.w600,
                                          color: AppColors.teal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: (pourDir < 0
                                      ? AppColors.pink
                                      : AppColors.teal)
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (pourDir < 0
                                        ? AppColors.pink
                                        : AppColors.teal)
                                    .withOpacity(0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  pourDir < 0
                                      ? Icons.water_drop_outlined
                                      : Icons.science_outlined,
                                  size: 15,
                                  color: pourDir < 0
                                      ? AppColors.pink
                                      : AppColors.teal,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    statusText,
                                    style: AppText.sans(
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: pourDir < 0
                                          ? AppColors.pink
                                          : AppColors.teal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          EnergyFunnel(
                            s: s,
                            currentScore: currentScore,
                            avgScore: todayAvgScore,
                            animatedScore: animScore,
                            pourDirection: pourDir,
                            wavePhase: _rippleCtrl.value,
                            showMarkers: _revealAnalysis,
                          ),
                        ],
                      );
                    },
                  ),
                );

                final measuringCard = Container(
                  margin: EdgeInsets.fromLTRB(20, 0, rightGap, 16),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(24),
                    border:
                        Border.all(color: AppColors.teal.withOpacity(0.2)),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.teal,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        vi
                            ? 'Đang đo mực nước năng lượng...'
                            : 'Measuring your test tube energy...',
                        textAlign: TextAlign.center,
                        style: AppText.serif(
                            size: 17,
                            weight: FontWeight.w600,
                            color: AppColors.text),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        vi
                            ? 'Kết quả phân tích chi tiết của ngày sẽ xuất hiện ngay sau khi mực nước trong ống nghiệm ổn định.'
                            : 'Your daily insights and breakdown will appear once the liquid settles in the test tube.',
                        textAlign: TextAlign.center,
                        style: AppText.sans(
                            size: 12.8, height: 1.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                );

                final chartCard = points.isEmpty
                    ? null
                    : Container(
                        margin: EdgeInsets.fromLTRB(20, 0, rightGap, 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.paper.withOpacity(0.88),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.energyChartTitle,
                                style: AppText.sans(
                                    size: 12, color: AppColors.muted)),
                            Text(s.energyChartSub,
                                style: AppText.sans(
                                    size: 11, color: AppColors.muted3)),
                            const SizedBox(height: 12),
                            EnergyChart(
                                points: points,
                                thresholdLabel: s.energyThreshold),
                          ],
                        ),
                      );

                final statsGrid = Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, rightGap, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.energyWeeklyInsights,
                          style:
                              AppText.sans(size: 13, color: AppColors.muted)),
                      const SizedBox(height: 10),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio:
                            MediaQuery.sizeOf(context).width < 390 ? 1.38 : 1.55,
                        children: [
                          _StatCard(
                              value: '$weeklyAvg',
                              sub: s.levelName(weeklyAvgLevel.name),
                              label: s.energyWeeklyAvg,
                              color: AppColors.teal,
                              bg: const Color(0xFFEAEFD8)),
                          _StatCard(
                              value: '$avgCheckIns${s.energyPerDay}',
                              sub: s.energyGentleConsistency,
                              label: s.energyAvgCheckins,
                              color: AppColors.lavender,
                              bg: const Color(0xFFF4E6D2)),
                          _StatCard(
                              value: '$avgLow–$avgHigh',
                              sub: s.energyLowToHigh,
                              label: s.energyDailyRange,
                              color: AppColors.gold,
                              bg: const Color(0xFFF5EFE0)),
                          _StatCard(
                              value: mostCommonEmotion == null
                                  ? '—'
                                  : s.emotionLabel(mostCommonEmotion.key),
                              sub: s.energyTimes(mostCommonEmotion?.value ?? 0),
                              label: s.energyCommonEmotion,
                              color: AppColors.pink,
                              bg: const Color(0xFFFBE8DB)),
                        ],
                      ),
                    ],
                  ),
                );

                final analysisSection = !_revealAnalysis
                    ? measuringCard
                    : TweenAnimationBuilder<double>(
                        key: ValueKey('revealed_${currentScore ?? 0}_$_lastVisitSeq'),
                        tween: Tween<double>(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOut,
                        builder: (context, opacity, child) => Opacity(
                          opacity: opacity,
                          child: child,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (chartCard != null) chartCard,
                            statsGrid,
                            const SizedBox(height: 16),
                          ],
                        ),
                      );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: analysisSection),
                      Expanded(flex: 6, child: funnelCard),
                    ],
                  );
                }

                // On mobile: Test Tube animates at the top FIRST, then analysis appears below!
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    funnelCard,
                    analysisSection,
                  ],
                );
              },
            ),

            if (_revealAnalysis) ...[
              if (lowestTime != null)
                _InsightRow(
                  iconData: Icons.nights_stay_rounded,
                  label: s.energyTenderTime,
                  value: '${s.tod(lowestTime.key)} · avg ${lowestTime.value}',
                  sub: s.energyTenderSub,
                  color: AppColors.lavender,
                ),
              if (mostCommonTrigger != null)
                _InsightRow(
                  iconData: Icons.eco_rounded,
                  label: s.energyMainFactor,
                  value: s.triggerLabel(mostCommonTrigger.key),
                  sub: s.energyAppearedIn(mostCommonTrigger.value),
                  color: AppColors.teal,
                ),
              if (todayCheckIns.isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.energyTodayCheckins,
                          style:
                              AppText.sans(size: 12, color: AppColors.muted)),
                      const SizedBox(height: 10),
                      ...todayCheckIns.map((c) {
                        final lv = getLevelForScore(c.score);
                        final isAbove = c.score >= 200;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(colors: [
                                    lv.auraOuter.withOpacity(0.4),
                                    lv.auraInner.withOpacity(0.4),
                                  ]),
                                ),
                                child: Center(
                                  child: Text('${c.score}',
                                      style: AppText.sans(
                                          size: 10,
                                          weight: FontWeight.w700,
                                          color: Colors.white)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: s.tod(c.timeOfDay),
                                      style: AppText.sans(
                                          size: 13, weight: FontWeight.w600)),
                                  WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                            left: 6, right: 4),
                                        child: Icon(
                                            AppIcons.emotion(c.emotion),
                                            size: 13,
                                            color: AppColors.muted),
                                      )),
                                  TextSpan(
                                      text: s.emotionLabel(c.emotion),
                                      style: AppText.sans(
                                          size: 12, color: AppColors.muted)),
                                ])),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isAbove
                                      ? const Color(0xFFEAEFD8)
                                      : const Color(0xFFF7ECDB),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(s.levelName(lv.name),
                                    style: AppText.sans(
                                        size: 11,
                                        weight: FontWeight.w600,
                                        color: isAbove
                                            ? AppColors.aboveText
                                            : AppColors.belowText)),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
            ],

            Container(
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lavender2.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.lavender2.withOpacity(0.2)),
              ),
              child: Text(s.energyDisclaimer,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                      size: 12, color: AppColors.muted, height: 1.6)),
            ),
          ],
        ),
      ),
    );
  }

  static MapEntry<String, int>? _topEntry(Map<String, int> map) {
    if (map.isEmpty) return null;
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.first;
  }
}

class _StatCard extends StatelessWidget {
  final String value, sub, label;
  final Color color, bg;
  const _StatCard(
      {required this.value,
      required this.sub,
      required this.label,
      required this.color,
      required this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.125)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.serif(
                  size: 20, weight: FontWeight.w600, height: 1.2)),
          const SizedBox(height: 2),
          Text(sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppText.sans(size: 11, weight: FontWeight.w600, color: color)),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(size: 11, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final IconData iconData;
  final String label, value, sub;
  final Color color;
  const _InsightRow(
      {required this.iconData,
      required this.label,
      required this.value,
      required this.sub,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.75),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(iconData, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppText.sans(size: 12, color: AppColors.muted)),
                Text(value,
                    style: AppText.sans(size: 14, weight: FontWeight.w600)),
                Text(sub,
                    style: AppText.sans(
                        size: 11, color: color, style: FontStyle.italic)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
