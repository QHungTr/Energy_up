import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/aura_circle.dart';
import '../widgets/avatar_hover_menu.dart';
import '../widgets/gradient_button.dart';
import '../widgets/paper_background.dart';

class TodayScreen extends StatelessWidget {
  final VoidCallback onStartCheckIn;
  final VoidCallback onCloseTheDay;
  final VoidCallback onOpenProfile;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenFriends;
  final void Function(CheckIn)? onEditCheckIn;
  final void Function(String timeOfDay)? onStartMomentCheckIn;

  const TodayScreen({
    super.key,
    required this.onStartCheckIn,
    required this.onCloseTheDay,
    required this.onOpenProfile,
    this.onOpenSettings,
    this.onOpenFriends,
    this.onEditCheckIn,
    this.onStartMomentCheckIn,
  });

  Future<void> _showNeedThreeTicksDialog(
    BuildContext context,
    bool isVi,
    int tickedCount,
  ) async {
    final addMore = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded,
                color: AppColors.gold, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isVi
                    ? 'Cần ít nhất 3 tick để tổng kết ngày'
                    : 'Need at least 3 check-in ticks',
                style: AppText.serif(size: 18, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: Text(
          isVi
              ? 'Bạn hiện đã tick $tickedCount/4 khoảnh khắc hôm nay.\n\nHãy ghi nhận & tick đủ ít nhất 3 buổi (Buổi sáng, Buổi chiều, Buổi tối, Trước khi ngủ) để hệ thống tổng kết năng lượng ngày chính xác nhất.'
              : 'You have ticked $tickedCount/4 moments today.\n\nPlease record at least 3 distinct moments (Morning, Afternoon, Evening, Night) before summarizing your daily energy.',
          style: AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              isVi ? 'Đóng' : 'Close',
              style: AppText.sans(size: 13, color: AppColors.muted),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(
              isVi ? 'Ghi nhận thêm' : 'Add check-in',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lavender,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
    if (addMore == true && context.mounted) {
      onStartCheckIn();
    }
  }

  Future<void> _confirmDiscardAllTodayCheckIns(
    BuildContext context,
    int count,
    bool isVi,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isVi
              ? 'Bỏ toàn bộ ghi nhận trong ngày?'
              : "Discard all today's check-ins?",
          style: AppText.serif(size: 18, weight: FontWeight.w600),
        ),
        content: Text(
          isVi
              ? 'Toàn bộ $count lần ghi nhận hôm nay sẽ được xóa sạch để bạn chọn lại từ đầu.'
              : 'All $count check-ins recorded today will be cleared so you can start today fresh.',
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
              isVi ? 'Bỏ toàn bộ' : 'Discard all',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().clearTodayCheckIns();
    }
  }

  Future<void> _confirmDiscardCheckIn(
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
          isVi ? 'Bỏ ghi nhận năng lượng?' : 'Discard energy check-in?',
          style: AppText.serif(size: 18, weight: FontWeight.w600),
        ),
        content: Text(
          isVi
              ? 'Ghi nhận lúc ${formatTime(checkIn.time)} (${checkIn.score}) sẽ được gỡ bỏ để bạn có thể chọn lại từ đầu.'
              : 'Your ${formatTime(checkIn.time)} (${checkIn.score}) check-in will be removed so you can pick again.',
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
              isVi ? 'Bỏ ghi nhận' : 'Discard',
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

  static const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _monthsVi = ['Th1', 'Th2', 'Th3', 'Th4', 'Th5', 'Th6', 'Th7', 'Th8', 'Th9', 'Th10', 'Th11', 'Th12'];
  static const _daysEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const _daysVi = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];

  String _greeting(Strings s) {
    final h = DateTime.now().hour;
    if (h < 12) return s.greetingMorning;
    if (h < 17) return s.greetingAfternoon;
    if (h < 21) return s.greetingEvening;
    return s.greetingNight;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final isVi = app.lang == Lang.vi;
    final checkIns = app.todayCheckIns;
    final now = DateTime.now();
    final days = isVi ? _daysVi : _daysEn;
    final months = isVi ? _monthsVi : _monthsEn;
    final dow = now.weekday % 7; // DateTime: Mon=1..Sun=7 -> Sun=0
    final dateStr = isVi
        ? '${days[dow]}, ${now.day} ${months[now.month - 1]}'
        : '${days[dow]}, ${months[now.month - 1]} ${now.day}';

    final hasCheckIns = checkIns.isNotEmpty;
    final latest = hasCheckIns ? checkIns.last : null;
    final currentScore = latest?.score ?? 0;
    final dailyEnergy = getDailyEnergy(checkIns);
    final isAbove = currentScore >= 200;
    final rawName = app.user?.name.trim() ?? '';
    final displayName =
        rawName.isNotEmpty ? rawName : (isVi ? 'bạn' : 'friend');
    final tickedMoments = timeOfDayOrder
        .where((slot) => checkIns.any((c) => c.timeOfDay == slot))
        .length;
    final canSummarizeDay = tickedMoments >= 3;

    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final lowFriendsCount = app.friends.where((f) => f.isLowEnergy).length;
    final bellBadge = app.unreadNotificationCount + lowFriendsCount;

    return PaperBackground(
      tint: const Color(0xFFF7ECDB),
      blob: AppColors.tealSoft,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: bottomInset + 24),
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 16 : 24,
                isMobile ? 12 : 16,
                isMobile ? 16 : 24,
                isMobile ? 14 : 16,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dateStr,
                            style: AppText.sans(
                                size: isMobile ? 12.5 : 12,
                                color: AppColors.muted,
                                letterSpacing: 0.7)),
                        const SizedBox(height: 2),
                        Text('${_greeting(s)}, $displayName',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.serif(
                                size: isMobile ? 23 : 25,
                                color: AppColors.text,
                                height: 1.2)),
                        if (hasCheckIns)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(s.greetingSub,
                                style: AppText.sans(
                                    size: isMobile ? 13.5 : 13,
                                    color: AppColors.muted)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Notification Center Bell (greetings + low-energy friend alerts)
                  GestureDetector(
                    onTap: () => _openNotificationSheet(context, app, isVi),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.88),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.lavender.withOpacity(0.24),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.lavender.withOpacity(0.10),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            bellBadge > 0
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                            size: 20,
                            color: bellBadge > 0
                                ? AppColors.pink
                                : AppColors.textSoft,
                          ),
                          if (bellBadge > 0)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: AppColors.pink,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AvatarHoverMenu(
                    onOpenProfile: onOpenProfile,
                    onOpenSettings: onOpenSettings,
                    size: 42,
                    energyScore: hasCheckIns
                        ? (dailyEnergy > 0 ? dailyEnergy : currentScore)
                        : null,
                    showAuraFrame: app.showAuraFrame,
                  ),
                ],
              ),
            ),
            if (app.isDailyReminderDue)
              _reminderBanner(
                icon: Icons.notifications_active_outlined,
                color: AppColors.lavender,
                title: isVi
                    ? 'Lời nhắc ${app.formattedDailyReminderTime}'
                    : '${app.formattedDailyReminderTime} Reminder',
                body: isVi
                    ? 'Hôm nay năng lượng bên trong bạn thế nào? Dành 30 giây ghi nhận nhé.'
                    : 'How is your inner energy today? Take 30 seconds to check in.',
                actionLabel: isVi ? 'Ghi nhận' : 'Check in',
                onAction: onStartCheckIn,
                onDismiss: app.dismissDailyReminderBanner,
              )
            else if (app.isEveningReflectionDue && canSummarizeDay)
              _reminderBanner(
                icon: Icons.nightlight_round,
                color: AppColors.lavender2,
                title: isVi
                    ? 'Chiêm nghiệm ${app.formattedEveningReflectionTime}'
                    : '${app.formattedEveningReflectionTime} Reflection',
                body: isVi
                    ? 'Đến giờ khép lại ngày với vài dòng chiêm nghiệm nhẹ nhàng.'
                    : 'Time to close your day with a gentle reflection.',
                actionLabel: isVi ? 'Kết thúc ngày' : 'Close day',
                onAction: onCloseTheDay,
                onDismiss: app.dismissEveningReminderBanner,
              ),
            if (!hasCheckIns)
              _emptyState(context, s)
            else
              ..._content(context, s, isVi, checkIns, currentScore, dailyEnergy,
                  isAbove, latest!, tickedMoments, canSummarizeDay),
            _gentleMoments(context, s, isVi, checkIns, tickedMoments),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, Strings s) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.85),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: AppColors.lavender.withOpacity(0.12), blurRadius: 32),
        ],
      ),
      child: Column(
        children: [
          const AuraCircle(score: 0, size: AuraSize.lg),
          const SizedBox(height: 20),
          Text(s.todayEmptyTitle,
              textAlign: TextAlign.center,
              style: AppText.serif(size: 18, color: AppColors.text)),
          const SizedBox(height: 6),
          Text(s.todayEmptyBody,
              textAlign: TextAlign.center,
              style: AppText.sans(size: 14, color: AppColors.muted, height: 1.6)),
          const SizedBox(height: 20),
          GradientButton(
            colors: const [AppColors.lavender, AppColors.lavenderLight],
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
            radius: 16,
            onTap: onStartCheckIn,
            shadow: [
              BoxShadow(
                  color: AppColors.lavender.withOpacity(0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 6)),
            ],
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add, size: 18),
                  const SizedBox(width: 8),
                  Text(s.todayCheckInNow,
                      style: AppText.sans(
                          size: 15, weight: FontWeight.w500, color: Colors.white)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(
      BuildContext context,
      Strings s,
      bool isVi,
      List<CheckIn> checkIns,
      int currentScore,
      int dailyEnergy,
      bool isAbove,
      CheckIn latest,
      int tickedMoments,
      bool canSummarizeDay) {
    final currentLevel = getLevelForScore(currentScore);
    final scores = checkIns.map((c) => c.score).toList();
    final lowest = scores.reduce((a, b) => a < b ? a : b);
    final highest = scores.reduce((a, b) => a > b ? a : b);
    final sorted = [...checkIns]..sort((a, b) =>
        timeOfDayOrder.indexOf(a.timeOfDay) - timeOfDayOrder.indexOf(b.timeOfDay));

    return [
      // Current energy card
      Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.paper.withOpacity(0.88),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: AppColors.lavender.withOpacity(0.12), blurRadius: 32),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.todayCurrentEnergy.toUpperCase(),
                style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 1.1)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AuraCircle(score: currentScore, size: AuraSize.md),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          Text('$currentScore',
                              style: AppText.serif(
                                  size: 36, weight: FontWeight.w600, color: AppColors.text)),
                          Text('— ${s.levelName(currentLevel.name)}',
                              style: AppText.sans(size: 16, color: AppColors.muted)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('${s.todayCheckedInAt} ${formatTime(latest.time)}',
                          style: AppText.sans(size: 13, color: AppColors.muted)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isAbove
                              ? AppColors.tealSoft.withOpacity(0.2)
                              : AppColors.lavender2.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: isAbove
                                  ? AppColors.tealSoft.withOpacity(0.5)
                                  : AppColors.lavender2.withOpacity(0.4)),
                        ),
                        child: Text(
                          isAbove ? s.todayAboveThreshold : s.todayBelowThreshold,
                          style: AppText.sans(
                              size: 11,
                              weight: FontWeight.w500,
                              color: isAbove ? AppColors.aboveText : AppColors.belowText),
                        ),
                      ),
                      if (!isAbove)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(s.todayMomentForCare,
                              style: AppText.sans(
                                  size: 12, color: AppColors.lavender, height: 1.5)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    '${checkIns.length} ${checkIns.length == 1 ? s.todayOneCheckInToday : s.todayCheckInsToday}',
                    style: AppText.sans(size: 12, color: AppColors.muted2),
                  ),
                  if (checkIns.length > 1)
                    Text(
                      '${s.todayLowest}: $lowest · ${s.todayHighest}: $highest · ${s.todayCurrent}: $currentScore',
                      style: AppText.sans(size: 12, color: AppColors.muted2),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GradientButton(
                    colors: const [AppColors.lavender, AppColors.lavenderLight],
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    radius: 16,
                    onTap: onStartCheckIn,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add, size: 16),
                          const SizedBox(width: 6),
                          Text(s.todayCheckInAgain,
                              style: AppText.sans(
                                  size: 14, weight: FontWeight.w500, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GestureDetector(
                    onTap: canSummarizeDay
                        ? onCloseTheDay
                        : () => _showNeedThreeTicksDialog(
                            context, isVi, tickedMoments),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: canSummarizeDay
                            ? AppColors.lavender2.withOpacity(0.24)
                            : AppColors.muted3.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: canSummarizeDay
                                ? AppColors.lavender2.withOpacity(0.5)
                                : AppColors.muted3.withOpacity(0.4),
                            width: 1.5),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              canSummarizeDay
                                  ? Icons.nightlight_round
                                  : Icons.lock_outline_rounded,
                              size: 16,
                              color: canSummarizeDay
                                  ? AppColors.belowText
                                  : AppColors.muted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              canSummarizeDay
                                  ? s.todayCloseTheDay
                                  : '${s.todayCloseTheDay} ($tickedMoments/3)',
                              style: AppText.sans(
                                size: 13,
                                weight: FontWeight.w500,
                                color: canSummarizeDay
                                    ? AppColors.belowText
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (onEditCheckIn != null)
                    TextButton.icon(
                      onPressed: () => onEditCheckIn!(latest),
                      icon: const Icon(Icons.refresh_rounded,
                          size: 15, color: AppColors.gold),
                      label: Text(
                        isVi ? 'Chọn lại / Đổi' : 'Re-pick / Edit',
                        style: AppText.sans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: AppColors.gold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => _confirmDiscardAllTodayCheckIns(
                        context, checkIns.length, isVi),
                    icon: const Icon(Icons.delete_outline_rounded,
                        size: 15, color: AppColors.pink),
                    label: Text(
                      isVi ? 'Bỏ ghi nhận' : 'Discard today',
                      style: AppText.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: AppColors.pink,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      // Energy path timeline
      if (checkIns.length > 1)
        Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.paper.withOpacity(0.8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.todayEnergyPath.toUpperCase(),
                  style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 1.1)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < sorted.length; i++) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppIcons.emotion(sorted[i].emotion),
                            size: 14,
                            color: getLevelForScore(sorted[i].score).auraInner),
                        const SizedBox(width: 4),
                        Text(
                          s.levelName(getLevelForScore(sorted[i].score).name),
                          style: AppText.sans(
                              size: 13,
                              weight: FontWeight.w500,
                              color: getLevelForScore(sorted[i].score).auraInner),
                        ),
                      ],
                    ),
                    if (i < sorted.length - 1)
                      const Icon(Icons.arrow_forward, size: 12, color: AppColors.muted3),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < sorted.length; i++)
                _timelineRow(
                    context, s, isVi, sorted[i], i == sorted.length - 1),
            ],
          ),
        ),

      // Daily energy — unlocked once at least 3 distinct moments are ticked today
      if (canSummarizeDay)
        Builder(builder: (_) {
          final dailyLevel = getLevelForScore(dailyEnergy);
          return Container(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [dailyLevel.auraOuter.withOpacity(0.09), AppColors.paper.withOpacity(0.9)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: dailyLevel.auraOuter.withOpacity(0.19)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(s.todayDailyEnergy.toUpperCase(),
                        style: AppText.sans(size: 11, color: AppColors.muted, letterSpacing: 1.1)),
                    const Spacer(),
                    Text('$tickedMoments/4 ✓',
                        style: AppText.sans(
                            size: 11, weight: FontWeight.w600, color: AppColors.aboveText)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('$dailyEnergy',
                        style: AppText.serif(size: 30, weight: FontWeight.w600, color: AppColors.text)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('— ${s.levelName(dailyLevel.name)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(size: 15, color: AppColors.muted)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(s.todayDailyEnergySub(checkIns.length),
                    style: AppText.sans(size: 12, color: AppColors.lavender)),
                const SizedBox(height: 3),
                Text(s.todayDailyEnergyNote,
                    style: AppText.sans(size: 12, color: AppColors.muted2, height: 1.5)),
              ],
            ),
          );
        })
      else
        Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.paper.withOpacity(0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold.withOpacity(0.24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.hourglass_bottom_rounded,
                      size: 15, color: AppColors.gold),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.todayDailyEnergy.toUpperCase(),
                      style: AppText.sans(
                          size: 11,
                          weight: FontWeight.w600,
                          color: AppColors.gold,
                          letterSpacing: 1.1),
                    ),
                  ),
                  Text(
                    isVi ? '$tickedMoments/3 tick' : '$tickedMoments/3 ticks',
                    style: AppText.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: AppColors.gold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (tickedMoments / 3).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.muted3.withOpacity(0.25),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.gold),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVi
                    ? 'Cần tick đủ ít nhất 3 khoảnh khắc trong ngày (Buổi sáng, Buổi chiều, Buổi tối, Trước khi ngủ) để mở khóa tổng kết năng lượng ngày. Còn thiếu ${3 - tickedMoments} tick nữa.'
                    : 'Tick at least 3 distinct moments today (Morning, Afternoon, Evening, Night) to unlock your Daily Energy summary (${3 - tickedMoments} more needed).',
                style: AppText.sans(
                    size: 12.2, color: AppColors.textSoft, height: 1.5),
              ),
            ],
          ),
        ),

      // Insight
      Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            AppColors.tealSoft.withOpacity(0.15),
            AppColors.lavender2.withOpacity(0.15),
          ]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.tealSoft.withOpacity(0.25), width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.auto_awesome_rounded,
                  size: 19, color: AppColors.lavender),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.todayInsightTitle,
                      style: AppText.sans(size: 13, weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    canSummarizeDay
                        ? s.todayInsightShifted
                        : isAbove
                            ? s.todayInsightAbove
                            : s.todayInsightBelow,
                    style: AppText.sans(size: 13, color: AppColors.textSoft, height: 1.7),
                  ),
                  if (canSummarizeDay)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: GestureDetector(
                        onTap: onCloseTheDay,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(s.todayReflectNow,
                                  style: AppText.sans(
                                      size: 13,
                                      weight: FontWeight.w500,
                                      color: AppColors.lavender)),
                            ),
                            const Icon(Icons.chevron_right, size: 14, color: AppColors.lavender),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _timelineRow(BuildContext context, Strings s, bool isVi, CheckIn c,
      bool isLast) {
    final lv = getLevelForScore(c.score);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: lv.auraOuter.withOpacity(0.25),
                  shape: BoxShape.circle,
                  border: Border.all(color: lv.auraOuter, width: 1.5),
                ),
                child: Center(child: Icon(AppIcons.emotion(c.emotion), size: 12, color: lv.auraInner)),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.only(top: 2),
                    color: AppColors.lavender.withOpacity(0.15),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(s.tod(c.timeOfDay),
                          style: AppText.sans(
                              size: 12, weight: FontWeight.w600, color: AppColors.lavender)),
                      const SizedBox(width: 8),
                      Text(formatTime(c.time),
                          style: AppText.sans(size: 11, color: AppColors.muted3)),
                      const Spacer(),
                      if (onEditCheckIn != null)
                        InkWell(
                          onTap: () => onEditCheckIn!(c),
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.edit_outlined,
                                size: 14, color: AppColors.muted),
                          ),
                        ),
                      InkWell(
                        onTap: () => _confirmDiscardCheckIn(context, c, isVi),
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.delete_outline_rounded,
                              size: 14, color: AppColors.pink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text('${c.score}',
                          style: AppText.serif(size: 16, weight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('— ${s.levelName(lv.name)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.sans(size: 13, color: AppColors.muted)),
                      ),
                    ],
                  ),
                  if (c.reflection.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '"${c.reflection.length > 60 ? '${c.reflection.substring(0, 60)}…' : c.reflection}"',
                        style: AppText.sans(
                            size: 12,
                            color: AppColors.muted,
                            height: 1.5,
                            style: FontStyle.italic),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gentleMoments(
    BuildContext context,
    Strings s,
    bool isVi,
    List<CheckIn> checkIns,
    int tickedMoments,
  ) {
    final moments = [
      ('Morning', s.tod('Morning'), Icons.wb_twilight_rounded, AppColors.gold, s.todayMorningQ),
      ('Afternoon', s.tod('Afternoon'), Icons.wb_sunny_rounded, AppColors.lavender, s.todayAfternoonQ),
      ('Evening', s.tod('Evening'), Icons.nights_stay_rounded, AppColors.pink, s.todayEveningQ),
      ('Night', s.todayBeforeSleep, Icons.auto_awesome_rounded, AppColors.teal, s.todayNightQ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.todayGentleMoments,
                    style: AppText.sans(size: 13, color: AppColors.muted)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (tickedMoments >= 3
                          ? AppColors.tealSoft
                          : AppColors.goldLight)
                      .withOpacity(0.24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isVi
                      ? '$tickedMoments/4 đã tick · Cần ≥ 3'
                      : '$tickedMoments/4 ticked · Need ≥ 3',
                  style: AppText.sans(
                    size: 10.8,
                    weight: FontWeight.w600,
                    color: tickedMoments >= 3
                        ? AppColors.aboveText
                        : AppColors.gold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio:
                MediaQuery.sizeOf(context).width < 430 ? 1.65 : 2.2,
            children: moments.map((m) {
              final done = checkIns.any((c) => c.timeOfDay == m.$1);
              return GestureDetector(
                onTap: onStartMomentCheckIn != null
                    ? () => onStartMomentCheckIn!(m.$1)
                    : onStartCheckIn,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: done
                        ? AppColors.tealSoft.withOpacity(0.15)
                        : AppColors.paper.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: done
                          ? AppColors.tealSoft.withOpacity(0.4)
                          : AppColors.lavender.withOpacity(0.1),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        done ? Icons.check_circle_rounded : m.$3,
                        size: 20,
                        color: done ? AppColors.aboveText : m.$4,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(m.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.sans(
                                    size: 13,
                                    weight: FontWeight.w600,
                                    color: done ? AppColors.aboveText : AppColors.text)),
                            Flexible(
                              child: Text(m.$5,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.sans(
                                      size: 11, color: AppColors.muted, height: 1.4)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _reminderBanner({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
    required String actionLabel,
    required VoidCallback onAction,
    required VoidCallback onDismiss,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppText.sans(
                        size: 12.5, weight: FontWeight.w700, color: AppColors.text)),
                const SizedBox(height: 2),
                Text(body,
                    style: AppText.sans(
                        size: 11.5, color: AppColors.textSoft, height: 1.4)),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
            ),
            child: Text(actionLabel,
                style: AppText.sans(
                    size: 12, weight: FontWeight.w700, color: color)),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.muted),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }

  Future<void> _openNotificationSheet(
    BuildContext context,
    AppState app,
    bool isVi,
  ) async {
    app.markAllNotificationsRead();
    final lowFriends = app.friends.where((f) => f.isLowEnergy).toList();
    final perm = app.browserNotificationPermission;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        final items = app.notifications;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.muted.withOpacity(0.28),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_rounded,
                          size: 20, color: AppColors.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isVi ? 'Thông báo & Nhắc nhở' : 'Notifications',
                          style: AppText.serif(
                              size: 20,
                              weight: FontWeight.w700,
                              color: AppColors.text),
                        ),
                      ),
                      if (onOpenSettings != null)
                        TextButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onOpenSettings!();
                          },
                          child: Text(
                            isVi ? 'Cài đặt' : 'Settings',
                            style: AppText.sans(
                                size: 12.5,
                                weight: FontWeight.w700,
                                color: AppColors.lavender),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (perm != 'granted')
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.teal.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: AppColors.teal.withOpacity(0.32)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.phonelink_ring_rounded,
                              size: 20, color: AppColors.teal),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isVi
                                  ? 'Bật thông báo trên điện thoại & máy tính để nhận lời chào nhắc ghi nhận và báo khi bạn bè tụt năng lượng.'
                                  : 'Enable mobile & desktop notifications for check-in greetings and low-energy friend alerts.',
                              style: AppText.sans(
                                  size: 12,
                                  color: AppColors.textSoft,
                                  height: 1.38),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.teal,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () async {
                              await app.requestDeviceNotificationPermission();
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            },
                            child: Text(
                              isVi ? 'Bật' : 'Enable',
                              style: AppText.sans(
                                  size: 12,
                                  weight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (lowFriends.isNotEmpty) ...[
                    Text(
                      isVi
                          ? 'BẠN BÈ CẦN AN ỦI HÔM NAY'
                          : 'FRIENDS NEEDING COMFORT TODAY',
                      style: AppText.sans(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: AppColors.pink,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...lowFriends.map(
                      (f) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.pink.withOpacity(0.09),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.pink.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.volunteer_activism_rounded,
                                size: 20, color: AppColors.pink),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isVi
                                        ? '${f.callName} đang có năng lượng thấp (${f.displayScore})'
                                        : '${f.callName} has low energy (${f.displayScore})',
                                    style: AppText.sans(
                                        size: 13,
                                        weight: FontWeight.w700,
                                        color: AppColors.text),
                                  ),
                                  Text(
                                    isVi
                                        ? 'Ghé gửi một câu an ủi, cổ vũ cho bạn ấy nhé!'
                                        : 'Send a warm comforting note to lift them up!',
                                    style: AppText.sans(
                                        size: 11.5, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.pink,
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                onOpenFriends?.call();
                              },
                              child: Text(
                                isVi ? 'An ủi' : 'Comfort',
                                style: AppText.sans(
                                    size: 12,
                                    weight: FontWeight.w700,
                                    color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Flexible(
                    child: items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    isVi
                                        ? 'Hôm nay bạn cảm thấy thế nào? Chạm nút bên dưới để ghi nhận trạng thái ngay nhé!'
                                        : 'How are you feeling today? Tap below to check in anytime!',
                                    textAlign: TextAlign.center,
                                    style: AppText.sans(
                                        size: 13,
                                        color: AppColors.muted,
                                        height: 1.45),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.lavender),
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      onStartCheckIn();
                                    },
                                    icon: const Icon(Icons.add_rounded,
                                        size: 18),
                                    label: Text(
                                      isVi ? 'Ghi nhận ngay' : 'Check in now',
                                      style: AppText.sans(
                                          size: 13,
                                          weight: FontWeight.w700,
                                          color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final n = items[i];
                              final color = n.isFriendLowEnergy
                                  ? AppColors.pink
                                  : AppColors.teal;
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  if (n.isFriendLowEnergy) {
                                    onOpenFriends?.call();
                                  } else {
                                    onStartCheckIn();
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: color.withOpacity(0.24)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        n.isFriendLowEnergy
                                            ? Icons.favorite_rounded
                                            : Icons.wb_sunny_rounded,
                                        size: 18,
                                        color: color,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(n.title,
                                                style: AppText.sans(
                                                    size: 12.8,
                                                    weight: FontWeight.w700,
                                                    color: AppColors.text)),
                                            const SizedBox(height: 2),
                                            Text(n.body,
                                                style: AppText.sans(
                                                    size: 11.8,
                                                    color: AppColors.textSoft,
                                                    height: 1.38)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
