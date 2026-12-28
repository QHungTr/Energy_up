import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/chibi_messenger_bubble.dart';
import '../widgets/notification_banner.dart';
import 'admin_dashboard_screen.dart';
import 'check_in_flow.dart';
import 'close_the_day.dart';
import 'energy_screen.dart';
import 'friends_screen.dart';
import 'health_ai_screen.dart';
import 'insights_screen.dart';
import 'journal_screen.dart';
import 'journey_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  int _energyVisitSeq = 0;
  String? _dismissedBubbleKey;
  late final AnimationController _transitionController;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _startupGreetingTimer;
  Timer? _periodicReminderTimer;

  @override
  void initState() {
    super.initState();
    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..value = 1;
    final curved =
        CurvedAnimation(parent: _transitionController, curve: Curves.easeOut);
    _fade = curved;
    _slide = Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero)
        .animate(curved);

    // Warm check-in greeting & low-energy friend check after initial render
    _startupGreetingTimer = Timer(const Duration(seconds: 4), () async {
      if (!mounted) return;
      final app = context.read<AppState>();
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.iOS &&
          app.deviceNotificationsEnabled) {
        final perm = await app.syncDeviceNotificationPermission();
        if (perm == 'default' && mounted) {
          await app.requestDeviceNotificationPermission();
        }
      }
      if (!mounted) return;
      app.triggerGreetingCheckInNotification(
        onBrowserClick: () {
          if (mounted) _startCheckIn();
        },
      );
      if (app.isAuthenticated && app.friendLowEnergyAlertsEnabled) {
        unawaited(app.loadFriends());
      }
    });

    _periodicReminderTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) {
        if (!mounted) return;
        final app = context.read<AppState>();
        app.triggerGreetingCheckInNotification(
          onBrowserClick: () {
            if (mounted) _startCheckIn();
          },
        );
        if (app.isAuthenticated && app.friendLowEnergyAlertsEnabled) {
          unawaited(app.loadFriends());
        }
      },
    );
  }

  @override
  void dispose() {
    _startupGreetingTimer?.cancel();
    _periodicReminderTimer?.cancel();
    _transitionController.dispose();
    super.dispose();
  }

  void _goToTab(int i) {
    if (i == _index) {
      if (i == 2) {
        setState(() => _energyVisitSeq++);
      }
      return;
    }
    setState(() {
      _index = i;
      if (i == 2) _energyVisitSeq++;
    });
    _transitionController.forward(from: 0);
  }

  void _startCheckIn({CheckIn? edit, String? timeOfDay}) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CheckInFlow(
        initialCheckIn: edit,
        initialTimeOfDay: timeOfDay,
      ),
    ));
  }

  void _closeTheDay() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const CloseTheDayScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 860;
    final todayLogs = app.todayCheckIns;
    final rawAvg = getDailyEnergy(todayLogs);
    final effectiveTodayScore = todayLogs.isNotEmpty
        ? (rawAvg > 0 ? rawAvg : todayLogs.last.score)
        : 0;
    final bubbleKey = '${todayLogs.length}_$effectiveTodayScore';
    final showMessengerBubble = app.isAuthenticated &&
        todayLogs.isNotEmpty &&
        effectiveTodayScore > 0 &&
        (effectiveTodayScore < 200 || effectiveTodayScore >= 350) &&
        _index != 5 &&
        _dismissedBubbleKey != bubbleKey;

    final screens = [
      TodayScreen(
        onStartCheckIn: () => _startCheckIn(),
        onCloseTheDay: _closeTheDay,
        onOpenProfile: () => _goToTab(7),
        onOpenSettings: () => _goToTab(8),
        onOpenFriends: () => _goToTab(6),
        onEditCheckIn: (c) => _startCheckIn(edit: c),
        onStartMomentCheckIn: (slot) => _startCheckIn(timeOfDay: slot),
      ),
      JournalScreen(
        onStartCheckIn: () => _startCheckIn(),
        onEditCheckIn: (c) => _startCheckIn(edit: c),
      ),
      EnergyScreen(
        isActive: _index == 2,
        visitSeq: _energyVisitSeq,
      ),
      const InsightsScreen(),
      JourneyScreen(isActive: _index == 4),
      const HealthAiScreen(),
      FriendsScreen(isActive: _index == 6),
      const ProfileScreen(),
      const SettingsScreen(),
      if (app.isAdmin) AdminDashboardScreen(isActive: _index == 9),
    ];

    final safeIndex = _index.clamp(0, screens.length - 1);

    final content = SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: IndexedStack(index: safeIndex, children: screens),
      ),
    );

    final activeBanner = app.activeBannerNotification;

    Widget wrapOverlays(Widget shell) {
      if (!showMessengerBubble && activeBanner == null) return shell;
      return Stack(
        children: [
          shell,
          if (showMessengerBubble)
            ChibiMessengerBubble(
              energyScore: effectiveTodayScore,
              latestCheckIn: todayLogs.last,
              doctorName: app.doctorDisplayName(isVi: vi),
              vi: vi,
              onOpenCompanion: () => _goToTab(5),
              onDismiss: () => setState(() => _dismissedBubbleKey = bubbleKey),
            ),
          if (activeBanner != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AppNotificationBanner(
                item: activeBanner,
                vi: vi,
                onPrimaryAction: () {
                  app.dismissBannerNotification();
                  if (activeBanner.isFriendLowEnergy) {
                    _goToTab(6);
                  } else {
                    _startCheckIn();
                  }
                },
                onDismiss: () => app.dismissBannerNotification(),
              ),
            ),
        ],
      );
    }

    if (!isDesktop) {
      return wrapOverlays(
        Scaffold(
          backgroundColor: AppColors.canvas,
          extendBody: true,
          body: content,
          bottomNavigationBar: BottomNav(
            activeIndex: safeIndex,
            onTap: _goToTab,
          ),
        ),
      );
    }

    final userLabel = app.user?.displayUsername.isNotEmpty == true
        ? app.user!.displayUsername
        : (vi ? 'Bạn đồng hành' : 'Companion');

    return wrapOverlays(
      Scaffold(
      backgroundColor: const Color(0xFFF3EBDD),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFF6EFE2),
              Color(0xFFEBF3EC),
              Color(0xFFF7EBDD),
            ],
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.88),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5D4B36).withOpacity(0.11),
                      blurRadius: 36,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    DesktopNavSidebar(
                      activeIndex: safeIndex,
                      onTap: _goToTab,
                      userLabel: userLabel,
                      isGuest: app.isGuest,
                    ),
                    Expanded(child: content),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}
