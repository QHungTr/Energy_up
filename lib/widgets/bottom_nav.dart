import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

class BottomNav extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  const BottomNav({super.key, required this.activeIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final pendingFriends = app.incomingFriendRequests.length;
    final tabs = [
      _Tab(s.navToday, Icons.wb_sunny_outlined, AppColors.lavender,
          const Color(0xFFF4E6D2)),
      _Tab(s.navJournal, Icons.menu_book_outlined, AppColors.pink,
          const Color(0xFFFBE8DB)),
      _Tab(s.navEnergy, Icons.trending_up, AppColors.teal,
          const Color(0xFFEAEFD8)),
      _Tab(s.navInsights, Icons.insert_chart_outlined, AppColors.gold,
          const Color(0xFFF5EFE0)),
      _Tab(s.navJourney, Icons.map_outlined, AppColors.lavender2,
          const Color(0xFFF4E6D2)),
      _Tab(s.navHealthAi, Icons.medical_services_outlined, AppColors.teal,
          const Color(0xFFE5F0E7)),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7), badgeCount: pendingFriends),
      _Tab(s.navProfile, Icons.person_outline, AppColors.lavender,
          const Color(0xFFF4E6D2)),
    ];

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final isCompact = width < 430;
    final isVeryNarrow = width < 365;
    final clampedScale =
        media.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.12);

    return MediaQuery(
      data: media.copyWith(textScaler: clampedScale),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          border: Border(
            top: BorderSide(color: AppColors.lavender.withOpacity(0.12)),
          ),
        ),
        padding: EdgeInsets.only(
          top: isCompact ? 6 : 8,
          bottom: (isCompact ? 6 : 8) + media.padding.bottom,
          left: isCompact ? 4 : 8,
          right: isCompact ? 4 : 8,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(
              children: List.generate(tabs.length, (i) {
                final tab = tabs[i];
                final isActive = activeIndex == i;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 1.5 : 3,
                        vertical: isCompact ? 5 : 6,
                      ),
                      decoration: BoxDecoration(
                        color: isActive ? tab.activeBg : Colors.transparent,
                        borderRadius:
                            BorderRadius.circular(isCompact ? 12 : 16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                tab.icon,
                                size: isVeryNarrow ? 17 : (isCompact ? 18 : 20),
                                color: isActive
                                    ? tab.activeColor
                                    : AppColors.muted2,
                              ),
                              if (tab.badgeCount > 0)
                                Positioned(
                                  right: -4,
                                  top: -2,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: AppColors.pink,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            height: 13,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  tab.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  textAlign: TextAlign.center,
                                  style: AppText.sans(
                                    size: isVeryNarrow ? 8.5 : 9.2,
                                    weight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: isActive
                                        ? tab.activeColor
                                        : AppColors.muted2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopNavSidebar extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  final String userLabel;
  final bool isGuest;

  const DesktopNavSidebar({
    super.key,
    required this.activeIndex,
    required this.onTap,
    required this.userLabel,
    required this.isGuest,
  });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
    final pendingFriends = app.incomingFriendRequests.length;
    final todayCheckIns = app.todayCheckIns;
    final todayAvg = getDailyEnergy(todayCheckIns);
    final myScore = todayCheckIns.isNotEmpty
        ? (todayAvg > 0 ? todayAvg : todayCheckIns.last.score)
        : (app.checkIns.isNotEmpty ? app.checkIns.last.score : null);
    final tabs = [
      _Tab(s.navToday, Icons.wb_sunny_outlined, AppColors.lavender,
          const Color(0xFFF4E6D2)),
      _Tab(s.navJournal, Icons.menu_book_outlined, AppColors.pink,
          const Color(0xFFFBE8DB)),
      _Tab(s.navEnergy, Icons.trending_up, AppColors.teal,
          const Color(0xFFEAEFD8)),
      _Tab(s.navInsights, Icons.insert_chart_outlined, AppColors.gold,
          const Color(0xFFF5EFE0)),
      _Tab(s.navJourney, Icons.map_outlined, AppColors.lavender2,
          const Color(0xFFF4E6D2)),
      _Tab(s.navHealthAi, Icons.medical_services_outlined, AppColors.teal,
          const Color(0xFFE5F0E7)),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7), badgeCount: pendingFriends),
      _Tab(s.navProfile, Icons.person_outline, AppColors.lavender,
          const Color(0xFFF4E6D2)),
    ];

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        border: Border(
          right: BorderSide(color: AppColors.lavender.withOpacity(0.14)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/logo.png',
                    height: 36,
                    width: 36,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.teal.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.spa_rounded,
                          size: 20, color: AppColors.teal),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EnergyUp',
                        style: AppText.serif(
                            size: 18,
                            weight: FontWeight.w700,
                            color: AppColors.text),
                      ),
                      Text(
                        vi ? 'Chăm sóc & AI' : 'Wellness & AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            AppText.sans(size: 10.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Divider(color: AppColors.lavender.withOpacity(0.12), height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 5),
              itemBuilder: (context, i) {
                final tab = tabs[i];
                final isActive = activeIndex == i;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => onTap(i),
                    borderRadius: BorderRadius.circular(14),
                    hoverColor: tab.activeBg.withOpacity(0.55),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: isActive ? tab.activeBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: isActive
                            ? Border.all(
                                color: tab.activeColor.withOpacity(0.28))
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            tab.icon,
                            size: 19,
                            color:
                                isActive ? tab.activeColor : AppColors.muted2,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              tab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.sans(
                                size: 13.2,
                                weight: isActive
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isActive
                                    ? AppColors.text
                                    : AppColors.textSoft,
                              ),
                            ),
                          ),
                          if (tab.badgeCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.pink,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${tab.badgeCount}',
                                style: AppText.sans(
                                  size: 10,
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          else if (isActive)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: tab.activeColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => onTap(7),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.canvas.withOpacity(0.85),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.lavender.withOpacity(0.16)),
              ),
              child: Row(
                children: [
                  UserAvatar(
                    avatarDataUrl: app.avatarDataUrl,
                    size: 30,
                    iconSize: 15,
                    energyScore: myScore,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          userLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                            size: 12,
                            weight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        Text(
                          isGuest
                              ? (vi ? 'Chế độ Khách' : 'Guest Mode')
                              : (vi ? 'Hồ sơ cá nhân' : 'Profile'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppText.sans(size: 10, color: AppColors.muted),
                        ),
                      ],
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
}

class _Tab {
  final String label;
  final IconData icon;
  final Color activeColor;
  final Color activeBg;
  final int badgeCount;
  _Tab(this.label, this.icon, this.activeColor, this.activeBg,
      {this.badgeCount = 0});
}
