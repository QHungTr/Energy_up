import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/paper_background.dart';
import '../widgets/streak_flame.dart';

class _Day {
  final int dayOfMonth;
  final int score; // 0 = no check-in that day
  final bool isToday;
  const _Day(this.dayOfMonth, this.score, this.isToday);
}

const _monthNamesEn = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _monthNamesVi = [
  'Tháng 1', 'Tháng 2', 'Tháng 3', 'Tháng 4', 'Tháng 5', 'Tháng 6',
  'Tháng 7', 'Tháng 8', 'Tháng 9', 'Tháng 10', 'Tháng 11', 'Tháng 12',
];

/// Every real day of the current calendar month, scored from the user's
/// actual check-ins (not demo data) so the grid reflects genuine consistency.
/// Returns null for leading blank cells before day 1 (for weekday alignment).
List<_Day?> _buildMonthDays(AppState app) {
  final today = DateTime.now();
  final firstOfMonth = DateTime(today.year, today.month, 1);
  final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
  final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 1 -> 0 blanks

  return [
    ...List.filled(leadingBlanks, null),
    ...List.generate(daysInMonth, (i) {
      final day = i + 1;
      final d = DateTime(today.year, today.month, day);
      final checkIns = app.checkInsOn(dateKey(d));
      final score = checkIns.isEmpty ? 0 : getDailyEnergy(checkIns);
      return _Day(day, score, day == today.day);
    }),
  ];
}

class JourneyScreen extends StatelessWidget {
  final bool isActive;
  final VoidCallback? onStartCheckIn;
  final ValueChanged<CheckIn>? onEditCheckIn;

  const JourneyScreen({
    super.key,
    this.isActive = true,
    this.onStartCheckIn,
    this.onEditCheckIn,
  });

  void _showDayJournalPopup(
    BuildContext context, {
    required AppState app,
    required DateTime date,
    required int score,
    required bool isToday,
  }) {
    final s = app.s;
    final vi = s.lang == Lang.vi;
    final key = dateKey(date);
    final dateTitle = vi
        ? '${isToday ? 'Hôm nay · ' : ''}${date.day}/${date.month}/${date.year}'
        : '${isToday ? 'Today · ' : ''}${_monthNamesEn[date.month - 1]} ${date.day}, ${date.year}';

    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF2D251C).withOpacity(0.42),
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final liveApp = ctx.watch<AppState>();
            final liveLogs = liveApp.checkInsOn(key);
            final liveScore =
                liveLogs.isEmpty ? 0 : getDailyEnergy(liveLogs);
            final liveLevel =
                liveScore > 0 ? getLevelForScore(liveScore) : null;
            final liveAura = liveLevel?.auraOuter ?? AppColors.lavender;
            final liveInner = liveLevel?.auraInner ?? AppColors.lavender2;

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: 440, maxHeight: 600),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF4),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: liveScore > 0
                          ? liveAura
                          : AppColors.lavender.withOpacity(0.28),
                      width: liveScore > 0 ? 2.4 : 1.4,
                    ),
                    boxShadow: [
                      if (liveScore > 0) ...[
                        BoxShadow(
                          color: liveAura.withOpacity(0.42),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: liveInner.withOpacity(0.22),
                          blurRadius: 42,
                          spreadRadius: 4,
                        ),
                      ] else
                        BoxShadow(
                          color: const Color(0xFF4A3C2C).withOpacity(0.18),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: AppColors.paper,
                                border: Border.all(
                                  color: liveScore > 0
                                      ? liveAura
                                      : AppColors.muted3.withOpacity(0.35),
                                  width: 2,
                                ),
                                boxShadow: liveScore > 0
                                    ? [
                                        BoxShadow(
                                          color: liveAura.withOpacity(0.35),
                                          blurRadius: 10,
                                        ),
                                      ]
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                liveScore > 0 ? '$liveScore' : '${date.day}',
                                style: AppText.serif(
                                  size: liveScore > 0 ? 15 : 17,
                                  weight: FontWeight.w700,
                                  color: liveScore > 0
                                      ? liveAura
                                      : AppColors.muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dateTitle,
                                    style: AppText.serif(
                                      size: 18,
                                      weight: FontWeight.w700,
                                      color: AppColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    liveScore > 0 && liveLevel != null
                                        ? '${s.levelName(liveLevel.name)} · ${liveLogs.length} ${vi ? 'lần ghi nhận' : 'check-ins'}'
                                        : (vi
                                            ? 'Chưa có nhật ký ngày này'
                                            : 'No journal entries this day'),
                                    style: AppText.sans(
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: liveScore > 0
                                          ? liveAura
                                          : AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(dlgCtx).pop(),
                              icon: const Icon(Icons.close_rounded,
                                  color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: (liveScore > 0 ? liveAura : AppColors.lavender)
                            .withOpacity(0.18),
                      ),

                      // Scrollable journal body
                      Flexible(
                        child: liveLogs.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.menu_book_outlined,
                                        size: 38,
                                        color:
                                            AppColors.muted3.withOpacity(0.75)),
                                    const SizedBox(height: 10),
                                    Text(
                                      vi
                                          ? 'Ngày này chưa có dòng nhật ký nào.'
                                          : 'No journal notes recorded for this day yet.',
                                      textAlign: TextAlign.center,
                                      style: AppText.sans(
                                          size: 13.5, color: AppColors.muted),
                                    ),
                                    if (onStartCheckIn != null && isToday) ...[
                                      const SizedBox(height: 14),
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.teal,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.of(dlgCtx).pop();
                                          onStartCheckIn!();
                                        },
                                        icon: const Icon(Icons.add_rounded,
                                            size: 18),
                                        label: Text(vi
                                            ? 'Ghi nhận ngay'
                                            : 'Check in now'),
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(16),
                                itemCount: liveLogs.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final c = liveLogs[i];
                                  final cLv = getLevelForScore(c.score);
                                  final cColor = cLv.auraOuter;
                                  final noteText = c.reflection.trim();
                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.paper,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: cColor.withOpacity(0.45),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              '${s.tod(c.timeOfDay)} · ${c.time}',
                                              style: AppText.sans(
                                                size: 11.5,
                                                weight: FontWeight.w600,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color:
                                                    cColor.withOpacity(0.14),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color:
                                                      cColor.withOpacity(0.4),
                                                ),
                                              ),
                                              child: Text(
                                                '${c.score} · ${s.emotionLabel(c.emotion)}',
                                                style: AppText.sans(
                                                  size: 11,
                                                  weight: FontWeight.w700,
                                                  color: cColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (c.triggers.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: c.triggers
                                                .map((tr) => Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: AppColors.canvas,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(999),
                                                      ),
                                                      child: Text(
                                                        s.triggerLabel(tr),
                                                        style: AppText.sans(
                                                          size: 10.5,
                                                          color:
                                                              AppColors.textSoft,
                                                        ),
                                                      ),
                                                    ))
                                                .toList(),
                                          ),
                                        ],
                                        if (noteText.isNotEmpty) ...[
                                          const SizedBox(height: 9),
                                          Text(
                                            noteText,
                                            style: AppText.sans(
                                              size: 13.5,
                                              color: AppColors.text,
                                              height: 1.5,
                                            ),
                                          ),
                                        ] else ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            vi
                                                ? '(Không có ghi chú thêm)'
                                                : '(No additional note)',
                                            style: AppText.sans(
                                              size: 12,
                                              color: AppColors.muted2,
                                              style: FontStyle.italic,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${vi ? 'Bài tập' : 'Practice'}: ${s.levelPractice(cLv.practice)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppText.sans(
                                                  size: 11,
                                                  color: AppColors.teal,
                                                  weight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (onEditCheckIn != null)
                                              TextButton.icon(
                                                style: TextButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: const EdgeInsets
                                                      .symmetric(horizontal: 6),
                                                ),
                                                onPressed: () {
                                                  Navigator.of(dlgCtx).pop();
                                                  onEditCheckIn!(c);
                                                },
                                                icon: const Icon(
                                                    Icons.edit_outlined,
                                                    size: 14),
                                                label: Text(
                                                  vi ? 'Sửa' : 'Edit',
                                                  style: AppText.sans(size: 11),
                                                ),
                                              ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    const Color(0xFFB3382D),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6),
                                              ),
                                              onPressed: () async {
                                                await liveApp
                                                    .deleteCheckIn(c.id);
                                                setDlgState(() {});
                                              },
                                              icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 14),
                                              label: Text(
                                                vi ? 'Xóa' : 'Delete',
                                                style: AppText.sans(
                                                  size: 11,
                                                  color:
                                                      const Color(0xFFB3382D),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),

                      if (onStartCheckIn != null && liveLogs.isNotEmpty) ...[
                        Divider(
                          height: 1,
                          color: (liveScore > 0 ? liveAura : AppColors.lavender)
                              .withOpacity(0.14),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(dlgCtx).pop();
                                onStartCheckIn!();
                              },
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: Text(vi
                                  ? 'Thêm ghi nhận mới'
                                  : 'Add another check-in'),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  int? _latestEnergyScore(AppState app) {
    if (app.todayCheckIns.isNotEmpty) {
      return getDailyEnergy(app.todayCheckIns);
    }
    if (app.checkIns.isEmpty) return null;
    final sortedDates = app.checkIns.map((c) => c.date).toList()..sort();
    final latestDay = app.checkInsOn(sortedDates.last);
    if (latestDay.isEmpty) return null;
    return getDailyEnergy(latestDay);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;
    final monthDays = _buildMonthDays(app);
    final today = DateTime.now();
    final monthLabel =
        '${vi ? _monthNamesVi[today.month - 1] : _monthNamesEn[today.month - 1]}, ${today.year}';
    final weekdayHeaders =
        vi ? ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'] : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final streak = app.currentStreak;
    final longestStreak = app.longestStreak;
    final totalCheckIns = app.checkIns.length;
    final progress = (streak / 21).clamp(0.0, 1.0);
    const minCheckInsToIgnite = 3;
    final isFlameLit = streak > 0 && totalCheckIns >= minCheckInsToIgnite;
    final remainingToIgnite =
        (minCheckInsToIgnite - totalCheckIns).clamp(0, minCheckInsToIgnite);
    final scoreForFlame = _latestEnergyScore(app);
    final flamePalette = flamePaletteForScore(scoreForFlame);
    final flameLevel =
        scoreForFlame != null ? getLevelForScore(scoreForFlame) : null;
    final flameLevelName =
        flameLevel != null ? s.levelName(flameLevel.name) : null;

    final milestones = [
      [7, s.journeyFirstWeek, Icons.eco_rounded],
      [14, s.journeyTwoWeeks, Icons.spa_rounded],
      [21, s.journeyTwentyOne, Icons.auto_awesome_rounded],
    ];

    return PaperBackground(
      tint: const Color(0xFFF5EFE0),
      blob: AppColors.goldLight,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 20, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vi ? 'NHẬT KÝ HÀNH TRÌNH' : 'JOURNAL & JOURNEY',
                          style: AppText.sans(
                            size: 11,
                            color: AppColors.gold,
                            letterSpacing: 1.2,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          vi ? 'Nhật ký năng lượng' : 'Energy Journal',
                          style: AppText.serif(size: 26, color: AppColors.text),
                        ),
                        Text(
                          vi
                              ? 'Chạm vào từng ngày để mở nhật ký & điểm năng lượng hôm đó'
                              : 'Tap any day frame to open its energy score & journal notes',
                          style: AppText.sans(
                              size: 13.5, color: AppColors.muted, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  if (onStartCheckIn != null) ...[
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                      ),
                      onPressed: onStartCheckIn,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(
                        vi ? 'Ghi nhận' : 'Check in',
                        style: AppText.sans(
                          size: 12,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Duolingo-style score-colored Streak Flame Hero Card + stats
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _streakFlameHeroCard(
                    s: s,
                    streak: streak,
                    totalCheckIns: totalCheckIns,
                    minCheckInsToIgnite: minCheckInsToIgnite,
                    remainingToIgnite: remainingToIgnite,
                    isFlameLit: isFlameLit,
                    scoreForFlame: scoreForFlame,
                    flameLevelName: flameLevelName,
                    palette: flamePalette,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _statTile(
                          icon: Icons.star_rounded,
                          gradient: const [
                            AppColors.lavender2,
                            AppColors.lavender,
                          ],
                          value: '$totalCheckIns',
                          label: s.journeyCheckins,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statTile(
                          icon: isFlameLit
                              ? Icons.local_fire_department_rounded
                              : Icons.bolt_rounded,
                          gradient: isFlameLit
                              ? [flamePalette.midBright, flamePalette.outerDark]
                              : const [Color(0xFFD5CCB9), Color(0xFFB5AA98)],
                          value: isFlameLit && scoreForFlame != null
                              ? '$scoreForFlame'
                              : '${totalCheckIns.clamp(0, minCheckInsToIgnite)}/$minCheckInsToIgnite',
                          label: isFlameLit && flameLevelName != null
                              ? flameLevelName
                              : s.streakIgniteTargetLabel,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.journeyProgress, style: AppText.sans(size: 12, color: AppColors.muted)),
                      Text('${(progress * 100).round()}%',
                          style: AppText.sans(
                              size: 12,
                              weight: FontWeight.w600,
                              color: isFlameLit ? flamePalette.textColor : AppColors.gold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: const Color(0xFFDCCDB8).withOpacity(0.2),
                      valueColor: AlwaysStoppedAnimation(
                        isFlameLit ? flamePalette.outerDark : const Color(0xFFE0A870),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Month calendar grid
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.paper.withOpacity(0.8),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(monthLabel, style: AppText.sans(size: 13, color: AppColors.muted)),
                  const SizedBox(height: 12),
                  Row(
                    children: weekdayHeaders
                        .map((h) => Expanded(
                              child: Center(
                                child: Text(h,
                                    style: AppText.sans(
                                        size: 10, weight: FontWeight.w600, color: AppColors.muted2)),
                              ),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing:
                        MediaQuery.sizeOf(context).width < 380 ? 5 : 8,
                    crossAxisSpacing:
                        MediaQuery.sizeOf(context).width < 380 ? 5 : 8,
                    children: monthDays.map((day) {
                      if (day == null) return const SizedBox.shrink();
                      final level =
                          day.score > 0 ? getLevelForScore(day.score) : null;
                      final aura = level?.auraOuter;
                      final inner = level?.auraInner;
                      final dObj = DateTime(today.year, today.month, day.dayOfMonth);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _showDayJournalPopup(
                          context,
                          app: app,
                          date: dObj,
                          score: day.score,
                          isToday: day.isToday,
                        ),
                        child: Container(
                          // Clean soft interior; ONLY the outer frame radiates the Hawkins energy aura!
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: day.score > 0
                                ? const Color(0xFFFFFBF4)
                                : const Color(0xFFDCCDB8).withOpacity(0.14),
                            border: Border.all(
                              color: day.score > 0
                                  ? aura!
                                  : (day.isToday
                                      ? AppColors.lavender
                                      : const Color(0xFFDCCDB8)
                                          .withOpacity(0.28)),
                              width: day.score > 0
                                  ? (day.isToday ? 2.5 : 2.0)
                                  : (day.isToday ? 2.0 : 1.1),
                            ),
                            boxShadow: day.score > 0
                                ? [
                                    BoxShadow(
                                      color: aura!.withOpacity(0.55),
                                      blurRadius: 10,
                                      spreadRadius: 0.5,
                                    ),
                                    BoxShadow(
                                      color: inner!.withOpacity(0.28),
                                      blurRadius: 16,
                                      spreadRadius: 1.0,
                                    ),
                                  ]
                                : null,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${day.dayOfMonth}',
                                    style: AppText.sans(
                                      size: 11,
                                      weight: FontWeight.w700,
                                      color: day.score > 0
                                          ? AppColors.text
                                          : (day.isToday
                                              ? AppColors.lavender
                                              : AppColors.muted3),
                                    ),
                                  ),
                                  if (day.score > 0)
                                    Text(
                                      '${day.score}',
                                      style: AppText.sans(
                                        size: 8.5,
                                        weight: FontWeight.w700,
                                        color: aura!,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _legend(
                          const [Color(0xFFBBD9A8), AppColors.lavender],
                          vi
                              ? 'Khung tỏa sáng màu năng lượng'
                              : 'Energy-colored glowing frame',
                          false),
                      _legend(null, s.journeyMissed, false),
                      _legend(null, s.journeyToday, true),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Milestones
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.journeyMilestones, style: AppText.sans(size: 13, color: AppColors.muted)),
                  const SizedBox(height: 10),
                  ...milestones.map((m) {
                    final dayNum = m[0] as int;
                    final reached = longestStreak >= dayNum;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: reached
                            ? const Color(0xFFF5EFE0).withOpacity(0.8)
                            : AppColors.paper.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: reached
                              ? const Color(0xFFE0CFA8).withOpacity(0.6)
                              : const Color(0xFFDCCDB8).withOpacity(0.15),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Opacity(
                            opacity: reached ? 1 : 0.3,
                            child: Icon(m[2] as IconData,
                                size: 28,
                                color: reached ? AppColors.gold : AppColors.muted2),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m[1] as String,
                                    style: AppText.sans(
                                        size: 14,
                                        weight: FontWeight.w600,
                                        color: reached ? AppColors.text : AppColors.muted2)),
                                Text('$dayNum ${s.journeyConsecutiveCheckins}',
                                    style: AppText.sans(size: 12, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: reached
                                  ? const Color(0xFFE0CFA8)
                                  : const Color(0xFFDCCDB8).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(reached ? s.journeyDone : 'Day $dayNum',
                                style: AppText.sans(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: reached ? const Color(0xFF7A5A20) : AppColors.muted2)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _streakFlameHeroCard({
    required Strings s,
    required int streak,
    required int totalCheckIns,
    required int minCheckInsToIgnite,
    required int remainingToIgnite,
    required bool isFlameLit,
    required int? scoreForFlame,
    required String? flameLevelName,
    required FlamePalette palette,
  }) {
    final completedSteps = totalCheckIns.clamp(0, minCheckInsToIgnite);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isFlameLit
              ? [
                  AppColors.paper.withOpacity(0.96),
                  palette.chipBg.withOpacity(0.92),
                ]
              : [
                  AppColors.paper.withOpacity(0.92),
                  const Color(0xFFF3ECE0).withOpacity(0.88),
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isFlameLit
              ? palette.chipBorder.withOpacity(0.85)
              : const Color(0xFFDCCDB8).withOpacity(0.45),
          width: 1.5,
        ),
        boxShadow: isFlameLit
            ? [
                BoxShadow(
                  color: palette.auraColor.withOpacity(0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 82,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isFlameLit
                  ? RadialGradient(
                      colors: [
                        palette.auraColor.withOpacity(0.24),
                        palette.auraColor.withOpacity(0.0),
                      ],
                    )
                  : null,
            ),
            child: Center(
              child: StreakFlame(
                score: scoreForFlame,
                isLit: isFlameLit,
                animate: isActive && isFlameLit,
                size: const Size(74, 88),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isFlameLit
                            ? palette.chipBg
                            : const Color(0xFFECE4D7),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isFlameLit
                              ? palette.chipBorder
                              : const Color(0xFFD4C9B6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isFlameLit
                                  ? palette.outerDark
                                  : const Color(0xFFA79D8C),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isFlameLit
                                  ? s.streakIgnitedLabel
                                  : s.streakWaitLabel,
                              style: AppText.sans(
                                size: 11,
                                weight: FontWeight.w600,
                                color: isFlameLit
                                    ? palette.textColor
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isFlameLit &&
                        scoreForFlame != null &&
                        flameLevelName != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: palette.outerDark,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$scoreForFlame · $flameLevelName',
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                            size: 11,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$streak',
                      style: AppText.serif(
                        size: 32,
                        weight: FontWeight.w700,
                        color: isFlameLit
                            ? palette.outerDark
                            : AppColors.muted2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        s.journeyDayStreak,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.sans(
                          size: 14,
                          weight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (isFlameLit &&
                    scoreForFlame != null &&
                    flameLevelName != null)
                  Text(
                    '${s.streakCurrentFlameTitle}: $scoreForFlame · $flameLevelName',
                    style: AppText.sans(
                      size: 12,
                      color: palette.textColor,
                      weight: FontWeight.w500,
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      for (var i = 0; i < minCheckInsToIgnite; i++) ...[
                        Container(
                          width: 22,
                          height: 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: i < completedSteps
                                ? const Color(0xFFE0A870)
                                : const Color(0xFFDCCDB8).withOpacity(0.5),
                          ),
                        ),
                        if (i < minCheckInsToIgnite - 1)
                          const SizedBox(width: 5),
                      ],
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '$completedSteps/$minCheckInsToIgnite',
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                            size: 11,
                            weight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.streakMoreToIgnite(remainingToIgnite),
                    style: AppText.sans(size: 12, color: AppColors.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile({
    required IconData icon,
    required List<Color> gradient,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.serif(size: 24, weight: FontWeight.w600)),
                Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.sans(size: 12, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(List<Color>? gradient, String label, bool todayBorder) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: gradient != null ? LinearGradient(colors: gradient) : null,
            color: gradient == null ? const Color(0xFFDCCDB8).withOpacity(0.2) : null,
            border: todayBorder
                ? Border.all(color: AppColors.lavender, width: 2)
                : (gradient == null
                    ? Border.all(color: const Color(0xFFDCCDB8).withOpacity(0.4))
                    : null),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(size: 11, color: AppColors.muted)),
        ),
      ],
    );
  }
}
