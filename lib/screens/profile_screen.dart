import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/achievement.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../services/avatar_picker.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/halo_profile_hover_card.dart';
import '../widgets/paper_background.dart';
import '../widgets/user_avatar.dart';
import 'settings_screen.dart';

/// Public Energy & Achievements showcase tab (what friends see when viewing
/// your profile). App preferences, reminders, privacy & account controls live
/// in [SettingsScreen].
class ProfileScreen extends StatelessWidget {
  final VoidCallback? onOpenSettings;
  const ProfileScreen({super.key, this.onOpenSettings});

  void _openSettings(BuildContext context) {
    if (onOpenSettings != null) {
      onOpenSettings!();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;
    final todayCheckIns = app.todayCheckIns;
    final todayAvg = getDailyEnergy(todayCheckIns);
    final currentScore = todayCheckIns.isNotEmpty
        ? (todayAvg > 0 ? todayAvg : todayCheckIns.last.score)
        : (app.checkIns.isNotEmpty ? app.checkIns.last.score : null);
    final bestScore = app.checkIns.isEmpty
        ? 0
        : app.checkIns.map((c) => c.score).reduce(math.max);
    final myScore = currentScore;
    final aura = app.showAuraFrame ? AuraFrameSpec.forScore(myScore) : null;
    final level = myScore != null && myScore > 0
        ? getLevelForScore(myScore)
        : null;
    final displayName = app.user?.name.isNotEmpty == true
        ? app.user!.name
        : (app.isGuest
            ? (vi ? 'Bạn đồng hành (Khách)' : 'Guest Companion')
            : s.profileName);
    final friendCode = app.user?.shareFriendCode ?? 'EU-GUEST1';
    final achievements = EnergyAchievement.evaluate(
      totalCheckIns: app.checkIns.length,
      streak: app.currentStreak,
      bestScore: bestScore,
    );
    final unlockedCount = achievements.where((a) => a.unlocked).length;

    return PaperBackground(
      tint: const Color(0xFFF4E6D2),
      blob: AppColors.pinkLight,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vi ? 'HỒ SƠ NĂNG LƯỢNG' : 'ENERGY PROFILE',
                        style: AppText.sans(
                          size: 11,
                          color: AppColors.lavender,
                          letterSpacing: 1.2,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        s.profileTitle,
                        style: AppText.serif(size: 26, color: AppColors.text),
                      ),
                      Text(
                        vi
                            ? 'Điểm số, vầng hào quang và thành tựu hiển thị với bạn bè'
                            : 'Energy score, Halo frame & achievements visible to friends',
                        style:
                            AppText.sans(size: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.paper.withOpacity(0.92),
                    foregroundColor: AppColors.text,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  onPressed: () => _openSettings(context),
                  icon: const Icon(Icons.settings_outlined,
                      size: 18, color: AppColors.lavender),
                  label: Text(
                    vi ? 'Cài đặt' : 'Settings',
                    style: AppText.sans(
                      size: 12.8,
                      weight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Hero Avatar Showcase Card with Halo Frame + Hover Halo Card
            Container(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              decoration: BoxDecoration(
                color: AppColors.paper.withOpacity(0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: (aura?.glowColor ?? AppColors.lavender)
                      .withOpacity(aura != null ? 0.48 : 0.2),
                  width: aura != null ? 1.6 : 1.0,
                ),
                boxShadow: aura != null
                    ? [
                        BoxShadow(
                          color: aura.glowColor.withOpacity(0.16),
                          blurRadius: 22,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                children: [
                  HaloProfileHoverCard(
                    name: displayName,
                    avatarDataUrl: app.avatarDataUrl,
                    friendCode: friendCode,
                    energyScore: myScore,
                    bestScore: bestScore > 0 ? bestScore : null,
                    streak: app.currentStreak,
                    totalCheckIns: app.checkIns.length,
                    showAuraFrame: app.showAuraFrame,
                    targetAnchor: Alignment.bottomCenter,
                    followerAnchor: Alignment.topCenter,
                    child: UserAvatar(
                      avatarDataUrl: app.avatarDataUrl,
                      size: 92,
                      showCameraBadge: true,
                      energyScore: myScore,
                      showAuraFrame: app.showAuraFrame,
                      onTap: () => _showAvatarOptionsSheet(context, vi: vi),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => _showAvatarOptionsSheet(context, vi: vi),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.canvas.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: AppColors.lavender.withOpacity(0.28)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_camera_outlined,
                              size: 13, color: AppColors.lavender),
                          const SizedBox(width: 5),
                          Text(
                            vi
                                ? 'Tải ảnh / Chụp ảnh'
                                : 'Upload / Take photo',
                            style: AppText.sans(
                              size: 11.2,
                              weight: FontWeight.w600,
                              color: AppColors.lavender,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.serif(size: 21, color: AppColors.text),
                        ),
                      ),
                      if (app.isAuthenticated) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => editDisplayNameDialog(
                              context, vi, app.user?.name ?? ''),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.lavender.withOpacity(0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.edit_rounded,
                                size: 14, color: AppColors.lavender),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      if (app.isAuthenticated)
                        GestureDetector(
                          onTap: () async {
                            await Clipboard.setData(
                                ClipboardData(text: friendCode));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  vi
                                      ? 'Đã sao chép ID kết bạn: $friendCode'
                                      : 'Copied Friend ID: $friendCode',
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.teal.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: AppColors.teal.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.qr_code_2_rounded,
                                    size: 13.5, color: AppColors.teal),
                                const SizedBox(width: 5),
                                Text(
                                  'ID: $friendCode',
                                  style: AppText.sans(
                                    size: 11.5,
                                    weight: FontWeight.w700,
                                    color: AppColors.teal,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.copy_rounded,
                                    size: 12, color: AppColors.teal),
                              ],
                            ),
                          ),
                        ),
                      if (aura != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: aura.glowColor.withOpacity(0.13),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color: aura.glowColor.withOpacity(0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(aura.icon,
                                  size: 13, color: aura.glowColor),
                              const SizedBox(width: 5),
                              Text(
                                vi ? aura.labelVi : aura.labelEn,
                                style: AppText.sans(
                                  size: 11.5,
                                  weight: FontWeight.w700,
                                  color: aura.glowColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Public Energy Metrics (visible to friends)
            Row(
              children: [
                Expanded(
                  child: _metricCard(
                    icon: Icons.auto_graph_rounded,
                    color: aura?.glowColor ?? AppColors.teal,
                    label: vi ? 'Điểm năng lượng' : 'Energy score',
                    value: myScore != null && myScore > 0 ? '$myScore' : '—',
                    sub: level != null
                        ? s.levelName(level.name)
                        : (vi ? 'Chưa ghi nhận' : 'No logs yet'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricCard(
                    icon: Icons.emoji_events_outlined,
                    color: AppColors.gold,
                    label: vi ? 'Điểm cao nhất' : 'Best score',
                    value: bestScore > 0 ? '$bestScore' : '—',
                    sub: vi
                        ? '${app.checkIns.length} lần ghi nhận'
                        : '${app.checkIns.length} check-ins',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricCard(
                    icon: Icons.local_fire_department_rounded,
                    color: AppColors.pink,
                    label: vi ? 'Chuỗi ngày' : 'Streak',
                    value: '${app.currentStreak}',
                    sub: vi ? 'ngày liên tiếp' : 'days in row',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Achievements Grid
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  (vi ? 'Thành tựu & Huy hiệu' : 'Achievements & Badges')
                      .toUpperCase(),
                  style: AppText.sans(
                    size: 11.5,
                    weight: FontWeight.w700,
                    color: AppColors.muted,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  '$unlockedCount/${achievements.length}',
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w700,
                    color: AppColors.teal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 620 ? 2 : 1;
                const spacing = 10.0;
                final itemW = cols == 1
                    ? constraints.maxWidth
                    : (constraints.maxWidth - spacing) / 2;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: achievements.map((a) {
                    return SizedBox(
                      width: itemW,
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: a.unlocked
                              ? AppColors.paper.withOpacity(0.95)
                              : AppColors.paper.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: a.unlocked
                                ? a.color.withOpacity(0.45)
                                : AppColors.muted2.withOpacity(0.16),
                            width: a.unlocked ? 1.4 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: a.unlocked
                                    ? a.color.withOpacity(0.16)
                                    : AppColors.muted2.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                a.icon,
                                size: 20,
                                color:
                                    a.unlocked ? a.color : AppColors.muted2,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    vi ? a.titleVi : a.titleEn,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.sans(
                                      size: 13.5,
                                      weight: FontWeight.w700,
                                      color: a.unlocked
                                          ? AppColors.text
                                          : AppColors.muted,
                                    ),
                                  ),
                                  Text(
                                    vi ? a.subtitleVi : a.subtitleEn,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.sans(
                                      size: 11.2,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: a.unlocked
                                    ? a.color.withOpacity(0.14)
                                    : AppColors.canvas,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                a.progressLabel,
                                style: AppText.sans(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: a.unlocked
                                      ? a.color
                                      : AppColors.muted2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 18),

            // Quick shortcut to SettingsScreen
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openSettings(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withOpacity(0.86),
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: AppColors.lavender.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.lavender.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.settings_outlined,
                            color: AppColors.lavender, size: 19),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vi
                                  ? 'Cài đặt ứng dụng & Quyền riêng tư'
                                  : 'App Settings & Privacy',
                              style: AppText.sans(
                                size: 14.5,
                                weight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            Text(
                              vi
                                  ? 'Ngôn ngữ, nhắc nhở, AI, bảo mật điểm số & sao lưu'
                                  : 'Language, reminders, AI, privacy & backup',
                              style: AppText.sans(
                                  size: 11.8, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.muted2),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required String sub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 5),
          Text(
            value,
            style: AppText.serif(
              size: 22,
              weight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.sans(
              size: 11,
              weight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          Text(
            sub,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.sans(size: 10.2, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

void _showAvatarOptionsSheet(
  BuildContext context, {
  required bool vi,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final app = ctx.watch<AppState>();
      final hasCustom = app.avatarDataUrl.isNotEmpty;
      return buildSettingsSheetShell(
        color: AppColors.lavender,
        icon: Icons.photo_camera_outlined,
        title: vi ? 'Đổi ảnh đại diện' : 'Change profile avatar',
        children: [
          Text(
            vi
                ? 'Chọn tải ảnh từ thiết bị hoặc chụp trực tiếp bằng camera để làm ảnh đại diện hồ sơ của bạn.'
                : 'Upload a picture from your device or take a photo live with your camera.',
            style: AppText.sans(
                size: 13.5, color: AppColors.textSoft, height: 1.5),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lavender,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () async {
                final appState = context.read<AppState>();
                Navigator.of(ctx).pop();
                final photo = await AvatarPickerService.showCameraCaptureDialog(
                  context,
                  vi: vi,
                );
                if (photo == null || !context.mounted) return;
                await appState.setAvatarDataUrl(photo);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      vi
                          ? 'Đã cập nhật ảnh đại diện từ camera!'
                          : 'Updated profile avatar from camera!',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.camera_alt_rounded, size: 19),
              label: Text(
                vi ? 'Chụp ảnh bằng Camera' : 'Take photo with Camera',
                style: AppText.sans(
                    size: 13.5, weight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () async {
                final appState = context.read<AppState>();
                Navigator.of(ctx).pop();
                final photo = await AvatarPickerService.pickImageFromDevice(
                  context: context,
                  vi: vi,
                );
                if (photo == null || !context.mounted) return;
                await appState.setAvatarDataUrl(photo);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      vi
                          ? 'Đã tải ảnh đại diện mới lên thành công!'
                          : 'Uploaded new profile avatar!',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.photo_library_outlined, size: 19),
              label: Text(
                vi ? 'Tải ảnh từ thiết bị' : 'Upload photo from device',
                style: AppText.sans(
                    size: 13.5, weight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
          if (hasCustom) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.pink,
                  side: BorderSide(color: AppColors.pink.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  await app.setAvatarDataUrl('');
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        vi
                            ? 'Đã đặt lại ảnh đại diện mặc định.'
                            : 'Reset to default avatar.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(
                  vi ? 'Xóa ảnh hiện tại' : 'Remove current photo',
                  style: AppText.sans(
                      size: 13.5, weight: FontWeight.w600, color: AppColors.pink),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}
