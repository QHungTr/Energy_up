import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Color palette for each TikTok-inspired Pet Streak tier.
class _StreakVisualTier {
  final Color primary;
  final Color secondary;
  final Color core;
  final String titleVi;
  final String titleEn;

  const _StreakVisualTier({
    required this.primary,
    required this.secondary,
    required this.core,
    required this.titleVi,
    required this.titleEn,
  });
}

_StreakVisualTier _tierForStreak(int streakDays) {
  if (streakDays >= 30) {
    return const _StreakVisualTier(
      primary: Color(0xFF9333EA),
      secondary: Color(0xFF25F4EE),
      core: Color(0xFFFFE57F),
      titleVi: 'Lửa Huyền Thoại 30+',
      titleEn: 'Legend Flame 30+',
    );
  }
  if (streakDays >= 14) {
    return const _StreakVisualTier(
      primary: Color(0xFFA855F7),
      secondary: Color(0xFFEC4899),
      core: Color(0xFFFDE68A),
      titleVi: 'Lửa Tím Bền Bỉ 14+',
      titleEn: 'Violet Flame 14+',
    );
  }
  if (streakDays >= 7) {
    return const _StreakVisualTier(
      primary: Color(0xFFFE2C55),
      secondary: Color(0xFFFF6B00),
      core: Color(0xFFFFF3B0),
      titleVi: 'Lửa Rực Cháy 7+',
      titleEn: 'Blazing Flame 7+',
    );
  }
  if (streakDays >= 3) {
    return const _StreakVisualTier(
      primary: Color(0xFFFF5E3A),
      secondary: Color(0xFFFF9500),
      core: Color(0xFFFFF59D),
      titleVi: 'Lửa Ấm Áp 3+',
      titleEn: 'Warm Flame 3+',
    );
  }
  if (streakDays >= 1) {
    return const _StreakVisualTier(
      primary: Color(0xFFF59E0B),
      secondary: Color(0xFFFB923C),
      core: Color(0xFFFFFBEB),
      titleVi: 'Mầm Lửa Mới',
      titleEn: 'Kindled Spark',
    );
  }
  return const _StreakVisualTier(
    primary: Color(0xFF8C7B6E),
    secondary: Color(0xFFB8A699),
    core: Color(0xFFF5EDE2),
    titleVi: 'Chưa nhóm lửa',
    titleEn: 'Unlit Streak',
  );
}

/// Animated, TikTok-inspired Streak banner for Shared & Group Energy Pets.
/// Features a dancing multi-layer flame with floating embers, tier-evolving
/// colors, "keep flame alive" pulse when un-fed today, shimmering milestone bar,
/// and tap-to-open celebratory Streak roadmap dialog.
class TikTokPetStreakBanner extends StatefulWidget {
  final String petName;
  final int streakDays;
  final int bestStreak;
  final int streakBonusXp;
  final int nextMilestoneDays;
  final int nextMilestoneBonusXp;
  final bool fedToday;
  final bool vi;

  const TikTokPetStreakBanner({
    super.key,
    required this.petName,
    required this.streakDays,
    required this.bestStreak,
    required this.streakBonusXp,
    required this.nextMilestoneDays,
    required this.nextMilestoneBonusXp,
    required this.fedToday,
    required this.vi,
  });

  @override
  State<TikTokPetStreakBanner> createState() => _TikTokPetStreakBannerState();
}

class _TikTokPetStreakBannerState extends State<TikTokPetStreakBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.streakDays > 0) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TikTokPetStreakBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.streakDays > 0 && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (widget.streakDays == 0 && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const milestones = <(int days, int bonus)>[
      (3, 10),
      (7, 25),
      (14, 45),
      (30, 80),
    ];

    final vi = widget.vi;
    final streak = widget.streakDays;
    final hasStreak = streak > 0;
    final tier = _tierForStreak(streak);
    final urgentKeepAlive = hasStreak && !widget.fedToday;

    final prevMilestone = streak >= 30
        ? 30
        : (streak >= 14 ? 14 : (streak >= 7 ? 7 : (streak >= 3 ? 3 : 0)));
    final progressToNext = widget.nextMilestoneDays > 0
        ? ((streak - prevMilestone) /
                math.max(1, widget.nextMilestoneDays - prevMilestone))
            .clamp(0.06, 1.0)
        : 1.0;
    final remainingDays = widget.nextMilestoneDays > 0
        ? math.max(0, widget.nextMilestoneDays - streak)
        : 0;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showTikTokStreakCelebrationDialog(
              context,
              petName: widget.petName,
              streakDays: streak,
              bestStreak: widget.bestStreak,
              xpGained: 0,
              streakBonusXp: widget.streakBonusXp,
              nextMilestoneDays: widget.nextMilestoneDays,
              nextMilestoneBonusXp: widget.nextMilestoneBonusXp,
              fedToday: widget.fedToday,
              vi: vi,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: hasStreak
                      ? [
                          tier.primary.withOpacity(0.13 + pulse * 0.04),
                          tier.secondary.withOpacity(0.08),
                          const Color(0xFFFFFAF0),
                        ]
                      : [
                          AppColors.canvas.withOpacity(0.82),
                          AppColors.paper.withOpacity(0.9),
                        ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: tier.primary.withOpacity(
                    urgentKeepAlive
                        ? (0.38 + pulse * 0.34)
                        : (hasStreak ? 0.42 : 0.22),
                  ),
                  width: urgentKeepAlive ? 1.5 : 1.2,
                ),
                boxShadow: hasStreak
                    ? [
                        BoxShadow(
                          color: tier.primary.withOpacity(0.10 + pulse * 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Animated TikTok-style dancing flame emblem
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: CustomPaint(
                          painter: _TikTokFlamePainter(
                            t: t,
                            tier: tier,
                            active: hasStreak,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  vi
                                      ? 'Streak nuôi Pet: $streak ngày'
                                      : 'Pet Nurture Streak: $streak day${streak == 1 ? '' : 's'}',
                                  style: AppText.sans(
                                    size: 13,
                                    weight: FontWeight.w800,
                                    color: hasStreak
                                        ? tier.primary
                                        : AppColors.textSoft,
                                  ),
                                ),
                                if (widget.bestStreak > streak &&
                                    widget.bestStreak > 0)
                                  Text(
                                    vi
                                        ? '(Kỷ lục ${widget.bestStreak})'
                                        : '(Best ${widget.bestStreak})',
                                    style: AppText.sans(
                                      size: 10.4,
                                      weight: FontWeight.w600,
                                      color: AppColors.muted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: tier.primary.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    vi ? tier.titleVi : tier.titleEn,
                                    style: AppText.sans(
                                      size: 9.8,
                                      weight: FontWeight.w700,
                                      color: tier.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (urgentKeepAlive)
                                  Text(
                                    vi
                                        ? '⏳ Giữ lửa hôm nay!'
                                        : '⏳ Keep it lit today!',
                                    style: AppText.sans(
                                      size: 10.2,
                                      weight: FontWeight.w700,
                                      color: Color.lerp(
                                        const Color(0xFFD97706),
                                        const Color(0xFFFE2C55),
                                        pulse,
                                      ) ?? const Color(0xFFFE2C55),
                                    ),
                                  )
                                else if (widget.fedToday)
                                  Text(
                                    vi
                                        ? '✓ Đã giữ lửa hôm nay'
                                        : '✓ Lit today',
                                    style: AppText.sans(
                                      size: 10.2,
                                      weight: FontWeight.w700,
                                      color: AppColors.teal,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (widget.streakBonusXp > 0)
                        Transform.scale(
                          scale: 1.0 + pulse * 0.04,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [tier.primary, tier.secondary],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: tier.primary.withOpacity(0.32),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '+${widget.streakBonusXp} XP',
                              style: AppText.sans(
                                size: 10.8,
                                weight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Shimmering Streak Progress Bar to Next Milestone
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 6.5,
                      child: Stack(
                        children: [
                          Container(
                            color: tier.primary.withOpacity(0.14),
                          ),
                          FractionallySizedBox(
                            widthFactor: progressToNext,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    tier.primary,
                                    tier.secondary,
                                    tier.core,
                                  ],
                                  stops: [
                                    0.0,
                                    (0.45 + 0.35 * pulse).clamp(0.1, 0.9),
                                    1.0,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 4 Interactive Milestone Chips
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: milestones.map((m) {
                      final reached = streak >= m.$1;
                      final chipTier = _tierForStreak(m.$1);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7.5, vertical: 3.5),
                        decoration: BoxDecoration(
                          gradient: reached
                              ? LinearGradient(
                                  colors: [
                                    chipTier.primary.withOpacity(0.18),
                                    chipTier.secondary.withOpacity(0.12),
                                  ],
                                )
                              : null,
                          color: reached
                              ? null
                              : Colors.white.withOpacity(0.78),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: reached
                                ? chipTier.primary.withOpacity(0.65)
                                : AppColors.muted.withOpacity(0.22),
                          ),
                        ),
                        child: Text(
                          '${reached ? '✓ ' : ''}${m.$1}${vi ? 'ng' : 'd'} +${m.$2} XP',
                          style: AppText.sans(
                            size: 10.2,
                            weight: reached ? FontWeight.w800 : FontWeight.w600,
                            color:
                                reached ? chipTier.primary : AppColors.muted,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.nextMilestoneDays > 0
                              ? (vi
                                  ? 'Còn $remainingDays ngày liên tiếp nữa đạt mốc ${widget.nextMilestoneDays} ngày (+${widget.nextMilestoneBonusXp} XP/ngày)${widget.fedToday ? ' · Hôm nay đã giữ streak ✓' : ''}.'
                                  : '$remainingDays more consecutive day(s) for the ${widget.nextMilestoneDays}-day milestone (+${widget.nextMilestoneBonusXp} XP/day)${widget.fedToday ? ' · Streak kept today ✓' : ''}.')
                              : (vi
                                  ? 'Đã mở khóa mốc Streak cao nhất 30+ ngày (+80 XP thưởng mỗi lần nuôi)!'
                                  : 'Unlocked top 30+ day Streak milestone (+80 bonus XP per nurture)!'),
                          style: AppText.sans(
                            size: 10.6,
                            color: AppColors.textSoft,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: tier.primary.withOpacity(0.75),
                      ),
                    ],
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

/// Opens a TikTok-style animated Streak Celebration & Milestone Roadmap modal
/// when the user nurtures their Pet or taps the Streak banner.
Future<void> showTikTokStreakCelebrationDialog(
  BuildContext context, {
  required String petName,
  required int streakDays,
  required int bestStreak,
  required int xpGained,
  required int streakBonusXp,
  required int nextMilestoneDays,
  required int nextMilestoneBonusXp,
  required bool fedToday,
  required bool vi,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _TikTokStreakCelebrationDialog(
      petName: petName,
      streakDays: streakDays,
      bestStreak: bestStreak,
      xpGained: xpGained,
      streakBonusXp: streakBonusXp,
      nextMilestoneDays: nextMilestoneDays,
      nextMilestoneBonusXp: nextMilestoneBonusXp,
      fedToday: fedToday,
      vi: vi,
    ),
  );
}

class _TikTokStreakCelebrationDialog extends StatefulWidget {
  final String petName;
  final int streakDays;
  final int bestStreak;
  final int xpGained;
  final int streakBonusXp;
  final int nextMilestoneDays;
  final int nextMilestoneBonusXp;
  final bool fedToday;
  final bool vi;

  const _TikTokStreakCelebrationDialog({
    required this.petName,
    required this.streakDays,
    required this.bestStreak,
    required this.xpGained,
    required this.streakBonusXp,
    required this.nextMilestoneDays,
    required this.nextMilestoneBonusXp,
    required this.fedToday,
    required this.vi,
  });

  @override
  State<_TikTokStreakCelebrationDialog> createState() =>
      _TikTokStreakCelebrationDialogState();
}

class _TikTokStreakCelebrationDialogState
    extends State<_TikTokStreakCelebrationDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vi = widget.vi;
    final tier = _tierForStreak(widget.streakDays);

    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final t = _ctrl.value;
              final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 108,
                    height: 108,
                    child: CustomPaint(
                      painter: _TikTokFlamePainter(
                        t: t,
                        tier: tier,
                        active: widget.streakDays > 0,
                        celebrate: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [tier.primary, tier.secondary],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      vi ? tier.titleVi : tier.titleEn,
                      style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Transform.scale(
                    scale: 1.0 + pulse * 0.03,
                    child: Text(
                      vi
                          ? '${widget.streakDays} NGÀY STREAK!'
                          : '${widget.streakDays}-DAY STREAK!',
                      style: AppText.serif(
                        size: 26,
                        weight: FontWeight.w800,
                        color: widget.streakDays > 0
                            ? tier.primary
                            : AppColors.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.xpGained > 0
                        ? (vi
                            ? 'Pet ${widget.petName} vừa nhận +${widget.xpGained} XP${widget.streakBonusXp > 0 ? ' (gồm +${widget.streakBonusXp} XP thưởng Streak)' : ''}!'
                            : '${widget.petName} gained +${widget.xpGained} XP${widget.streakBonusXp > 0 ? ' (incl. +${widget.streakBonusXp} streak bonus)' : ''}!')
                        : (vi
                            ? 'Giữ nhịp nuôi ${widget.petName} mỗi ngày để lửa tiến hóa & tăng thưởng XP!'
                            : 'Keep nurturing ${widget.petName} daily to evolve the flame & boost XP!'),
                    textAlign: TextAlign.center,
                    style: AppText.sans(
                      size: 12.6,
                      color: AppColors.textSoft,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tier.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: tier.primary.withOpacity(0.24)),
                    ),
                    child: Column(
                      children: [
                        _tierRow('🔥 3+ ${vi ? 'ngày' : 'days'}', '+10 XP',
                            widget.streakDays >= 3, const Color(0xFFFF5E3A)),
                        _tierRow('⚡ 7+ ${vi ? 'ngày' : 'days'}', '+25 XP',
                            widget.streakDays >= 7, const Color(0xFFFE2C55)),
                        _tierRow('💜 14+ ${vi ? 'ngày' : 'days'}', '+45 XP',
                            widget.streakDays >= 14, const Color(0xFFA855F7)),
                        _tierRow('👑 30+ ${vi ? 'ngày' : 'days'}', '+80 XP',
                            widget.streakDays >= 30, const Color(0xFF9333EA)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: tier.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        vi ? 'Tuyệt vời!' : 'Awesome!',
                        style: AppText.sans(
                          size: 13.5,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tierRow(String label, String reward, bool unlocked, Color c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: AppText.sans(
              size: 12,
              weight: unlocked ? FontWeight.w800 : FontWeight.w600,
              color: unlocked ? c : AppColors.textSoft,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: unlocked ? c : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: unlocked ? c : AppColors.muted.withOpacity(0.25)),
            ),
            child: Text(
              '${unlocked ? '✓ ' : ''}$reward',
              style: AppText.sans(
                size: 10.8,
                weight: FontWeight.w800,
                color: unlocked ? Colors.white : AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TikTokFlamePainter extends CustomPainter {
  final double t;
  final _StreakVisualTier tier;
  final bool active;
  final bool celebrate;

  const _TikTokFlamePainter({
    required this.t,
    required this.tier,
    required this.active,
    this.celebrate = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final angle = t * math.pi * 2;
    final sway = active ? math.sin(angle) * (w * 0.045) : 0.0;
    final stretch = active ? 1.0 + 0.05 * math.cos(angle * 2) : 0.92;

    // Glowing backdrop aura
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          tier.primary.withOpacity(active ? (celebrate ? 0.42 : 0.30) : 0.12),
          tier.secondary.withOpacity(active ? 0.14 : 0.02),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: w * 0.52));
    canvas.drawCircle(Offset(cx, cy), w * 0.52, auraPaint);

    // Expanding burst ring during celebration
    if (celebrate && active) {
      final ringR = w * (0.28 + 0.22 * t);
      final ringPaint = Paint()
        ..color = tier.secondary.withOpacity((1.0 - t) * 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      canvas.drawCircle(Offset(cx, cy), ringR, ringPaint);
    }

    // Outer dancing flame path
    final topY = h * (0.14 / stretch);
    final botY = h * 0.84;
    final outerPath = Path()
      ..moveTo(cx + sway, topY)
      ..cubicTo(
        cx + w * 0.18,
        h * 0.34,
        cx + w * 0.34,
        h * 0.56,
        cx + w * 0.22,
        h * 0.76,
      )
      ..quadraticBezierTo(cx, botY + h * 0.08, cx - w * 0.22, h * 0.76)
      ..cubicTo(
        cx - w * 0.34,
        h * 0.56,
        cx - w * 0.18,
        h * 0.34,
        cx + sway,
        topY,
      )
      ..close();

    final outerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tier.secondary, tier.primary],
      ).createShader(Rect.fromLTWH(0, topY, w, botY - topY));
    canvas.drawPath(outerPath, outerPaint);

    // Inner bright flame core
    final corePath = Path()
      ..moveTo(cx + sway * 0.55, h * 0.42)
      ..cubicTo(
        cx + w * 0.11,
        h * 0.54,
        cx + w * 0.15,
        h * 0.68,
        cx + w * 0.09,
        h * 0.77,
      )
      ..quadraticBezierTo(cx, h * 0.83, cx - w * 0.09, h * 0.77)
      ..cubicTo(
        cx - w * 0.15,
        h * 0.68,
        cx - w * 0.11,
        h * 0.54,
        cx + sway * 0.55,
        h * 0.42,
      )
      ..close();
    canvas.drawPath(corePath, Paint()..color = tier.core);

    // Rising floating ember sparks when streak is active
    if (active) {
      for (var i = 0; i < (celebrate ? 6 : 3); i++) {
        final phase = (t + i * 0.27) % 1.0;
        final sx = cx + math.sin(phase * math.pi * 2 + i) * w * (celebrate ? 0.32 : 0.22);
        final sy = h * (0.72 - phase * 0.60);
        final r = (1.0 - phase) * (celebrate ? 3.4 : 2.1);
        canvas.drawCircle(
          Offset(sx, sy),
          r,
          Paint()..color = tier.core.withOpacity((1.0 - phase) * 0.85),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TikTokFlamePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.tier.primary != tier.primary ||
      oldDelegate.active != active;
}
