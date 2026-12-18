import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/friend_profile.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// Card showing the co-raised virtual Energy Pet shared with an accepted friend.
/// Evaluates honestly against BOTH users' >= 220 check-in scores before allowing
/// the Pet to grow.
class SharedEnergyPetCard extends StatelessWidget {
  final FriendProfile friend;
  final String myAvatar;
  final String myName;
  final int? myScore;
  final bool vi;
  final bool busy;
  final VoidCallback onNurture;
  final VoidCallback onRename;
  final VoidCallback? onComfortFriend;
  final VoidCallback? onAddMembers;

  const SharedEnergyPetCard({
    super.key,
    required this.friend,
    required this.myAvatar,
    required this.myName,
    this.myScore,
    required this.vi,
    this.busy = false,
    required this.onNurture,
    required this.onRename,
    this.onComfortFriend,
    this.onAddMembers,
  });

  @override
  Widget build(BuildContext context) {
    final pet = friend.pet ?? const SharedEnergyPet();
    final myDisplayScore = pet.myScore ?? myScore;
    final myOk =
        pet.myQualified220 || (myDisplayScore != null && myDisplayScore >= 220);
    final friendDisplayScore = friend.scoreHidden ? null : (pet.friendScore ?? friend.displayScore);
    final friendOk = pet.friendQualified220 ||
        (friendDisplayScore != null && friendDisplayScore >= 220);
    final bothOk = myOk && friendOk;

    final accent = bothOk
        ? (pet.level >= 4 ? const Color(0xFFE59A1A) : AppColors.teal)
        : AppColors.pink;

    // Pet physical size scales with growth level AND honest dual-220 state.
    final petDrawSize = (64.0 + (pet.level - 1) * 10.0) * (bothOk ? 1.06 : 0.96);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bothOk
              ? [
                  const Color(0xFFFFFDF7),
                  const Color(0xFFF3FAF4),
                ]
              : [
                  AppColors.paper.withOpacity(0.95),
                  const Color(0xFFFDF5F2),
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accent.withOpacity(bothOk ? 0.36 : 0.28),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.1),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      bothOk
                          ? Icons.pets_rounded
                          : Icons.verified_user_outlined,
                      size: 13.5,
                      color: accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      vi
                          ? 'PET NĂNG LƯỢNG CHUNG (LV.${pet.level})'
                          : 'SHARED ENERGY PET (LV.${pet.level})',
                      style: AppText.sans(
                        size: 10.5,
                        weight: FontWeight.w800,
                        color: accent,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: vi ? 'Đổi tên Pet' : 'Rename Pet',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onRename,
                icon: const Icon(Icons.edit_outlined,
                    size: 17, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Cute vector Energy Pet artwork sized by stage & dual score
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withOpacity(bothOk ? 0.24 : 0.14),
                      accent.withOpacity(0.03),
                    ],
                  ),
                ),
                child: Center(
                  child: SizedBox(
                    width: petDrawSize,
                    height: petDrawSize,
                    child: CustomPaint(
                      painter: _EnergyPetPainter(
                        stage: pet.stage,
                        thriving: bothOk,
                        accent: accent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.serif(
                        size: 20,
                        weight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      vi ? pet.stageVi : pet.stageEn,
                      style: AppText.sans(
                        size: 12.2,
                        weight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: pet.progress.clamp(0.05, 1.0),
                        minHeight: 8,
                        backgroundColor: AppColors.muted2.withOpacity(0.18),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${pet.xp} / ${pet.nextLevelXp} XP · ${pet.dualFedDays} ${vi ? 'ngày 220+' : '220+ days'}',
                      style: AppText.sans(
                        size: 11.2,
                        weight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildPetStreakBanner(
            streakDays: pet.streakDays,
            bestStreak: pet.bestStreak,
            streakBonusXp: pet.streakBonusXp,
            nextMilestoneDays: pet.nextMilestoneDays,
            nextMilestoneBonusXp: pet.nextMilestoneBonusXp,
            fedToday: pet.fedToday,
            vi: vi,
          ),
          const SizedBox(height: 10),

          // Dual 220+ Honest Evaluation Breakdown
          Row(
            children: [
              Expanded(
                child: _memberGateTile(
                  name: myName,
                  avatar: myAvatar,
                  score: myDisplayScore,
                  qualified: myOk,
                  hidden: false,
                  vi: vi,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _memberGateTile(
                  name: friend.name,
                  avatar: friend.avatar,
                  score: friendDisplayScore,
                  qualified: friendOk,
                  hidden: friend.scoreHidden,
                  vi: vi,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.09),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withOpacity(0.24)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  bothOk ? Icons.verified_rounded : Icons.balance_rounded,
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bothOk
                        ? (vi
                            ? 'Đánh giá rất chân thật: Cả bạn và ${friend.name} đều đạt ngưỡng 220+! Pet đủ năng lượng sạch để lớn (${pet.fedToday ? 'đã nhận +XP hôm nay' : (pet.streakBonusXp > 0 ? '+${pet.dailyPotentialXp} XP (gồm +${pet.streakBonusXp} XP Streak)' : '+${pet.dailyPotentialXp} XP sẵn sàng')}).'
                            : 'Honest check passed: Both you and ${friend.name} reached 220+! Pet grows genuinely today${pet.streakBonusXp > 0 && !pet.fedToday ? ' (+${pet.dailyPotentialXp} XP incl. +${pet.streakBonusXp} streak bonus)' : ''}.')
                        : (vi
                            ? 'Đánh giá chân thật (Ngưỡng ≥ 220): Pet chỉ lớn khi CẢ 2 cùng đạt 220 điểm trở lên để phản ánh năng lượng thật, không cộng điểm ảo.'
                            : 'Honest 220+ check: Pet only grows when BOTH friends genuinely score 220+.'),
                    style: AppText.sans(
                      size: 11.6,
                      color: AppColors.textSoft,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        bothOk ? AppColors.teal : AppColors.muted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: busy ? null : onNurture,
                  icon: const Icon(Icons.auto_awesome_rounded,
                      size: 16, color: Colors.white),
                  label: Text(
                    pet.fedToday
                        ? (vi ? 'Đã chăm sóc hôm nay' : 'Nurtured today')
                        : (vi ? 'Nuôi Pet (Chuẩn 220+)' : 'Nurture Pet (220+)'),
                    style: AppText.sans(
                      size: 12.5,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              if (!friendOk && onComfortFriend != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.pink,
                    side: BorderSide(color: AppColors.pink.withOpacity(0.45)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  onPressed: busy ? null : onComfortFriend,
                  icon: const Icon(Icons.favorite_rounded,
                      size: 15, color: AppColors.pink),
                  label: Text(
                    vi ? 'An ủi' : 'Comfort',
                    style: AppText.sans(
                      size: 12.2,
                      weight: FontWeight.w700,
                      color: AppColors.pink,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (onAddMembers != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.lavender,
                  side: BorderSide(color: AppColors.lavender.withOpacity(0.42)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                ),
                onPressed: busy ? null : onAddMembers,
                icon: const Icon(Icons.group_add_rounded,
                    size: 16, color: AppColors.lavender),
                label: Text(
                  vi
                      ? 'Thêm bạn cùng nuôi Pet (2–10 người)'
                      : 'Add friends to co-raise Pet (2–10)',
                  style: AppText.sans(
                    size: 12.2,
                    weight: FontWeight.w700,
                    color: AppColors.lavender,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _memberGateTile({
    required String name,
    required String avatar,
    required int? score,
    required bool qualified,
    required bool hidden,
    required bool vi,
  }) {
    final c = qualified ? AppColors.teal : AppColors.pink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.28)),
      ),
      child: Row(
        children: [
          UserAvatar(
            avatarDataUrl: avatar,
            fallbackName: name,
            size: 32,
            energyScore: hidden ? null : score,
            showAuraFrame: false,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 11.5,
                    weight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                Text(
                  hidden
                      ? (qualified
                          ? (vi ? 'Đạt 220+ ✓' : '220+ ✓')
                          : (vi ? 'Chưa đủ 220' : '< 220'))
                      : (score != null && score > 0
                          ? '$score ${qualified ? '✓ (220+)' : '(< 220)'}'
                          : (vi ? 'Chưa ghi nhận' : 'No log')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 10.8,
                    weight: FontWeight.w700,
                    color: c,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Multi-friend Group Energy Pet card supporting 2 to 10 members with
/// honest >= 220 group verification.
class GroupEnergyPetCard extends StatelessWidget {
  final GroupEnergyPet group;
  final bool vi;
  final bool busy;
  final VoidCallback onNurture;
  final VoidCallback onRename;
  final VoidCallback? onAddMembers;
  final ValueChanged<String>? onRemoveMember;

  const GroupEnergyPetCard({
    super.key,
    required this.group,
    required this.vi,
    this.busy = false,
    required this.onNurture,
    required this.onRename,
    this.onAddMembers,
    this.onRemoveMember,
  });

  @override
  Widget build(BuildContext context) {
    final ok = group.allQualified220;
    final accent = ok
        ? (group.level >= 4 ? const Color(0xFFE59A1A) : AppColors.teal)
        : AppColors.pink;
    final petDrawSize = (66.0 + (group.level - 1) * 10.0) * (ok ? 1.08 : 0.96);
    final canAddMore = group.members.length < group.maxMembers;
    final canRemove = group.members.length > group.minMembers;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: ok
              ? const [Color(0xFFFFFDF7), Color(0xFFF3FAF4)]
              : [AppColors.paper.withOpacity(0.95), const Color(0xFFFDF5F2)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accent.withOpacity(ok ? 0.36 : 0.28),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.groups_rounded, size: 14, color: accent),
                    const SizedBox(width: 5),
                    Text(
                      vi
                          ? 'NHÓM PET (${group.members.length}/${group.maxMembers} · Tối thiểu ${group.minMembers})'
                          : 'GROUP PET (${group.members.length}/${group.maxMembers} · Min ${group.minMembers})',
                      style: AppText.sans(
                        size: 10.4,
                        weight: FontWeight.w800,
                        color: accent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: vi ? 'Đổi tên Pet' : 'Rename Pet',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onRename,
                icon: const Icon(Icons.edit_outlined,
                    size: 17, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withOpacity(ok ? 0.24 : 0.14),
                      accent.withOpacity(0.03),
                    ],
                  ),
                ),
                child: Center(
                  child: SizedBox(
                    width: petDrawSize,
                    height: petDrawSize,
                    child: CustomPaint(
                      painter: _EnergyPetPainter(
                        stage: group.stage,
                        thriving: ok,
                        accent: accent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.serif(
                        size: 20,
                        weight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      vi ? group.stageVi : group.stageEn,
                      style: AppText.sans(
                        size: 12,
                        weight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: group.progress.clamp(0.05, 1.0),
                        minHeight: 8,
                        backgroundColor: AppColors.muted2.withOpacity(0.18),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Lv.${group.level} · ${group.xp}/${group.nextLevelXp} XP · ${group.dualFedDays} ${vi ? 'ngày 220+' : '220+ days'}',
                      style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildPetStreakBanner(
            streakDays: group.streakDays,
            bestStreak: group.bestStreak,
            streakBonusXp: group.streakBonusXp,
            nextMilestoneDays: group.nextMilestoneDays,
            nextMilestoneBonusXp: group.nextMilestoneBonusXp,
            fedToday: group.fedToday,
            vi: vi,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: group.members.map((m) {
              final mc = m.qualified220 ? AppColors.teal : AppColors.pink;
              return Container(
                padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.84),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: mc.withOpacity(0.32)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UserAvatar(
                      avatarDataUrl: m.avatar,
                      fallbackName: m.name,
                      size: 22,
                      showAuraFrame: false,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${m.name} · ${m.scoreHidden ? (m.qualified220 ? '220+ ✓' : '<220') : (m.score != null && m.score! > 0 ? '${m.score}${m.qualified220 ? '✓' : ''}' : '—')}',
                      style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: mc,
                      ),
                    ),
                    if (canRemove && !m.isSelf && onRemoveMember != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: busy ? null : () => onRemoveMember!(m.id),
                        child: const Icon(Icons.close_rounded,
                            size: 13, color: AppColors.muted),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ok ? AppColors.teal : AppColors.muted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: busy ? null : onNurture,
                  icon: const Icon(Icons.auto_awesome_rounded,
                      size: 16, color: Colors.white),
                  label: Text(
                    group.fedToday
                        ? (vi ? 'Nhóm đã nuôi hôm nay' : 'Fed today')
                        : (vi ? 'Nuôi Pet nhóm (220+)' : 'Nurture group (220+)'),
                    style: AppText.sans(
                      size: 12.2,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              if (canAddMore && onAddMembers != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.lavender,
                    side: BorderSide(color: AppColors.lavender.withOpacity(0.42)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 10),
                  ),
                  onPressed: busy ? null : onAddMembers,
                  icon: const Icon(Icons.person_add_alt_1_rounded,
                      size: 15, color: AppColors.lavender),
                  label: Text(
                    vi ? '+ Thêm bạn' : '+ Add',
                    style: AppText.sans(
                      size: 12,
                      weight: FontWeight.w700,
                      color: AppColors.lavender,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EnergyPetPainter extends CustomPainter {
  final String stage;
  final bool thriving;
  final Color accent;

  const _EnergyPetPainter({
    required this.stage,
    required this.thriving,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    // Ground soft shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.90),
        width: w * 0.62,
        height: h * 0.11,
      ),
      Paint()..color = accent.withOpacity(0.18),
    );

    if (stage == 'egg') {
      final eggRect = Rect.fromCenter(
        center: Offset(cx, cy * 1.04),
        width: w * 0.62,
        height: h * 0.74,
      );
      canvas.drawOval(
        eggRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF5CC), Color(0xFFF3C677)],
          ).createShader(eggRect),
      );
      final crackPaint = Paint()
        ..color = Colors.white.withOpacity(0.85)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final p = Path()
        ..moveTo(cx - w * 0.14, cy * 0.95)
        ..lineTo(cx - w * 0.04, cy * 1.04)
        ..lineTo(cx + w * 0.05, cy * 0.94)
        ..lineTo(cx + w * 0.15, cy * 1.02);
      canvas.drawPath(p, crackPaint);
      return;
    }

    // Wings / Flame Aura for Lv4 Guardian & Lv5 Phoenix
    if (stage == 'guardian' || stage == 'phoenix') {
      final wingColor = stage == 'phoenix'
          ? const Color(0xFFFFB74D)
          : const Color(0xFFFFD54F);
      final wingPaint = Paint()..color = wingColor.withOpacity(0.85);
      final leftWing = Path()
        ..moveTo(cx - w * 0.22, cy)
        ..quadraticBezierTo(cx - w * 0.50, cy - h * 0.26, cx - w * 0.44, cy + h * 0.14)
        ..close();
      final rightWing = Path()
        ..moveTo(cx + w * 0.22, cy)
        ..quadraticBezierTo(cx + w * 0.50, cy - h * 0.26, cx + w * 0.44, cy + h * 0.14)
        ..close();
      canvas.drawPath(leftWing, wingPaint);
      canvas.drawPath(rightWing, wingPaint);
    }

    // Ears for Fox / Guardian / Phoenix crest
    if (stage == 'fox' || stage == 'guardian') {
      final earPaint = Paint()
        ..color = stage == 'guardian'
            ? const Color(0xFFF4A940)
            : const Color(0xFFE9965B);
      final earL = Path()
        ..moveTo(cx - w * 0.26, cy - h * 0.14)
        ..lineTo(cx - w * 0.34, cy - h * 0.40)
        ..lineTo(cx - w * 0.08, cy - h * 0.24)
        ..close();
      final earR = Path()
        ..moveTo(cx + w * 0.26, cy - h * 0.14)
        ..lineTo(cx + w * 0.34, cy - h * 0.40)
        ..lineTo(cx + w * 0.08, cy - h * 0.24)
        ..close();
      canvas.drawPath(earL, earPaint);
      canvas.drawPath(earR, earPaint);
    }

    // Main cute rounded creature body
    final bodyColors = switch (stage) {
      'phoenix' => const [Color(0xFFFFE082), Color(0xFFFF7043)],
      'guardian' => const [Color(0xFFFFF1A8), Color(0xFFE59A1A)],
      'fox' => const [Color(0xFFFFD3A5), Color(0xFFE9965B)],
      _ => const [Color(0xFFD2F0C8), Color(0xFF68B684)],
    };
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, cy + h * 0.08),
      width: w * 0.66,
      height: h * 0.60,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(w * 0.33)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bodyColors,
        ).createShader(bodyRect),
    );

    // Sprout leaf on top for sprout or halo ring for guardian/phoenix
    if (stage == 'sprout') {
      final stem = Paint()
        ..color = const Color(0xFF3E8E59)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx, cy - h * 0.22),
        Offset(cx, cy - h * 0.36),
        stem,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - w * 0.09, cy - h * 0.38),
          width: w * 0.16,
          height: h * 0.09,
        ),
        Paint()..color = const Color(0xFF5E9E72),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + w * 0.09, cy - h * 0.36),
          width: w * 0.15,
          height: h * 0.085,
        ),
        Paint()..color = const Color(0xFF81C784),
      );
    } else if (stage == 'phoenix' || stage == 'guardian') {
      // Sunbeam crown ring
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy - h * 0.34),
          width: w * 0.34,
          height: h * 0.09,
        ),
        Paint()
          ..color = const Color(0xFFFFE082)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }

    // Cute Eyes + Cheeks + Smile (thriving happy eyes vs gentle sleepy eyes)
    final eyePaint = Paint()..color = const Color(0xFF3E322A);
    final eyeY = cy + h * 0.04;
    if (thriving) {
      // Happy crescent arcs
      final happyStroke = Paint()
        ..color = const Color(0xFF3E322A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx - w * 0.13, eyeY), width: 10, height: 8),
        math.pi,
        math.pi,
        false,
        happyStroke,
      );
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx + w * 0.13, eyeY), width: 10, height: 8),
        math.pi,
        math.pi,
        false,
        happyStroke,
      );
    } else {
      canvas.drawCircle(Offset(cx - w * 0.13, eyeY), 3.1, eyePaint);
      canvas.drawCircle(Offset(cx + w * 0.13, eyeY), 3.1, eyePaint);
    }

    // Rosy cheeks
    final cheekPaint = Paint()..color = const Color(0xFFFF8A80).withOpacity(0.5);
    canvas.drawCircle(Offset(cx - w * 0.21, cy + h * 0.11), 4.2, cheekPaint);
    canvas.drawCircle(Offset(cx + w * 0.21, cy + h * 0.11), 4.2, cheekPaint);

    // Smile
    final mouthPaint = Paint()
      ..color = const Color(0xFF3E322A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, cy + h * 0.13), width: 12, height: 8),
      0,
      math.pi,
      false,
      mouthPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _EnergyPetPainter oldDelegate) =>
      oldDelegate.stage != stage ||
      oldDelegate.thriving != thriving ||
      oldDelegate.accent != accent;
}

Widget _buildPetStreakBanner({
  required int streakDays,
  required int bestStreak,
  required int streakBonusXp,
  required int nextMilestoneDays,
  required int nextMilestoneBonusXp,
  required bool fedToday,
  required bool vi,
}) {
  const milestones = <(int days, int bonus)>[
    (3, 10),
    (7, 25),
    (14, 45),
    (30, 80),
  ];
  final hasStreak = streakDays > 0;
  final flameColor = streakDays >= 30
      ? const Color(0xFF9C27B0)
      : (streakDays >= 7
          ? const Color(0xFFE65100)
          : (hasStreak ? const Color(0xFFF59E0B) : AppColors.muted));

  final remainingDays =
      nextMilestoneDays > 0 ? math.max(0, nextMilestoneDays - streakDays) : 0;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: hasStreak
            ? [
                flameColor.withOpacity(0.11),
                const Color(0xFFFFF8E7),
              ]
            : [
                AppColors.canvas.withOpacity(0.75),
                AppColors.paper.withOpacity(0.85),
              ],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: flameColor.withOpacity(hasStreak ? 0.35 : 0.2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color: flameColor,
            ),
            const SizedBox(width: 5),
            Text(
              vi
                  ? 'Streak nuôi Pet: $streakDays ngày'
                  : 'Pet Nurture Streak: $streakDays day${streakDays == 1 ? '' : 's'}',
              style: AppText.sans(
                size: 11.6,
                weight: FontWeight.w800,
                color: hasStreak ? flameColor : AppColors.textSoft,
              ),
            ),
            if (bestStreak > streakDays && bestStreak > 0) ...[
              const SizedBox(width: 6),
              Text(
                vi ? '(Kỷ lục $bestStreak)' : '(Best $bestStreak)',
                style: AppText.sans(
                  size: 10.4,
                  weight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
            ],
            const Spacer(),
            if (streakBonusXp > 0)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: flameColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+$streakBonusXp XP',
                  style: AppText.sans(
                    size: 10.2,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: milestones.map((m) {
            final reached = streakDays >= m.$1;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: reached
                    ? flameColor.withOpacity(0.16)
                    : Colors.white.withOpacity(0.75),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: reached
                      ? flameColor.withOpacity(0.55)
                      : AppColors.muted.withOpacity(0.22),
                ),
              ),
              child: Text(
                '${reached ? '✓ ' : ''}${m.$1}${vi ? 'ng' : 'd'} +${m.$2} XP',
                style: AppText.sans(
                  size: 10,
                  weight: reached ? FontWeight.w800 : FontWeight.w600,
                  color: reached ? flameColor : AppColors.muted,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 5),
        Text(
          nextMilestoneDays > 0
              ? (vi
                  ? 'Còn $remainingDays ngày liên tiếp nữa đạt mốc $nextMilestoneDays ngày (+$nextMilestoneBonusXp XP/ngày)${fedToday ? ' · Hôm nay đã giữ streak ✓' : ''}.'
                  : '$remainingDays more consecutive day(s) for the $nextMilestoneDays-day milestone (+$nextMilestoneBonusXp XP/day)${fedToday ? ' · Streak kept today ✓' : ''}.')
              : (vi
                  ? 'Đã mở khóa mốc Streak cao nhất 30+ ngày (+80 XP thưởng mỗi lần nuôi)!'
                  : 'Unlocked top 30+ day Streak milestone (+80 bonus XP per nurture)!'),
          style: AppText.sans(
            size: 10.6,
            color: AppColors.textSoft,
            height: 1.35,
          ),
        ),
      ],
    ),
  );
}
