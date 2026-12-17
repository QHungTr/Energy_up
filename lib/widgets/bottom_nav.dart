import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

class BottomNav extends StatefulWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  const BottomNav({super.key, required this.activeIndex, required this.onTap});

  @override
  State<BottomNav> createState() => _BottomNavState();
}

class _BottomNavState extends State<BottomNav> {
  Timer? _holdTimer;
  bool _pointerDown = false;
  bool _scrubbing = false;
  Offset _downLocal = Offset.zero;
  double _scrubX = 0;
  int _hoveredIndex = 0;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  int _indexForX(double x, double dockWidth, int count) {
    if (dockWidth <= 0 || count <= 0) return widget.activeIndex;
    final slotW = dockWidth / count;
    return (x / slotW).floor().clamp(0, count - 1);
  }

  void _onPointerDown(PointerDownEvent event, double dockWidth, int count) {
    _holdTimer?.cancel();
    _pointerDown = true;
    _downLocal = event.localPosition;
    _scrubX = event.localPosition.dx.clamp(0.0, dockWidth).toDouble();
    _hoveredIndex = _indexForX(_scrubX, dockWidth, count);

    _holdTimer = Timer(const Duration(milliseconds: 110), () {
      if (!mounted || !_pointerDown) return;
      if (context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() => _scrubbing = true);
    });
  }

  void _onPointerMove(PointerMoveEvent event, double dockWidth, int count) {
    if (!_pointerDown) return;
    final nextX = event.localPosition.dx.clamp(0.0, dockWidth).toDouble();
    final movedEnough = (event.localPosition - _downLocal).distance > 5.0;

    if (!_scrubbing && movedEnough) {
      _holdTimer?.cancel();
      if (context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() {
        _scrubbing = true;
        _scrubX = nextX;
        _hoveredIndex = _indexForX(nextX, dockWidth, count);
      });
      return;
    }

    if (_scrubbing) {
      final nextIdx = _indexForX(nextX, dockWidth, count);
      if (nextIdx != _hoveredIndex && context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() {
        _scrubX = nextX;
        _hoveredIndex = nextIdx;
      });
    }
  }

  void _onPointerUp(PointerUpEvent event, double dockWidth, int count) {
    _holdTimer?.cancel();
    if (!_pointerDown) return;
    _pointerDown = false;
    final target = _scrubbing
        ? _hoveredIndex
        : _indexForX(event.localPosition.dx, dockWidth, count);
    if (_scrubbing) {
      if (context.read<AppState>().hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
      setState(() => _scrubbing = false);
    }
    widget.onTap(target);
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _holdTimer?.cancel();
    _pointerDown = false;
    if (_scrubbing && mounted) {
      setState(() => _scrubbing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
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
      _Tab(
        s.navHealthAi,
        app.isGuest ? Icons.lock_outline_rounded : Icons.medical_services_outlined,
        AppColors.teal,
        const Color(0xFFE5F0E7),
      ),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7), badgeCount: pendingFriends),
      _Tab(s.navProfile, Icons.person_outline, AppColors.lavender,
          const Color(0xFFF4E6D2)),
      _Tab(s.navSettings, Icons.settings_outlined, AppColors.gold,
          const Color(0xFFF5EFE0)),
      if (app.isAdmin)
        _Tab(
          'Admin',
          Icons.admin_panel_settings_outlined,
          AppColors.lavender2,
          const Color(0xFFEEE6F8),
        ),
    ];

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final isCompact = width < 430;
    final isVeryNarrow = width < 365;
    final clampedScale =
        media.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.12);
    final barHeight = isCompact ? 56.0 : 60.0;
    final effectiveCount = tabs.length;

    return MediaQuery(
      data: media.copyWith(textScaler: clampedScale),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.canvas.withOpacity(0.0),
              AppColors.lavenderLight.withOpacity(0.16),
              AppColors.tealSoft.withOpacity(0.22),
            ],
          ),
        ),
        padding: EdgeInsets.only(
          top: 4,
          bottom: (isCompact ? 6 : 8) + media.padding.bottom,
          left: isCompact ? 8 : 14,
          right: isCompact ? 8 : 14,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final dockWidth = constraints.maxWidth;
                final slotW = dockWidth / effectiveCount;
                final safeActive =
                    widget.activeIndex.clamp(0, effectiveCount - 1);
                final highlightIndex = _scrubbing ? _hoveredIndex : safeActive;
                final activeTab = tabs[highlightIndex];

                final double lensW = math.max(slotW + (isCompact ? 10 : 14), 48.0);
                final double lensLeft = _scrubbing
                    ? (_scrubX - lensW / 2)
                        .clamp(0.0, math.max(0.0, dockWidth - lensW))
                        .toDouble()
                    : (safeActive * slotW + 2.0);

                final double tooltipWidth = math.min(148.0, dockWidth * 0.45);
                final double tooltipLeft = (_scrubX - tooltipWidth / 2)
                    .clamp(0.0, math.max(0.0, dockWidth - tooltipWidth))
                    .toDouble();

                return Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) =>
                      _onPointerDown(e, dockWidth, effectiveCount),
                  onPointerMove: (e) =>
                      _onPointerMove(e, dockWidth, effectiveCount),
                  onPointerUp: (e) =>
                      _onPointerUp(e, dockWidth, effectiveCount),
                  onPointerCancel: _onPointerCancel,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Outer floating Liquid Glass capsule
                      Container(
                        height: barHeight,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4A3C2C).withOpacity(0.11),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                            BoxShadow(
                              color: Colors.white.withOpacity(0.65),
                              blurRadius: 6,
                              offset: const Offset(0, -1),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(
                                sigmaX: 22, sigmaY: 22),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.white.withOpacity(0.68),
                                    Colors.white.withOpacity(0.42),
                                    activeTab.activeBg.withOpacity(0.32),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.88),
                                  width: 1.25,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  // Idle active-tab glass droplet
                                  if (!_scrubbing)
                                    AnimatedPositioned(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      curve: Curves.easeOutCubic,
                                      left: safeActive * slotW + 3,
                                      top: 4,
                                      bottom: 4,
                                      width: math.max(12.0, slotW - 6),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(22),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.white.withOpacity(0.92),
                                              activeTab.activeBg
                                                  .withOpacity(0.85),
                                            ],
                                          ),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.95),
                                            width: 1.0,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: activeTab.activeColor
                                                  .withOpacity(0.18),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  // Icons + labels row
                                  Row(
                                    children: List.generate(tabs.length, (i) {
                                      final tab = tabs[i];
                                      final isHighlighted = highlightIndex == i;
                                      return Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isCompact ? 1.0 : 2.5,
                                            vertical: isCompact ? 5 : 6,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AnimatedScale(
                                                scale: _scrubbing &&
                                                        isHighlighted
                                                    ? 1.26
                                                    : (isHighlighted
                                                        ? 1.06
                                                        : 1.0),
                                                duration: const Duration(
                                                    milliseconds: 140),
                                                curve: Curves.easeOutBack,
                                                child: Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    Icon(
                                                      tab.icon,
                                                      size: isVeryNarrow
                                                          ? 16
                                                          : (isCompact
                                                              ? 17.5
                                                              : 20),
                                                      color: isHighlighted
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
                                                          decoration:
                                                              const BoxDecoration(
                                                            color:
                                                                AppColors.pink,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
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
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: AppText.sans(
                                                        size: isVeryNarrow
                                                            ? 8.0
                                                            : 9.0,
                                                        weight: isHighlighted
                                                            ? FontWeight.w700
                                                            : FontWeight.w500,
                                                        color: isHighlighted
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
                                      );
                                    }),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Elevated translucent Liquid Glass magnifying lens on press-and-hold / drag
                      if (_scrubbing)
                        Positioned(
                          left: lensLeft,
                          top: -5,
                          bottom: -5,
                          width: lensW,
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(26),
                              child: BackdropFilter(
                                filter: ui.ImageFilter.blur(
                                    sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(26),
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.white.withOpacity(0.55),
                                        activeTab.activeBg.withOpacity(0.32),
                                        Colors.white.withOpacity(0.28),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.95),
                                      width: 1.6,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: activeTab.activeColor
                                            .withOpacity(0.28),
                                        blurRadius: 16,
                                        spreadRadius: 1,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Floating Liquid Glass label bubble above thumb while scrubbing
                      if (_scrubbing)
                        Positioned(
                          left: tooltipLeft,
                          top: -42,
                          width: tooltipWidth,
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: BackdropFilter(
                                filter: ui.ImageFilter.blur(
                                    sigmaX: 18, sigmaY: 18),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: Colors.white.withOpacity(0.84),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.96),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: activeTab.activeColor
                                            .withOpacity(0.22),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        activeTab.icon,
                                        size: 14,
                                        color: activeTab.activeColor,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          activeTab.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.sans(
                                            size: 12,
                                            weight: FontWeight.w700,
                                            color: AppColors.text,
                                          ),
                                        ),
                                      ),
                                    ],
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
      _Tab(
        s.navHealthAi,
        app.isGuest ? Icons.lock_outline_rounded : Icons.medical_services_outlined,
        AppColors.teal,
        const Color(0xFFE5F0E7),
      ),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7), badgeCount: pendingFriends),
      _Tab(s.navProfile, Icons.person_outline, AppColors.lavender,
          const Color(0xFFF4E6D2)),
      _Tab(s.navSettings, Icons.settings_outlined, AppColors.gold,
          const Color(0xFFF5EFE0)),
      if (app.isAdmin)
        _Tab(
          vi ? 'Quản trị (Admin)' : 'Admin Dashboard',
          Icons.admin_panel_settings_outlined,
          AppColors.lavender2,
          const Color(0xFFEEE6F8),
        ),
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
                    showAuraFrame: app.showAuraFrame,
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
                              : (app.isAdmin
                                  ? (vi ? 'Quản trị viên' : 'Administrator')
                                  : (vi ? 'Hồ sơ cá nhân' : 'Profile')),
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
