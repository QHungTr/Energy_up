import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/paper_background.dart';

class InsightsScreen extends StatefulWidget {
  final bool embedded;
  const InsightsScreen({super.key, this.embedded = false});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  // 0 = Day, 1 = Week, 2 = Month, 3 = Year
  int _periodIndex = 1;
  int _offset = 0; // 0 = current period, -1 = previous period, etc.

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;
    // Use ALL permanent persisted check-ins across every day/week/month/year
    final allCheckIns = [...app.checkIns]
      ..sort((a, b) => a.date.compareTo(b.date));

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<CheckIn> periodCheckIns;
    String periodLabel;

    if (_periodIndex == 0) {
      // Day
      final targetDay = today.add(Duration(days: _offset));
      final targetKey = _fmtDate(targetDay);
      periodCheckIns = allCheckIns.where((c) => c.date == targetKey).toList();
      if (_offset == 0) {
        periodLabel = vi ? 'Hôm nay ($targetKey)' : 'Today ($targetKey)';
      } else if (_offset == -1) {
        periodLabel = vi ? 'Hôm qua ($targetKey)' : 'Yesterday ($targetKey)';
      } else {
        periodLabel = targetKey;
      }
    } else if (_periodIndex == 1) {
      // Week (7-day window)
      final endDay = today.add(Duration(days: _offset * 7));
      final startDay = endDay.subtract(const Duration(days: 6));
      final startKey = _fmtDate(startDay);
      final endKey = _fmtDate(endDay);
      periodCheckIns = allCheckIns
          .where((c) => c.date.compareTo(startKey) >= 0 && c.date.compareTo(endKey) <= 0)
          .toList();
      periodLabel = _offset == 0
          ? (vi ? '7 ngày qua ($startKey → $endKey)' : 'Last 7 days ($startKey → $endKey)')
          : '$startKey → $endKey';
    } else if (_periodIndex == 2) {
      // Month
      final targetMonth = DateTime(now.year, now.month + _offset, 1);
      final ym =
          '${targetMonth.year}-${targetMonth.month.toString().padLeft(2, '0')}';
      periodCheckIns =
          allCheckIns.where((c) => c.date.startsWith(ym)).toList();
      periodLabel = _offset == 0
          ? (vi ? 'Tháng ${targetMonth.month}/${targetMonth.year}' : 'Month ${targetMonth.month}/${targetMonth.year}')
          : '${targetMonth.month}/${targetMonth.year}';
    } else {
      // Year
      final targetYear = now.year + _offset;
      final yPrefix = '$targetYear-';
      periodCheckIns =
          allCheckIns.where((c) => c.date.startsWith(yPrefix)).toList();
      periodLabel = vi ? 'Năm $targetYear' : 'Year $targetYear';
    }

    final hasDataInPeriod = periodCheckIns.isNotEmpty;
    final scores = periodCheckIns.map((c) => c.score).toList();
    final avgScore = hasDataInPeriod
        ? (scores.reduce((a, b) => a + b) / scores.length).round()
        : 0;
    final minScore = hasDataInPeriod
        ? scores.reduce((a, b) => a < b ? a : b)
        : 0;
    final maxScore = hasDataInPeriod
        ? scores.reduce((a, b) => a > b ? a : b)
        : 0;
    final avgLevel = getLevelForScore(avgScore > 0 ? avgScore : 200);

    // Emotion frequency
    final emotionCounts = <String, int>{};
    for (final c in periodCheckIns) {
      emotionCounts[c.emotion] = (emotionCounts[c.emotion] ?? 0) + 1;
    }
    final topEmotions = emotionCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Trigger frequency
    final triggerCounts = <String, int>{};
    for (final c in periodCheckIns) {
      for (final t in c.triggers) {
        triggerCounts[t] = (triggerCounts[t] ?? 0) + 1;
      }
    }
    final topTriggers = triggerCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Time of day breakdown
    final timeGroups = <String, List<int>>{};
    for (final c in periodCheckIns) {
      timeGroups.putIfAbsent(c.timeOfDay, () => []).add(c.score);
    }
    final timeAvgs = timeGroups.entries
        .map((e) => MapEntry(
            e.key, (e.value.reduce((a, b) => a + b) / e.value.length).round()))
        .toList()
      ..sort((a, b) {
        const order = ['Morning', 'Afternoon', 'Evening', 'Night'];
        return order.indexOf(a.key).compareTo(order.indexOf(b.key));
      });

    // Trend direction
    String trendLabel = vi ? '➡️ Ổn định' : '➡️ Stable';
    if (periodCheckIns.length >= 2) {
      final half = (periodCheckIns.length / 2).ceil();
      final firstHalf = periodCheckIns.take(half).toList();
      final secondHalf = periodCheckIns.skip(half).toList();
      final firstAvg =
          (firstHalf.fold<int>(0, (s, c) => s + c.score) / firstHalf.length).round();
      final secondAvg = secondHalf.isEmpty
          ? firstAvg
          : (secondHalf.fold<int>(0, (s, c) => s + c.score) / secondHalf.length)
              .round();
      final trend = secondAvg > firstAvg + 8
          ? 'up'
          : secondAvg < firstAvg - 8
              ? 'down'
              : 'stable';
      trendLabel = vi
          ? (trend == 'up' ? '📈 Tăng' : trend == 'down' ? '📉 Giảm' : '➡️ Ổn định')
          : (trend == 'up' ? '📈 Rising' : trend == 'down' ? '📉 Declining' : '➡️ Stable');
    }

    // Build timeline buckets (by month for Year view, by date for Day/Week/Month)
    final bucketMap = <String, List<CheckIn>>{};
    for (final c in periodCheckIns) {
      final bucketKey = _periodIndex == 3 ? c.date.substring(0, 7) : c.date;
      bucketMap.putIfAbsent(bucketKey, () => []).add(c);
    }
    final bucketKeys = bucketMap.keys.toList()..sort((a, b) => b.compareTo(a));

    final contentChildren = <Widget>[
      if (widget.embedded)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Divider(color: AppColors.lavender.withOpacity(0.18), height: 1),
        ),
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(24, widget.embedded ? 8 : 16, 24, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            vi
                                ? 'XU HƯỚNG VĨNH VIỄN'
                                : 'PERMANENT TRENDS',
                            style: AppText.sans(
                                size: 11,
                                weight: FontWeight.w700,
                                color: AppColors.lavender,
                                letterSpacing: 1.2)),
                        Text(vi ? 'Xu hướng Năng lượng' : 'Energy Trends',
                            style: AppText.serif(
                                size: widget.embedded ? 22 : 26,
                                color: AppColors.text)),
                        const SizedBox(height: 2),
                        Text(
                          vi
                              ? '${allCheckIns.length} lần ghi nhận đã lưu · $periodLabel'
                              : '${allCheckIns.length} saved check-ins · $periodLabel',
                          style: AppText.sans(size: 13, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 4 Period Tabs: Day · Week · Month · Year
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.paper.withOpacity(0.85),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  _PeriodTab(
                    label: vi ? 'Ngày' : 'Day',
                    isActive: _periodIndex == 0,
                    onTap: () => setState(() {
                      _periodIndex = 0;
                      _offset = 0;
                    }),
                  ),
                  _PeriodTab(
                    label: vi ? 'Tuần' : 'Week',
                    isActive: _periodIndex == 1,
                    onTap: () => setState(() {
                      _periodIndex = 1;
                      _offset = 0;
                    }),
                  ),
                  _PeriodTab(
                    label: vi ? 'Tháng' : 'Month',
                    isActive: _periodIndex == 2,
                    onTap: () => setState(() {
                      _periodIndex = 2;
                      _offset = 0;
                    }),
                  ),
                  _PeriodTab(
                    label: vi ? 'Năm' : 'Year',
                    isActive: _periodIndex == 3,
                    onTap: () => setState(() {
                      _periodIndex = 3;
                      _offset = 0;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Period navigation (< Previous | Label | Next >)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  IconButton(
                    tooltip: vi ? 'Kỳ trước' : 'Previous',
                    onPressed: () => setState(() => _offset--),
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: AppColors.lavender),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.paper.withOpacity(0.85),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        periodLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.sans(
                          size: 13,
                          weight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: vi ? 'Kỳ sau' : 'Next',
                    onPressed:
                        _offset < 0 ? () => setState(() => _offset++) : null,
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      color: _offset < 0
                          ? AppColors.lavender
                          : AppColors.muted3,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.paper.withOpacity(0.85),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (!hasDataInPeriod)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.86),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    Icon(Icons.timeline_rounded,
                        size: 38, color: AppColors.lavender.withOpacity(0.7)),
                    const SizedBox(height: 10),
                    Text(
                      vi
                          ? 'Chưa có ghi nhận trong $periodLabel'
                          : 'No check-ins in $periodLabel',
                      textAlign: TextAlign.center,
                      style: AppText.serif(size: 17, color: AppColors.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      vi
                          ? 'Dữ liệu cũ của bạn vẫn được lưu vĩnh viễn. Hãy bấm < Kỳ trước hoặc chuyển sang Tuần / Tháng / Năm để xem lại lịch sử nhé.'
                          : 'Your past logs are saved permanently. Tap < Previous or switch to Week / Month / Year to inspect history.',
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                          size: 12.5, color: AppColors.muted, height: 1.45),
                    ),
                  ],
                ),
              )
            else ...[

            // Main metrics
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vi ? 'TỔNG QUAN' : 'OVERVIEW',
                      style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 0.9)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.paper.withOpacity(0.88),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: AppColors.lavender.withOpacity(0.15), width: 1.5),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(avgScore.toString(),
                                  style: AppText.serif(
                                      size: 32, weight: FontWeight.w700, height: 1)),
                              const SizedBox(height: 4),
                              Text(s.levelName(avgLevel.name),
                                  style: AppText.sans(
                                      size: 13, weight: FontWeight.w600, color: AppColors.lavender)),
                              Text(vi ? 'Năng lượng trung bình' : 'Average energy',
                                  style: AppText.sans(size: 11, color: AppColors.muted)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.paper.withOpacity(0.88),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: AppColors.gold.withOpacity(0.15), width: 1.5),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$minScore–$maxScore',
                                      style: AppText.serif(
                                          size: 18, weight: FontWeight.w700, height: 1)),
                                  const SizedBox(height: 2),
                                  Text(vi ? 'Khoảng' : 'Range',
                                      style: AppText.sans(size: 10, color: AppColors.gold)),
                                  Text(vi ? 'từ thấp đến cao' : 'low to high',
                                      style: AppText.sans(size: 10, color: AppColors.muted)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.paper.withOpacity(0.88),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: AppColors.teal.withOpacity(0.15), width: 1.5),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(trendLabel,
                                      style: AppText.sans(
                                          size: 13, weight: FontWeight.w600, height: 1)),
                                  const SizedBox(height: 2),
                                  Text(vi ? 'Xu hướng' : 'Trend',
                                      style: AppText.sans(size: 10, color: AppColors.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Time breakdown
            if (timeAvgs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vi ? 'NĂNG LƯỢNG THEO GIỜ' : 'ENERGY BY TIME',
                        style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 0.9)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.88),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < timeAvgs.length; i++) ...[
                            _TimeBreakdownRow(
                              label: s.tod(timeAvgs[i].key),
                              score: timeAvgs[i].value,
                              maxScore: maxScore,
                            ),
                            if (i < timeAvgs.length - 1)
                              Divider(
                                  color: AppColors.muted3.withOpacity(0.3), height: 12),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // Top emotions
            if (topEmotions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vi ? 'CẢM XÚC THƯỜNG GẶP' : 'TOP EMOTIONS',
                        style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 0.9)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.88),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < topEmotions.take(5).length; i++) ...[
                            _FrequencyRow(
                              icon: AppIcons.emotion(topEmotions[i].key),
                              label: s.emotionLabel(topEmotions[i].key),
                              count: topEmotions[i].value,
                              total: periodCheckIns.length,
                              color: AppColors.pink,
                            ),
                            if (i < topEmotions.take(5).length - 1)
                              Divider(
                                  color: AppColors.muted3.withOpacity(0.3), height: 12),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // Top triggers
            if (topTriggers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vi ? 'YẾU TỐ ẢNH HƯỞNG NHIỀU NHẤT' : 'TOP TRIGGERS',
                        style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 0.9)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.88),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < topTriggers.take(5).length; i++) ...[
                            _FrequencyRow(
                              icon: AppIcons.trigger(topTriggers[i].key),
                              label: s.triggerLabel(topTriggers[i].key),
                              count: topTriggers[i].value,
                              total: periodCheckIns.length,
                              color: AppColors.teal,
                            ),
                            if (i < topTriggers.take(5).length - 1)
                              Divider(
                                  color: AppColors.muted3.withOpacity(0.3), height: 12),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),

            // Permanent timeline history across days / months
            if (bucketKeys.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vi
                          ? 'LỊCH SỬ BIẾN ĐỘNG (${bucketKeys.length} MỐC)'
                          : 'ENERGY HISTORY (${bucketKeys.length})',
                      style: AppText.sans(
                          size: 11, color: AppColors.muted, letterSpacing: 0.9),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.88),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < bucketKeys.take(12).length; i++) ...[
                            Builder(builder: (_) {
                              final key = bucketKeys[i];
                              final logs = bucketMap[key]!;
                              final avg = getDailyEnergy(logs);
                              final lastEmo = s.emotionLabel(logs.last.emotion);
                              final col = avg >= 200
                                  ? AppColors.teal
                                  : AppColors.pink;
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 86,
                                      child: Text(
                                        key,
                                        style: AppText.sans(
                                          size: 12,
                                          weight: FontWeight.w600,
                                          color: AppColors.textSoft,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '$lastEmo · ${logs.length} ${vi ? 'lần' : 'logs'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.sans(
                                            size: 12.2, color: AppColors.muted),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: col.withOpacity(0.14),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '$avg',
                                        style: AppText.sans(
                                          size: 12,
                                          weight: FontWeight.w700,
                                          color: col,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            if (i < bucketKeys.take(12).length - 1)
                              Divider(
                                  color: AppColors.muted3.withOpacity(0.25),
                                  height: 10),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Info note
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.tealSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.teal.withOpacity(0.2)),
              ),
              child: Text(
                  vi
                      ? 'Những thống kê này dựa trên toàn bộ lịch sử ghi nhận vĩnh viễn của bạn qua từng ngày, tuần, tháng và năm.'
                      : 'These insights reflect your permanent check-in history across days, weeks, months, and years.',
                  style: AppText.sans(size: 12, color: AppColors.textSoft, height: 1.6)),
            ),
            ],
          ];

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: contentChildren,
      );
    }

    return PaperBackground(
      tint: const Color(0xFFF0E8DC),
      blob: AppColors.lavenderLight,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.paddingOf(context).bottom),
          children: contentChildren,
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, Strings s) {
    final vi = s.lang == Lang.vi;
    return PaperBackground(
      tint: const Color(0xFFF0E8DC),
      blob: AppColors.lavenderLight,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.lavender.withOpacity(0.1),
                  ),
                  child: const Center(
                    child: Icon(Icons.insert_chart_outlined,
                        color: AppColors.lavender, size: 28),
                  ),
                ),
                const SizedBox(height: 16),
                Text(vi ? 'Chưa có dữ liệu' : 'No data yet',
                    style: AppText.serif(size: 20, color: AppColors.text)),
                const SizedBox(height: 8),
                Text(
                    vi
                        ? 'Hãy bắt đầu ghi nhận năng lượng để xem những xu hướng.'
                        : 'Start checking in to see your patterns.',
                    style: AppText.sans(size: 14, color: AppColors.muted, height: 1.6),
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodTab extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _PeriodTab({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: isActive
                ? const LinearGradient(colors: [AppColors.lavender, AppColors.lavenderLight])
                : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: AppText.sans(
                  size: 13,
                  weight: isActive ? FontWeight.w600 : FontWeight.w400,
                  color: isActive ? Colors.white : AppColors.muted)),
        ),
      ),
    );
  }
}

class _TimeBreakdownRow extends StatelessWidget {
  final String label;
  final int score;
  final int maxScore;

  const _TimeBreakdownRow({
    required this.label,
    required this.score,
    required this.maxScore,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label,
              style: AppText.sans(size: 13, weight: FontWeight.w500, color: AppColors.text)),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: score / maxScore,
                    minHeight: 8,
                    backgroundColor: AppColors.muted3.withOpacity(0.2),
                    valueColor: AlwaysStoppedAnimation(AppColors.lavender.withOpacity(0.6)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('$score',
                  style: AppText.sans(size: 13, weight: FontWeight.w600, color: AppColors.text)),
            ],
          ),
        ),
      ],
    );
  }
}

class _FrequencyRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final int total;
  final Color color;

  const _FrequencyRow({
    required this.icon,
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Icon(icon, size: 16, color: color),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: AppText.sans(size: 13, weight: FontWeight.w500, color: AppColors.text)),
              Text('$count lần',
                  style: AppText.sans(size: 12, weight: FontWeight.w500, color: AppColors.lavender)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 60,
          height: 20,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: count / total,
              minHeight: 4,
              backgroundColor: AppColors.muted3.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation(color.withOpacity(0.5)),
            ),
          ),
        ),
      ],
    );
  }
}
