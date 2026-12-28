import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'journal_screen.dart';
import 'journey_screen.dart';

/// Merged "Nhật ký hành trình" tab combining Journal & Journey with a clean segmented toggle.
class JournalJourneyScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onStartCheckIn;
  final ValueChanged<CheckIn> onEditCheckIn;

  const JournalJourneyScreen({
    super.key,
    this.isActive = false,
    required this.onStartCheckIn,
    required this.onEditCheckIn,
  });

  @override
  State<JournalJourneyScreen> createState() => _JournalJourneyScreenState();
}

class _JournalJourneyScreenState extends State<JournalJourneyScreen> {
  int _subTab = 0; // 0 = Nhật ký, 1 = Hành trình

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;

    return ColoredBox(
      color: AppColors.canvas,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: _SegmentedHubBar(
                activeIndex: _subTab,
                onChanged: (i) => setState(() => _subTab = i),
                leftLabel: vi ? 'Nhật ký' : 'Journal',
                leftIcon: Icons.menu_book_outlined,
                leftColor: AppColors.pink,
                rightLabel: vi ? 'Hành trình' : 'Journey',
                rightIcon: Icons.map_outlined,
                rightColor: AppColors.lavender2,
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: IndexedStack(
                index: _subTab,
                children: [
                  JournalScreen(
                    onStartCheckIn: widget.onStartCheckIn,
                    onEditCheckIn: widget.onEditCheckIn,
                  ),
                  JourneyScreen(isActive: widget.isActive && _subTab == 1),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedHubBar extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onChanged;
  final String leftLabel;
  final IconData leftIcon;
  final Color leftColor;
  final String rightLabel;
  final IconData rightIcon;
  final Color rightColor;

  const _SegmentedHubBar({
    required this.activeIndex,
    required this.onChanged,
    required this.leftLabel,
    required this.leftIcon,
    required this.leftColor,
    required this.rightLabel,
    required this.rightIcon,
    required this.rightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lavender.withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5D4B36).withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildSegment(0, leftLabel, leftIcon, leftColor),
          const SizedBox(width: 4),
          _buildSegment(1, rightLabel, rightIcon, rightColor),
        ],
      ),
    );
  }

  Widget _buildSegment(int idx, String label, IconData icon, Color color) {
    final active = activeIndex == idx;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(idx),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
            decoration: BoxDecoration(
              color: active ? color.withOpacity(0.14) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: active
                  ? Border.all(color: color.withOpacity(0.32))
                  : Border.all(color: Colors.transparent),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16.5,
                  color: active ? color : AppColors.muted2,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.sans(
                      size: 12.8,
                      weight: active ? FontWeight.w700 : FontWeight.w600,
                      color: active ? AppColors.text : AppColors.textSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
