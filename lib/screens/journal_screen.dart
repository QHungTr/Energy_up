import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/energy_slider.dart';
import '../widgets/gradient_button.dart';
import '../widgets/lang_toggle.dart';
import '../widgets/paper_background.dart';
import 'check_in_flow.dart';

class JournalScreen extends StatelessWidget {
  final VoidCallback? onStartCheckIn;
  final void Function(CheckIn)? onEditCheckIn;

  const JournalScreen({
    super.key,
    this.onStartCheckIn,
    this.onEditCheckIn,
  });

  static const _monthsEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _monthsVi = [
    'Th1', 'Th2', 'Th3', 'Th4', 'Th5', 'Th6',
    'Th7', 'Th8', 'Th9', 'Th10', 'Th11', 'Th12',
  ];
  static const _daysEn = [
    'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
  ];
  static const _daysVi = [
    'Chủ nhật', 'Thứ hai', 'Thứ ba', 'Thứ tư', 'Thứ năm', 'Thứ sáu', 'Thứ bảy',
  ];

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  void _openCheckIn(BuildContext context, {CheckIn? edit}) {
    if (edit != null && onEditCheckIn != null) {
      onEditCheckIn!(edit);
      return;
    }
    if (edit == null && onStartCheckIn != null) {
      onStartCheckIn!();
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CheckInFlow(initialCheckIn: edit),
    ));
  }

  Future<void> _showQuickEditCheckInDialog(
    BuildContext context,
    CheckIn checkIn,
    bool isVi,
  ) async {
    final s = context.read<AppState>().s;
    final res = await showModalBottomSheet<({String action, int score, String note})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QuickEditCheckInSheet(
        checkIn: checkIn,
        s: s,
        isVi: isVi,
      ),
    );
    if (res == null || !context.mounted) return;
    if (res.action == 'full_flow') {
      _openCheckIn(context, edit: checkIn);
      return;
    }
    if (res.action == 'save') {
      final updated = CheckIn(
        id: checkIn.id,
        date: checkIn.date,
        time: checkIn.time,
        timeOfDay: checkIn.timeOfDay,
        emotion: checkIn.emotion,
        emotionEmoji: checkIn.emotionEmoji,
        score: res.score,
        triggers: checkIn.triggers,
        reflection: res.note.trim(),
      );
      await context.read<AppState>().updateCheckIn(updated);
    }
  }

  Future<void> _confirmDeleteCheckIn(
    BuildContext context,
    CheckIn checkIn,
    bool isVi,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isVi ? 'Xóa ghi nhận nhật ký?' : 'Delete journal check-in?',
          style: AppText.serif(size: 18, weight: FontWeight.w600),
        ),
        content: Text(
          isVi
              ? 'Ghi nhận lúc ${formatTime(checkIn.time)} (${checkIn.score}) sẽ bị xóa khỏi nhật ký và tài khoản của bạn.'
              : 'The ${formatTime(checkIn.time)} (${checkIn.score}) entry will be permanently removed.',
          style: AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              isVi ? 'Giữ lại' : 'Keep',
              style: AppText.sans(size: 13, color: AppColors.muted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isVi ? 'Xóa' : 'Delete',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().deleteCheckIn(checkIn.id);
    }
  }

  Future<void> _editDailyReflectionDialog(
    BuildContext context,
    String date,
    String currentText,
    bool isVi,
  ) async {
    final savedText = await showDialog<String>(
      context: context,
      builder: (_) => _DailyReflectionDialog(
        currentText: currentText,
        isVi: isVi,
      ),
    );
    if (savedText == null || !context.mounted) return;
    final trimmed = savedText.trim();
    if (trimmed.isEmpty) {
      await context.read<AppState>().deleteDailyReflection(date: date);
    } else {
      await context.read<AppState>().saveDailyReflection(trimmed, date: date);
    }
  }

  Future<void> _confirmDeleteDailyReflection(
    BuildContext context,
    String date,
    bool isVi,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isVi ? 'Xóa nhật ký cuối ngày?' : 'Delete daily journal note?',
          style: AppText.serif(size: 18, weight: FontWeight.w600),
        ),
        content: Text(
          isVi
              ? 'Ghi chú tổng kết ngày $date sẽ bị xóa.'
              : 'The daily reflection note for $date will be deleted.',
          style: AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              isVi ? 'Giữ lại' : 'Keep',
              style: AppText.sans(size: 13, color: AppColors.muted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isVi ? 'Xóa' : 'Delete',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().deleteDailyReflection(date: date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final isVi = app.lang == Lang.vi;
    final todayDate = _todayKey();
    final todayCheckIns = app.checkInsOn(todayDate);

    // Group real user check-ins across all dates
    final realByDate = <String, List<CheckIn>>{};
    for (final c in app.checkIns) {
      realByDate.putIfAbsent(c.date, () => []).add(c);
    }
    for (final date in app.dailyReflections.keys) {
      realByDate.putIfAbsent(date, () => []);
    }

    final realDates = realByDate.keys.toList()..sort((a, b) => b.compareTo(a));

    // Keep sample history below user data when there are no real past dates yet
    final sampleByDate = <String, List<CheckIn>>{};
    for (final c in mockHistoryCheckIns) {
      if (!realByDate.containsKey(c.date) && c.date != todayDate) {
        sampleByDate.putIfAbsent(c.date, () => []).add(c);
      }
    }
    final sampleDates = sampleByDate.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    String dateLabel(String date) {
      if (date == todayDate) return s.jsToday;
      final d = DateTime.parse('${date}T12:00:00');
      final yest = DateTime.now().subtract(const Duration(days: 1));
      final yKey =
          '${yest.year.toString().padLeft(4, '0')}-${yest.month.toString().padLeft(2, '0')}-${yest.day.toString().padLeft(2, '0')}';
      if (date == yKey) return s.jsYesterday;
      final days = isVi ? _daysVi : _daysEn;
      final months = isVi ? _monthsVi : _monthsEn;
      final dow = d.weekday % 7;
      return isVi
          ? '${days[dow]}, ${d.day} ${months[d.month - 1]}'
          : '${days[dow]}, ${months[d.month - 1]} ${d.day}';
    }

    return Material(
      type: MaterialType.transparency,
      child: PaperBackground(
      tint: const Color(0xFFFEF0E6),
      blob: AppColors.goldLight,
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
                        Text(s.jsLabel.toUpperCase(),
                            style: AppText.sans(
                                size: 11,
                                color: AppColors.gold,
                                letterSpacing: 1.2)),
                        Text(s.jsTitle,
                            style: AppText.serif(size: 26, color: AppColors.text)),
                        Text(s.jsSub,
                            style:
                                AppText.sans(size: 14, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const LangToggle(),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () => _openCheckIn(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.lavender.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.lavender.withOpacity(0.32),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add_rounded,
                                  size: 14, color: AppColors.lavender),
                              const SizedBox(width: 3),
                              Text(
                                isVi ? 'Ghi nhận' : 'Check in',
                                style: AppText.sans(
                                  size: 11.2,
                                  weight: FontWeight.w600,
                                  color: AppColors.lavender,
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

            // Prompt with direct link to Energy Check-In whenever Today has none yet
            if (todayCheckIns.isEmpty)
              _emptyTodayCtaCard(
                context,
                s,
                isVi,
                todayDate,
                app.dailyReflections[todayDate] ?? '',
              ),

            for (final date in realDates)
              _daySection(
                context,
                s,
                isVi,
                date: date,
                label: dateLabel(date),
                dayCheckIns: realByDate[date] ?? const [],
                dailyReflection: app.dailyReflections[date] ?? '',
                isUserOwned: true,
              ),

            if (sampleDates.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Row(
                  children: [
                    Icon(Icons.auto_stories_outlined,
                        size: 14, color: AppColors.muted2),
                    const SizedBox(width: 6),
                    Text(
                      isVi ? 'Dữ liệu mẫu tham khảo' : 'Sample journal entries',
                      style: AppText.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: AppColors.muted2,
                      ),
                    ),
                  ],
                ),
              ),
              for (final date in sampleDates)
                _daySection(
                  context,
                  s,
                  isVi,
                  date: date,
                  label: dateLabel(date),
                  dayCheckIns: sampleByDate[date] ?? const [],
                  dailyReflection: '',
                  isUserOwned: false,
                ),
            ],
          ],
        ),
      ),
    ),
    );
  }

  Widget _emptyTodayCtaCard(
    BuildContext context,
    Strings s,
    bool isVi,
    String todayDate,
    String todayReflection,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.lavender.withOpacity(0.28),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.lavender.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.wb_sunny_outlined,
                  size: 20,
                  color: AppColors.lavender,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVi
                          ? 'Hôm nay chưa có ghi nhận năng lượng'
                          : 'No energy check-in yet today',
                      style: AppText.serif(size: 16.5, color: AppColors.text),
                    ),
                    Text(
                      isVi
                          ? 'Hãy bắt đầu ghi nhận năng lượng để lưu lại cảm xúc và nhật ký của ngày hôm nay.'
                          : 'Record an energy check-in to start building today’s journal.',
                      style: AppText.sans(
                          size: 12.5, color: AppColors.muted, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GradientButton(
            colors: const [AppColors.lavender, AppColors.lavenderLight],
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 18),
            radius: 15,
            onTap: () => _openCheckIn(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_circle_outline_rounded, size: 17),
                  const SizedBox(width: 8),
                  Text(
                    isVi
                        ? 'Đi tới ghi nhận năng lượng'
                        : 'Go to Energy Check-in',
                    style: AppText.sans(
                      size: 13.5,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ),
          if (todayReflection.isEmpty) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: () =>
                    _editDailyReflectionDialog(context, todayDate, '', isVi),
                icon: const Icon(Icons.edit_note_rounded,
                    size: 16, color: AppColors.gold),
                label: Text(
                  isVi ? 'Hoặc viết nhanh nhật ký hôm nay' : 'Or write a quick daily note',
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _daySection(
    BuildContext context,
    Strings s,
    bool isVi, {
    required String date,
    required String label,
    required List<CheckIn> dayCheckIns,
    required String dailyReflection,
    required bool isUserOwned,
  }) {
    if (dayCheckIns.isEmpty && dailyReflection.isEmpty) {
      return const SizedBox.shrink();
    }
    final sorted = [...dayCheckIns]..sort((a, b) => a.time.compareTo(b.time));
    final dailyEnergy = sorted.isEmpty ? 0 : getDailyEnergy(sorted);
    final isAbove = dailyEnergy >= 200;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    style: AppText.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: AppColors.muted)),
              ),
              if (sorted.isNotEmpty) ...[
                Text(s.jsCheckInsCount(sorted.length),
                    style: AppText.sans(size: 12, color: AppColors.muted2)),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isAbove
                        ? const Color(0xFFEAEFD8)
                        : const Color(0xFFF7ECDB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${s.jsDaily} $dailyEnergy',
                      style: AppText.sans(
                          size: 11,
                          weight: FontWeight.w600,
                          color: isAbove
                              ? AppColors.aboveText
                              : AppColors.belowText)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          ...sorted.map((c) => _checkInCard(context, s, isVi, c, isUserOwned)),
          if (dailyReflection.isNotEmpty)
            _dailyReflectionCard(context, date, dailyReflection, isVi)
          else if (isUserOwned)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    _editDailyReflectionDialog(context, date, '', isVi),
                icon: const Icon(Icons.edit_note_rounded,
                    size: 16, color: AppColors.gold),
                label: Text(
                  isVi ? '+ Thêm nhật ký cuối ngày' : '+ Add daily journal note',
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.gold,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dailyReflectionCard(
    BuildContext context,
    String date,
    String text,
    bool isVi,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.nightlight_round,
                  size: 15, color: AppColors.gold),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isVi ? 'Nhật ký cuối ngày' : 'Daily Journal Note',
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.gold,
                  ),
                ),
              ),
              InkWell(
                onTap: () =>
                    _editDailyReflectionDialog(context, date, text, isVi),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.edit_outlined,
                          size: 14, color: AppColors.lavender),
                      const SizedBox(width: 3),
                      Text(
                        isVi ? 'Sửa' : 'Edit',
                        style: AppText.sans(
                          size: 11.5,
                          weight: FontWeight.w600,
                          color: AppColors.lavender,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => _confirmDeleteDailyReflection(context, date, isVi),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.delete_outline_rounded,
                          size: 14, color: AppColors.pink),
                      const SizedBox(width: 3),
                      Text(
                        isVi ? 'Xóa' : 'Delete',
                        style: AppText.sans(
                          size: 11.5,
                          weight: FontWeight.w600,
                          color: AppColors.pink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: AppText.sans(
              size: 13.8,
              height: 1.6,
              color: AppColors.textSoft,
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkInCard(
    BuildContext context,
    Strings s,
    bool isVi,
    CheckIn c,
    bool isUserOwned,
  ) {
    final level = getLevelForScore(c.score);
    final isAbove = c.score >= 200;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border(left: BorderSide(color: level.auraOuter, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52, maxWidth: 66),
                child: Text(s.tod(c.timeOfDay),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: AppColors.lavender)),
              ),
              const SizedBox(width: 4),
              Text(formatTime(c.time),
                  style: AppText.sans(size: 11, color: AppColors.muted3)),
              const Spacer(),
              Icon(AppIcons.emotion(c.emotion),
                  size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    level.auraOuter.withOpacity(0.44),
                    level.auraInner.withOpacity(0.44),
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
              const SizedBox(width: 6),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isAbove
                        ? const Color(0xFFEAEFD8)
                        : const Color(0xFFF7ECDB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(s.levelName(level.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.sans(
                          size: 11,
                          weight: FontWeight.w600,
                          color: isAbove
                              ? AppColors.aboveText
                              : AppColors.belowText)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(s.emotionLabel(c.emotion),
                  style: AppText.sans(size: 14, weight: FontWeight.w600)),
              const SizedBox(width: 6),
              const Text('·', style: TextStyle(color: AppColors.muted2)),
              const SizedBox(width: 6),
              Text('${c.score}',
                  style: AppText.serif(
                      size: 16,
                      weight: FontWeight.w600,
                      color: level.auraInner)),
            ],
          ),
          if (c.triggers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: c.triggers
                  .map((tr) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5C4A0).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(s.triggerLabel(tr),
                            style:
                                AppText.sans(size: 11, color: AppColors.gold)),
                      ))
                  .toList(),
            ),
          ],
          if (c.reflection.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('"${c.reflection}"',
                style: AppText.sans(
                    size: 14,
                    color: AppColors.textSoft,
                    height: 1.7,
                    style: FontStyle.italic)),
          ],
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.spa_rounded, size: 14, color: AppColors.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: '${s.jsPracticeLabel} ',
                      style: AppText.sans(size: 12, color: AppColors.muted)),
                  TextSpan(
                      text: s.levelPractice(level.practice),
                      style: AppText.sans(
                          size: 12,
                          weight: FontWeight.w500,
                          color: AppColors.lavender)),
                ])),
              ),
            ],
          ),
          if (isUserOwned) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      _showQuickEditCheckInDialog(context, c, isVi),
                  icon: const Icon(Icons.edit_outlined,
                      size: 14, color: AppColors.lavender),
                  label: Text(
                    isVi ? 'Sửa nhật ký' : 'Edit',
                    style: AppText.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: AppColors.lavender,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  onPressed: () => _confirmDeleteCheckIn(context, c, isVi),
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 14, color: AppColors.pink),
                  label: Text(
                    isVi ? 'Xóa' : 'Delete',
                    style: AppText.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: AppColors.pink,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickEditCheckInSheet extends StatefulWidget {
  final CheckIn checkIn;
  final Strings s;
  final bool isVi;
  const _QuickEditCheckInSheet({
    required this.checkIn,
    required this.s,
    required this.isVi,
  });

  @override
  State<_QuickEditCheckInSheet> createState() => _QuickEditCheckInSheetState();
}

class _QuickEditCheckInSheetState extends State<_QuickEditCheckInSheet> {
  late final TextEditingController _noteCtrl;
  late int _score;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: widget.checkIn.reflection);
    _score = widget.checkIn.score;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final s = widget.s;
    final checkIn = widget.checkIn;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.edit_note_rounded,
                    color: AppColors.lavender, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isVi ? 'Chỉnh sửa nhật ký ghi nhận' : 'Edit Journal Entry',
                    style: AppText.serif(size: 18, weight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            Text(
              '${s.tod(checkIn.timeOfDay)} · ${formatTime(checkIn.time)} · ${s.emotionLabel(checkIn.emotion)}',
              style: AppText.sans(
                size: 12.5,
                weight: FontWeight.w600,
                color: AppColors.lavender,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isVi ? 'Mức năng lượng: $_score' : 'Energy score: $_score',
              style: AppText.sans(
                size: 12.5,
                weight: FontWeight.w600,
                color: AppColors.textSoft,
              ),
            ),
            const SizedBox(height: 6),
            EnergySlider(
              value: _score,
              onChanged: (v) => setState(() => _score = v),
            ),
            const SizedBox(height: 12),
            Text(
              isVi ? 'Nội dung nhật ký' : 'Journal note',
              style: AppText.sans(size: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              maxLines: 4,
              style: AppText.sans(size: 14, color: AppColors.text, height: 1.5),
              decoration: InputDecoration(
                hintText: isVi
                    ? 'Viết lại cảm nhận của bạn lúc đó...'
                    : 'Update your reflection...',
                hintStyle: AppText.sans(size: 13, color: AppColors.muted2),
                filled: true,
                fillColor: AppColors.canvas,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: AppColors.lavender.withOpacity(0.25)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Navigator.of(context)
                  .pop((action: 'full_flow', score: _score, note: _noteCtrl.text)),
              icon: const Icon(Icons.refresh_rounded,
                  size: 15, color: AppColors.gold),
              label: Text(
                isVi
                    ? 'Chọn lại cảm xúc & yếu tố tác động'
                    : 'Re-pick emotion & triggers',
                style: AppText.sans(
                  size: 12,
                  weight: FontWeight.w600,
                  color: AppColors.gold,
                ),
              ),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    isVi ? 'Hủy' : 'Cancel',
                    style: AppText.sans(size: 13, color: AppColors.muted),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => Navigator.of(context)
                      .pop((action: 'save', score: _score, note: _noteCtrl.text)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lavender,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    isVi ? 'Lưu thay đổi' : 'Save changes',
                    style: AppText.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyReflectionDialog extends StatefulWidget {
  final String currentText;
  final bool isVi;
  const _DailyReflectionDialog({
    required this.currentText,
    required this.isVi,
  });

  @override
  State<_DailyReflectionDialog> createState() => _DailyReflectionDialogState();
}

class _DailyReflectionDialogState extends State<_DailyReflectionDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    return AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.currentText.isEmpty
            ? (isVi ? 'Viết nhật ký trong ngày' : 'Write daily journal')
            : (isVi ? 'Chỉnh sửa nhật ký ngày' : 'Edit daily journal'),
        style: AppText.serif(size: 18, weight: FontWeight.w600),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLines: 5,
        style: AppText.sans(size: 14, color: AppColors.text, height: 1.55),
        decoration: InputDecoration(
          hintText: isVi
              ? 'Hôm nay điều gì khiến bạn thấy nhẹ nhõm hoặc muốn lưu giữ?'
              : 'What stood out or felt meaningful today?',
          hintStyle: AppText.sans(size: 13, color: AppColors.muted2),
          filled: true,
          fillColor: AppColors.canvas,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: AppColors.lavender.withOpacity(0.25)),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            isVi ? 'Hủy' : 'Cancel',
            style: AppText.sans(size: 13, color: AppColors.muted),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lavender,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(
            isVi ? 'Lưu nhật ký' : 'Save note',
            style: AppText.sans(
                size: 13, weight: FontWeight.w600, color: Colors.white),
          ),
        ),
      ],
    );
  }
}
