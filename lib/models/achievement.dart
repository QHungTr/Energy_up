import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Public achievement badge earned from check-ins, streaks, and Hawkins energy scores.
class EnergyAchievement {
  final String id;
  final String titleVi;
  final String titleEn;
  final String subtitleVi;
  final String subtitleEn;
  final IconData icon;
  final Color color;
  final bool unlocked;
  final String progressLabel;

  const EnergyAchievement({
    required this.id,
    required this.titleVi,
    required this.titleEn,
    required this.subtitleVi,
    required this.subtitleEn,
    required this.icon,
    required this.color,
    required this.unlocked,
    required this.progressLabel,
  });

  static List<EnergyAchievement> evaluate({
    required int totalCheckIns,
    required int streak,
    required int bestScore,
  }) {
    return [
      EnergyAchievement(
        id: 'first_log',
        titleVi: 'Bước đầu tiên',
        titleEn: 'First Step',
        subtitleVi: 'Ghi nhận cảm xúc đầu tiên',
        subtitleEn: 'Record your first check-in',
        icon: Icons.spa_rounded,
        color: AppColors.teal,
        unlocked: totalCheckIns >= 1,
        progressLabel: '${totalCheckIns.clamp(0, 1)}/1',
      ),
      EnergyAchievement(
        id: 'streak_3',
        titleVi: 'Ngọn lửa nhỏ',
        titleEn: '3-Day Spark',
        subtitleVi: 'Duy trì 3 ngày ghi nhận liên tiếp',
        subtitleEn: 'Reach a 3-day check-in streak',
        icon: Icons.local_fire_department_rounded,
        color: AppColors.gold,
        unlocked: streak >= 3 || totalCheckIns >= 3,
        progressLabel: '${streak.clamp(0, 3)}/3',
      ),
      EnergyAchievement(
        id: 'courage_200',
        titleVi: 'Vượt ngưỡng Can đảm',
        titleEn: 'Courage Threshold',
        subtitleVi: 'Đạt ≥ 200 · Mở khóa Hào quang Tích cực',
        subtitleEn: 'Reach ≥ 200 · Unlocks Courage Halo',
        icon: Icons.bolt_rounded,
        color: const Color(0xFF5E9E72),
        unlocked: bestScore >= 200,
        progressLabel: bestScore >= 200 ? '✓' : '$bestScore/200',
      ),
      EnergyAchievement(
        id: 'reason_350',
        titleVi: 'Tâm trí Sáng rõ',
        titleEn: 'Clear Acceptance',
        subtitleVi: 'Đạt ≥ 350 · Mở khóa Hào quang Lam ngọc',
        subtitleEn: 'Reach ≥ 350 · Unlocks Sapphire Halo',
        icon: Icons.star_rounded,
        color: const Color(0xFF4FA3D1),
        unlocked: bestScore >= 350,
        progressLabel: bestScore >= 350 ? '✓' : '$bestScore/350',
      ),
      EnergyAchievement(
        id: 'love_500',
        titleVi: 'Trái tim Rực rỡ',
        titleEn: 'Golden Heart',
        subtitleVi: 'Đạt ≥ 500 · Mở khóa Hào quang Vàng',
        subtitleEn: 'Reach ≥ 500 · Unlocks Golden Halo',
        icon: Icons.wb_sunny_rounded,
        color: const Color(0xFFD99A2E),
        unlocked: bestScore >= 500,
        progressLabel: bestScore >= 500 ? '✓' : '$bestScore/500',
      ),
      EnergyAchievement(
        id: 'enlightenment_700',
        titleVi: 'Ánh sáng Giác ngộ',
        titleEn: 'Enlightenment Solar',
        subtitleVi: 'Đạt ≥ 700 · Mở khóa Hào quang Mặt trời 700+',
        subtitleEn: 'Reach ≥ 700 · Unlocks 700+ Solar Halo',
        icon: Icons.auto_awesome,
        color: const Color(0xFF8D6CAB),
        unlocked: bestScore >= 700,
        progressLabel: bestScore >= 700 ? '✓' : '$bestScore/700',
      ),
      EnergyAchievement(
        id: 'pure_1000',
        titleVi: 'Đỉnh cao Thuần thức',
        titleEn: 'Supreme Pinnacle 1000',
        subtitleVi: 'Đạt 1000 · Mở khóa Vầng Hào Quang Đỉnh Cao',
        subtitleEn: 'Reach 1000 · Unlocks Supreme Pinnacle Halo',
        icon: Icons.workspace_premium_rounded,
        color: const Color(0xFFD4941E),
        unlocked: bestScore >= 1000,
        progressLabel: bestScore >= 1000 ? '✓' : '$bestScore/1000',
      ),
    ];
  }
}
