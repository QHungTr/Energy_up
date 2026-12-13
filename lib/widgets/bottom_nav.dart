import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';

class BottomNav extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  const BottomNav({super.key, required this.activeIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().s;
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
                          Icon(
                            tab.icon,
                            size: isVeryNarrow ? 18 : (isCompact ? 19 : 20),
                            color:
                                isActive ? tab.activeColor : AppColors.muted2,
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
                                    size: isVeryNarrow ? 9 : 9.5,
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

class _Tab {
  final String label;
  final IconData icon;
  final Color activeColor;
  final Color activeBg;
  _Tab(this.label, this.icon, this.activeColor, this.activeBg);
}
