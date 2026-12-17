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
  bool _mouseHovering = false;
  Offset _downLocal = Offset.zero;
  Offset _pointerPos = Offset.zero;
  int _hoveredIndex = 0;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  /// Resolves a 2D pointer offset inside the dock to the exact tab index,
  /// supporting both spacious 2-row mobile mode and 1-row tablet mode.
  int _indexForOffset(
    Offset local,
    double dockWidth,
    double dockHeight,
    bool twoRows,
    int row1Count,
    int totalCount,
  ) {
    if (dockWidth <= 0 || totalCount <= 0) return widget.activeIndex;
    final clampedX = local.dx.clamp(0.0, math.max(0.0, dockWidth - 0.1));
    if (!twoRows) {
      final slotW = dockWidth / totalCount;
      return (clampedX / slotW).floor().clamp(0, totalCount - 1);
    }
    final isSecondRow = local.dy >= dockHeight / 2;
    if (!isSecondRow) {
      final slotW = dockWidth / row1Count;
      return (clampedX / slotW).floor().clamp(0, row1Count - 1);
    } else {
      final row2Count = math.max(1, totalCount - row1Count);
      final slotW = dockWidth / row2Count;
      final col = (clampedX / slotW).floor().clamp(0, row2Count - 1);
      return (row1Count + col).clamp(0, totalCount - 1);
    }
  }

  /// Computes the bounding box of a given tab index inside the dock.
  Rect _rectForIndex(
    int index,
    double dockWidth,
    double dockHeight,
    bool twoRows,
    int row1Count,
    int totalCount,
  ) {
    if (!twoRows) {
      final slotW = dockWidth / math.max(1, totalCount);
      return Rect.fromLTWH(index * slotW, 0, slotW, dockHeight);
    }
    final rowH = dockHeight / 2;
    if (index < row1Count) {
      final slotW = dockWidth / row1Count;
      return Rect.fromLTWH(index * slotW, 0, slotW, rowH);
    } else {
      final row2Count = math.max(1, totalCount - row1Count);
      final col = (index - row1Count).clamp(0, row2Count - 1);
      final slotW = dockWidth / row2Count;
      return Rect.fromLTWH(col * slotW, rowH, slotW, rowH);
    }
  }

  void _onPointerDown(
    PointerDownEvent event,
    double dockWidth,
    double dockHeight,
    bool twoRows,
    int row1Count,
    int count,
  ) {
    _holdTimer?.cancel();
    _pointerDown = true;
    _downLocal = event.localPosition;
    _pointerPos = Offset(
      event.localPosition.dx.clamp(0.0, dockWidth).toDouble(),
      event.localPosition.dy.clamp(0.0, dockHeight).toDouble(),
    );
    _hoveredIndex = _indexForOffset(
      _pointerPos,
      dockWidth,
      dockHeight,
      twoRows,
      row1Count,
      count,
    );

    _holdTimer = Timer(const Duration(milliseconds: 110), () {
      if (!mounted || !_pointerDown) return;
      if (context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() => _scrubbing = true);
    });
  }

  void _onPointerMove(
    PointerMoveEvent event,
    double dockWidth,
    double dockHeight,
    bool twoRows,
    int row1Count,
    int count,
  ) {
    if (!_pointerDown) return;
    final nextPos = Offset(
      event.localPosition.dx.clamp(0.0, dockWidth).toDouble(),
      event.localPosition.dy.clamp(0.0, dockHeight).toDouble(),
    );
    final movedEnough = (event.localPosition - _downLocal).distance > 5.0;

    if (!_scrubbing && movedEnough) {
      _holdTimer?.cancel();
      if (context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() {
        _scrubbing = true;
        _pointerPos = nextPos;
        _hoveredIndex = _indexForOffset(
          nextPos,
          dockWidth,
          dockHeight,
          twoRows,
          row1Count,
          count,
        );
      });
      return;
    }

    if (_scrubbing) {
      final nextIdx = _indexForOffset(
        nextPos,
        dockWidth,
        dockHeight,
        twoRows,
        row1Count,
        count,
      );
      if (nextIdx != _hoveredIndex && context.read<AppState>().hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      setState(() {
        _pointerPos = nextPos;
        _hoveredIndex = nextIdx;
      });
    }
  }

  void _onPointerUp(
    PointerUpEvent event,
    double dockWidth,
    double dockHeight,
    bool twoRows,
    int row1Count,
    int count,
  ) {
    _holdTimer?.cancel();
    if (!_pointerDown) return;
    _pointerDown = false;
    final target = _scrubbing
        ? _hoveredIndex
        : _indexForOffset(
            event.localPosition,
            dockWidth,
            dockHeight,
            twoRows,
            row1Count,
            count,
          );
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
    final pendingFriends = app.incomingFriendRequests.length;
    final lowEnergyFriends = app.friends.where((f) => f.isLowEnergy).length;
    final friendBadge = pendingFriends + lowEnergyFriends;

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
        app.isGuest
            ? Icons.lock_outline_rounded
            : Icons.medical_services_outlined,
        AppColors.teal,
        const Color(0xFFE5F0E7),
      ),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7),
          badgeCount: friendBadge),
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
    final twoRows = width < 600;
    final isVeryNarrow = width < 375;
    final clampedScale =
        media.textScaler.clamp(minScaleFactor: 0.90, maxScaleFactor: 1.10);

    // 2 spacious rows of 5 tabs on mobile -> every tab gets ~72–84px width & crisp 11px text!
    final int row1Count = twoRows ? 5 : tabs.length;
    final double dockHeight =
        twoRows ? (isVeryNarrow ? 102.0 : 108.0) : 64.0;
    final effectiveCount = tabs.length;

    return MediaQuery(
      data: media.copyWith(textScaler: clampedScale),
      child: Container(
        color: Colors.transparent,
        padding: EdgeInsets.only(
          top: 4,
          bottom: (twoRows ? 8 : 10) + media.padding.bottom,
          left: twoRows ? 10 : 14,
          right: twoRows ? 10 : 14,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final dockWidth = constraints.maxWidth;
                final safeActive =
                    widget.activeIndex.clamp(0, effectiveCount - 1);
                final glassActive = _scrubbing || _mouseHovering;
                final highlightIndex = glassActive ? _hoveredIndex : safeActive;
                final activeTab = tabs[highlightIndex];

                final activeRect = _rectForIndex(
                  safeActive,
                  dockWidth,
                  dockHeight,
                  twoRows,
                  row1Count,
                  effectiveCount,
                );
                final hoverRect = _rectForIndex(
                  highlightIndex,
                  dockWidth,
                  dockHeight,
                  twoRows,
                  row1Count,
                  effectiveCount,
                );

                // Crystal-clear Liquid Glass magnifying droplet geometry
                final double lensW = math.max(hoverRect.width + 6, 56.0);
                final double lensH = hoverRect.height + (twoRows ? 2.0 : 8.0);
                final double lensLeft = _scrubbing
                    ? (_pointerPos.dx - lensW / 2)
                        .clamp(-2.0, math.max(0.0, dockWidth - lensW + 2.0))
                        .toDouble()
                    : (hoverRect.left + (hoverRect.width - lensW) / 2)
                        .clamp(-2.0, math.max(0.0, dockWidth - lensW + 2.0))
                        .toDouble();
                final double lensTop = _scrubbing
                    ? (hoverRect.top + (hoverRect.height - lensH) / 2)
                    : (hoverRect.top + (hoverRect.height - lensH) / 2);

                final double tooltipWidth = math.min(160.0, dockWidth * 0.48);
                final double tooltipLeft = (_pointerPos.dx - tooltipWidth / 2)
                    .clamp(0.0, math.max(0.0, dockWidth - tooltipWidth))
                    .toDouble();

                Widget buildTabTile(int i) {
                  final tab = tabs[i];
                  final isHighlighted = highlightIndex == i;
                  final iconSize = twoRows
                      ? (isVeryNarrow ? 20.5 : 22.0)
                      : 20.5;
                  final labelSize = twoRows
                      ? (isVeryNarrow ? 10.6 : 11.4)
                      : 10.6;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3.0,
                        vertical: 4.0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedScale(
                            scale: glassActive && isHighlighted
                                ? 1.18
                                : (isHighlighted ? 1.06 : 1.0),
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOutBack,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  tab.icon,
                                  size: iconSize,
                                  color: isHighlighted
                                      ? tab.activeColor
                                      : AppColors.textSoft.withOpacity(0.76),
                                ),
                                if (tab.badgeCount > 0)
                                  Positioned(
                                    right: -5,
                                    top: -2,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: AppColors.pink,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tab.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppText.sans(
                              size: labelSize,
                              weight: isHighlighted
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isHighlighted
                                  ? tab.activeColor
                                  : AppColors.textSoft.withOpacity(0.84),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return MouseRegion(
                  onHover: (e) {
                    if (_scrubbing) return;
                    final idx = _indexForOffset(
                      e.localPosition,
                      dockWidth,
                      dockHeight,
                      twoRows,
                      row1Count,
                      effectiveCount,
                    );
                    setState(() {
                      _mouseHovering = true;
                      _pointerPos = e.localPosition;
                      _hoveredIndex = idx;
                    });
                  },
                  onExit: (_) {
                    if (_mouseHovering) {
                      setState(() => _mouseHovering = false);
                    }
                  },
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _onPointerDown(
                      e,
                      dockWidth,
                      dockHeight,
                      twoRows,
                      row1Count,
                      effectiveCount,
                    ),
                    onPointerMove: (e) => _onPointerMove(
                      e,
                      dockWidth,
                      dockHeight,
                      twoRows,
                      row1Count,
                      effectiveCount,
                    ),
                    onPointerUp: (e) => _onPointerUp(
                      e,
                      dockWidth,
                      dockHeight,
                      twoRows,
                      row1Count,
                      effectiveCount,
                    ),
                    onPointerCancel: _onPointerCancel,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Outer floating Crystal-Clear Liquid Glass dock (truly translucent, not milky)
                        Container(
                          height: dockHeight,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(twoRows ? 26 : 30),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4A3C2C).withOpacity(0.10),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                              BoxShadow(
                                color: Colors.white.withOpacity(0.35),
                                blurRadius: 4,
                                offset: const Offset(0, -1),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(twoRows ? 26 : 30),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(
                                sigmaX: 10,
                                sigmaY: 10,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(twoRows ? 26 : 30),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white.withOpacity(0.28),
                                      Colors.white.withOpacity(0.12),
                                      activeTab.activeColor.withOpacity(0.06),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.78),
                                    width: 1.25,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    // Delicate top glass specular sheen
                                    Positioned(
                                      left: 16,
                                      right: 16,
                                      top: 1,
                                      height: 1.5,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.white.withOpacity(0.0),
                                              Colors.white.withOpacity(0.85),
                                              Colors.white.withOpacity(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Subtle clear glass hairline divider between Row 1 and Row 2 on mobile
                                    if (twoRows)
                                      Positioned(
                                        left: 14,
                                        right: 14,
                                        top: dockHeight / 2 - 0.5,
                                        height: 1,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.white.withOpacity(0.05),
                                                Colors.white.withOpacity(0.45),
                                                Colors.white.withOpacity(0.05),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Crystal-clear transparent Active / Hover / Scrubbing Liquid Glass droplet
                                    // Rendered BEHIND icons & text so they stay 100% razor-sharp!
                                    AnimatedPositioned(
                                      duration: Duration(
                                          milliseconds: _scrubbing ? 45 : 190),
                                      curve: Curves.easeOutCubic,
                                      left: glassActive
                                          ? lensLeft.clamp(
                                              2.0,
                                              math.max(
                                                  2.0, dockWidth - lensW - 2.0))
                                          : (activeRect.left + 4),
                                      top: glassActive
                                          ? (hoverRect.top + 3)
                                          : (activeRect.top + 4),
                                      width: glassActive
                                          ? math.min(
                                              lensW,
                                              math.max(16.0, dockWidth - 4.0))
                                          : math.max(16.0, activeRect.width - 8),
                                      height: glassActive
                                          ? math.max(18.0, hoverRect.height - 6)
                                          : math.max(16.0, activeRect.height - 8),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: glassActive
                                                ? [
                                                    Colors.white
                                                        .withOpacity(0.24),
                                                    Colors.transparent,
                                                    activeTab.activeColor
                                                        .withOpacity(0.10),
                                                  ]
                                                : [
                                                    Colors.white
                                                        .withOpacity(0.26),
                                                    activeTab.activeColor
                                                        .withOpacity(0.09),
                                                  ],
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withOpacity(
                                                glassActive ? 0.96 : 0.80),
                                            width: glassActive ? 1.5 : 1.1,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: activeTab.activeColor
                                                  .withOpacity(
                                                      glassActive ? 0.24 : 0.13),
                                              blurRadius: glassActive ? 14 : 9,
                                              spreadRadius:
                                                  glassActive ? 0.5 : 0,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                                top: 2, left: 10, right: 10),
                                            height: 3.0,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                              gradient: LinearGradient(
                                                colors: [
                                                  Colors.white
                                                      .withOpacity(0.0),
                                                  Colors.white.withOpacity(
                                                      glassActive ? 0.85 : 0.5),
                                                  Colors.white
                                                      .withOpacity(0.0),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Tab items: 2 roomy rows on mobile, 1 row on tablet
                                    if (twoRows)
                                      Column(
                                        children: [
                                          Expanded(
                                            child: Row(
                                              children: List.generate(
                                                row1Count,
                                                (i) => buildTabTile(i),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Row(
                                              children: List.generate(
                                                effectiveCount - row1Count,
                                                (j) =>
                                                    buildTabTile(row1Count + j),
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Row(
                                        children: List.generate(
                                          effectiveCount,
                                          (i) => buildTabTile(i),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Zero-blur optical specular glass rim overlay during hover/scrubbing
                        // (never blurs icons or labels — pure crystal glass rim!)
                        if (glassActive)
                          AnimatedPositioned(
                            duration: Duration(
                                milliseconds: _scrubbing ? 45 : 140),
                            curve: Curves.easeOutCubic,
                            left: lensLeft,
                            top: lensTop,
                            width: lensW,
                            height: lensH,
                            child: IgnorePointer(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(22),
                                  color: Colors.transparent,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.88),
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Floating crystal-clear glass label bubble above thumb during touch scrubbing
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
                                    sigmaX: 8,
                                    sigmaY: 8,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 7),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withOpacity(0.42),
                                          Colors.white.withOpacity(0.22),
                                        ],
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.92),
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          activeTab.icon,
                                          size: 15,
                                          color: activeTab.activeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            activeTab.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.sans(
                                              size: 12.5,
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
    final lowEnergyFriends = app.friends.where((f) => f.isLowEnergy).length;
    final friendBadge = pendingFriends + lowEnergyFriends;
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
        app.isGuest
            ? Icons.lock_outline_rounded
            : Icons.medical_services_outlined,
        AppColors.teal,
        const Color(0xFFE5F0E7),
      ),
      _Tab(s.navFriends, Icons.group_outlined, AppColors.teal,
          const Color(0xFFE5F0E7),
          badgeCount: friendBadge),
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
