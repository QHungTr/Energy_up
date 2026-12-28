import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'energy_screen.dart';
import 'insights_screen.dart';

/// Merged "Năng lượng" tab combining the Energy Test Tube & permanent Trends/Insights view.
class EnergyHubScreen extends StatefulWidget {
  final bool isActive;
  final int visitSeq;

  const EnergyHubScreen({
    super.key,
    this.isActive = false,
    this.visitSeq = 0,
  });

  @override
  State<EnergyHubScreen> createState() => _EnergyHubScreenState();
}

class _EnergyHubScreenState extends State<EnergyHubScreen> {
  int _subTab = 0; // 0 = Năng lượng (test tube), 1 = Xu hướng (trends/history)
  int _energySeq = 0;

  @override
  void didUpdateWidget(covariant EnergyHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visitSeq != oldWidget.visitSeq) {
      _energySeq++;
    }
  }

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
              child: Container(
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
                    _buildSegment(
                      0,
                      vi ? 'Năng lượng' : 'Energy',
                      Icons.trending_up,
                      AppColors.teal,
                    ),
                    const SizedBox(width: 4),
                    _buildSegment(
                      1,
                      vi ? 'Xu hướng' : 'Insights',
                      Icons.insert_chart_outlined,
                      AppColors.gold,
                    ),
                  ],
                ),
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
                  EnergyScreen(
                    isActive: widget.isActive && _subTab == 0,
                    visitSeq: widget.visitSeq + _energySeq,
                  ),
                  const InsightsScreen(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment(int idx, String label, IconData icon, Color color) {
    final active = _subTab == idx;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            setState(() {
              _subTab = idx;
              if (idx == 0) _energySeq++;
            });
          },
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
