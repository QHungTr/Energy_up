import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../services/avatar_picker.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/paper_background.dart';
import '../widgets/user_avatar.dart';
import 'close_the_day.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;
    final todayCheckIns = app.todayCheckIns;
    final todayAvg = getDailyEnergy(todayCheckIns);
    final myScore = todayCheckIns.isNotEmpty
        ? (todayAvg > 0 ? todayAvg : todayCheckIns.last.score)
        : (app.checkIns.isNotEmpty ? app.checkIns.last.score : null);

    return PaperBackground(
      tint: const Color(0xFFF4E6D2),
      blob: AppColors.pinkLight,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(s.profileTitle, style: AppText.serif(size: 26, color: AppColors.text)),
                ],
              ),
            ),

            // Avatar (clickable to upload photo or take live camera picture)
            Column(
              children: [
                UserAvatar(
                  avatarDataUrl: app.avatarDataUrl,
                  size: 84,
                  showCameraBadge: true,
                  energyScore: myScore,
                  onTap: () => _showAvatarOptionsSheet(context, vi: vi),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _showAvatarOptionsSheet(context, vi: vi),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.paper.withOpacity(0.9),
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
                          vi ? 'Tải ảnh / Chụp ảnh' : 'Upload / Take photo',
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
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        app.user?.name.isNotEmpty == true
                            ? app.user!.name
                            : (app.isGuest
                                ? (vi ? 'Bạn đồng hành (Khách)' : 'Guest Companion')
                                : s.profileName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.serif(size: 19, color: AppColors.text),
                      ),
                    ),
                    if (app.isAuthenticated) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => _editDisplayName(context, vi, app.user?.name ?? ''),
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
                Text(
                  app.user?.contactLabel.isNotEmpty == true
                      ? app.user!.contactLabel
                      : (app.isGuest
                          ? (vi ? 'Lưu cục bộ trên thiết bị' : 'Saved locally on device')
                          : s.profileSince),
                  style: AppText.sans(size: 13, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Language selector
                  Text(s.profileLanguage.toUpperCase(),
                      style: AppText.sans(size: 12, color: AppColors.muted, letterSpacing: 0.9)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.paper.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: Lang.values.map((l) {
                        final active = app.lang == l;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => context.read<AppState>().setLang(l),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                gradient: active
                                    ? const LinearGradient(
                                        colors: [AppColors.lavender, AppColors.lavenderLight])
                                    : null,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(l == Lang.en ? '🇬🇧' : '🇻🇳',
                                      style: const TextStyle(fontSize: 18)),
                                  const SizedBox(width: 8),
                                  Text(l == Lang.en ? 'English' : 'Tiếng Việt',
                                      style: AppText.sans(
                                          size: 14,
                                          weight: active ? FontWeight.w600 : FontWeight.w400,
                                          color: active ? Colors.white : AppColors.muted)),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (app.isGuest) ...[
                    _section(vi ? 'Chế độ Khách' : 'Guest Mode', [
                      _Row(
                        Icons.person_outline_rounded,
                        vi ? 'Đang trải nghiệm nhanh (Khách)' : 'Exploring as Guest',
                        vi ? 'Lưu trên máy' : 'Local only',
                        AppColors.teal,
                      ),
                      _Row(
                        Icons.login_rounded,
                        vi ? 'Đăng nhập / Tạo tài khoản' : 'Sign In / Create Account',
                        '',
                        AppColors.lavender,
                        onTap: () => context.read<AppState>().logout(),
                      ),
                    ]),
                    const SizedBox(height: 16),
                  ],

                  if (app.isAuthenticated) ...[
                    _section(vi ? 'Tài khoản & Đám mây' : 'Account & Cloud', [
                      _Row(
                        Icons.cloud_sync_outlined,
                        vi ? 'Đồng bộ đám mây' : 'Cloud Sync',
                        app.syncing
                            ? (vi ? 'Đang đồng bộ...' : 'Syncing...')
                            : app.lastSyncError != null
                                ? (vi ? 'Thử lại' : 'Retry')
                                : (vi ? 'Đã bật' : 'Active'),
                        AppColors.teal,
                        onTap: app.syncing
                            ? null
                            : () async {
                                final ok = await context.read<AppState>().syncWithCloud();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? (vi
                                              ? 'Đã đồng bộ dữ liệu đám mây.'
                                              : 'Synced with Cloud.')
                                          : (vi
                                              ? 'Chưa thể đồng bộ. Kiểm tra lại kết nối máy chủ.'
                                              : 'Sync failed. Please check server connection.'),
                                    ),
                                  ),
                                );
                              },
                      ),
                      _Row(
                        Icons.logout_rounded,
                        vi ? 'Đăng xuất' : 'Sign Out',
                        '',
                        AppColors.pink,
                        onTap: () => _confirmLogout(context, vi),
                      ),
                    ]),
                    const SizedBox(height: 16),
                  ],

                  _section(s.profilePracticeSection, [
                    _Row(
                      Icons.notifications_outlined,
                      s.profileDailyReminder,
                      app.dailyReminderEnabled
                          ? app.formattedDailyReminderTime
                          : s.profileOff,
                      AppColors.lavender,
                      onTap: () => _showReminderConfigSheet(
                        context,
                        isEvening: false,
                        title: s.profileDailyReminder,
                        color: AppColors.lavender,
                      ),
                    ),
                    _Row(
                      Icons.nightlight_round,
                      s.profileEveningReflection,
                      app.eveningReflectionEnabled
                          ? app.formattedEveningReflectionTime
                          : s.profileOff,
                      AppColors.lavender2,
                      onTap: () => _showReminderConfigSheet(
                        context,
                        isEvening: true,
                        title: s.profileEveningReflection,
                        color: AppColors.lavender2,
                      ),
                    ),
                    _Row(
                      Icons.menu_book_outlined,
                      s.profileJournalPrompts,
                      app.journalPromptsEnabled ? s.profileOn : s.profileOff,
                      AppColors.tealSoft,
                      onTap: () => _showJournalPromptsSheet(
                        context,
                        title: s.profileJournalPrompts,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),

                  _section(s.profileAboutSection, [
                    _Row(
                      Icons.info_outline,
                      s.profileAboutMap,
                      '20–1000',
                      AppColors.lavender,
                      onTap: () => _showConsciousnessMapSheet(
                        context,
                        s: s,
                        vi: vi,
                      ),
                    ),
                    _Row(
                      Icons.favorite_border,
                      s.profileAcknowledgements,
                      '',
                      AppColors.pinkLight,
                      onTap: () => _showAcknowledgementsSheet(
                        context,
                        title: s.profileAcknowledgements,
                        vi: vi,
                      ),
                    ),
                    _Row(
                      Icons.shield_outlined,
                      s.profilePrivacy,
                      vi
                          ? '${app.checkIns.length} mục'
                          : '${app.checkIns.length} items',
                      AppColors.tealSoft,
                      onTap: () => _showPrivacyAndDataSheet(
                        context,
                        title: s.profilePrivacy,
                        vi: vi,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),

                  // Disclaimer
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.pinkLight.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.pinkLight.withOpacity(0.25), width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('◦ ${s.profileDisclaimerTitle.toUpperCase()}',
                            style: AppText.sans(size: 11, weight: FontWeight.w600, color: AppColors.pink, letterSpacing: 0.9)),
                        const SizedBox(height: 6),
                        Text(s.profileDisclaimerBody,
                            style: AppText.sans(size: 13, color: AppColors.textSoft, height: 1.7)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(s.profileVersion,
                        textAlign: TextAlign.center,
                        style: AppText.sans(size: 12, color: AppColors.muted3)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<_Row> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title.toUpperCase(),
            style: AppText.sans(size: 12, color: AppColors.muted, letterSpacing: 0.9)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.paper.withOpacity(0.85),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++)
                Container(
                  decoration: BoxDecoration(
                    border: i > 0
                        ? Border(top: BorderSide(color: AppColors.lavender.withOpacity(0.08)))
                        : null,
                  ),
                  child: rows[i],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String detail;
  final Color color;
  final VoidCallback? onTap;
  const _Row(this.icon, this.label, this.detail, this.color, {this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.125),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: AppText.sans(size: 15, color: AppColors.text)),
          ),
          if (detail.isNotEmpty)
            Text(detail, style: AppText.sans(size: 13, color: AppColors.muted2)),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, size: 16, color: AppColors.muted3),
        ],
      ),
    ),
    );
  }
}

/// Interactive bottom sheet to upload a photo, take a camera picture, or reset avatar.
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
      return _profileSheetShell(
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
                Navigator.of(ctx).pop();
                final photo = await AvatarPickerService.showCameraCaptureDialog(
                  context,
                  vi: vi,
                );
                if (photo == null || !context.mounted) return;
                await app.setAvatarDataUrl(photo);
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
                      size: 13, weight: FontWeight.w600, color: AppColors.pink),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Interactive bottom sheet for configuring Daily Reminder or Evening Reflection.
void _showReminderConfigSheet(
  BuildContext context, {
  required bool isEvening,
  required String title,
  required Color color,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final app = ctx.watch<AppState>();
      final vi = app.lang == Lang.vi;
      final enabled = isEvening
          ? app.eveningReflectionEnabled
          : app.dailyReminderEnabled;
      final hour =
          isEvening ? app.eveningReflectionHour : app.dailyReminderHour;
      final minute =
          isEvening ? app.eveningReflectionMinute : app.dailyReminderMinute;
      final timeStr = app.formatClock12h(hour, minute);
      final presets = isEvening
          ? const [
              (20, 0),
              (21, 0),
              (22, 0),
            ]
          : const [
              (7, 30),
              (8, 0),
              (9, 0),
              (12, 30),
            ];

      return _profileSheetShell(
        color: color,
        icon: isEvening ? Icons.nightlight_round : Icons.notifications_outlined,
        title: title,
        children: [
          Text(
            isEvening
                ? (vi
                    ? 'Khi bật, EnergyUp sẽ gửi lời mời nhẹ nhàng ở màn hình Hôm nay đúng giờ bạn chọn để khép lại ngày.'
                    : 'When enabled, EnergyUp surfaces a gentle end-of-day invitation on Today at your chosen time.')
                : (vi
                    ? 'Khi bật, EnergyUp sẽ hiện thẻ nhắc dịu dàng ở màn hình Hôm nay vào khung giờ bạn chọn nếu bạn chưa ghi nhận.'
                    : 'When enabled, EnergyUp shows a calm reminder on Today at your selected time if you have not checked in yet.'),
            style:
                AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.55),
          ),
          const SizedBox(height: 14),
          Material(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.22)),
              ),
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: color,
                value: enabled,
                onChanged: (v) async {
                  if (isEvening) {
                    await app.setEveningReflection(enabled: v);
                  } else {
                    await app.setDailyReminder(enabled: v);
                  }
                },
                title: Text(
                  vi ? 'Bật nhắc nhở tự động' : 'Enable reminder',
                  style: AppText.sans(
                      size: 14.5, weight: FontWeight.w600, color: AppColors.text),
                ),
                subtitle: Text(
                  enabled
                      ? (vi ? 'Đang hẹn lúc $timeStr' : 'Scheduled at $timeStr')
                      : (vi ? 'Hiện đang tắt' : 'Currently off'),
                  style: AppText.sans(size: 12, color: AppColors.muted),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                vi ? 'Khung giờ:' : 'Time:',
                style: AppText.sans(
                    size: 12.5, weight: FontWeight.w600, color: AppColors.muted),
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: Icon(Icons.schedule_rounded, size: 16, color: color),
                label: Text(
                  timeStr,
                  style: AppText.sans(
                      size: 13, weight: FontWeight.w600, color: AppColors.text),
                ),
                backgroundColor: color.withOpacity(0.12),
                side: BorderSide(color: color.withOpacity(0.3)),
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay(hour: hour, minute: minute),
                  );
                  if (picked == null) return;
                  if (isEvening) {
                    await app.setEveningReflection(
                      enabled: true,
                      hour: picked.hour,
                      minute: picked.minute,
                    );
                  } else {
                    await app.setDailyReminder(
                      enabled: true,
                      hour: picked.hour,
                      minute: picked.minute,
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map((p) {
              final selected = enabled && p.$1 == hour && p.$2 == minute;
              final label = app.formatClock12h(p.$1, p.$2);
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                selectedColor: color.withOpacity(0.22),
                labelStyle: AppText.sans(
                  size: 12,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? color : AppColors.textSoft,
                ),
                onSelected: (_) async {
                  if (isEvening) {
                    await app.setEveningReflection(
                        enabled: true, hour: p.$1, minute: p.$2);
                  } else {
                    await app.setDailyReminder(
                        enabled: true, hour: p.$1, minute: p.$2);
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    if (isEvening && app.todayCheckIns.length >= 3) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const CloseTheDayScreen()),
                      );
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEvening
                              ? (app.todayCheckIns.length < 3
                                  ? (vi
                                      ? 'Lời nhắc buổi tối lúc $timeStr: Hãy tick đủ ≥ 3 khoảnh khắc hôm nay để mở Chiêm nghiệm cuối ngày nhé!'
                                      : 'Evening reminder ($timeStr): Tick at least 3 moments today to unlock Evening Reflection!')
                                  : (vi
                                      ? 'Đã đến giờ chiêm nghiệm buổi tối ($timeStr)!'
                                      : 'Time for evening reflection ($timeStr)!'))
                              : (vi
                                  ? 'Nhắc nhở lúc $timeStr: Hôm nay năng lượng bên trong bạn thế nào?'
                                  : 'Reminder ($timeStr): How is your inner energy right now?'),
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    isEvening
                        ? Icons.auto_awesome_rounded
                        : Icons.notifications_active_outlined,
                    size: 17,
                    color: color,
                  ),
                  label: Text(
                    isEvening
                        ? (vi ? 'Mở chiêm nghiệm ngay' : 'Open reflection')
                        : (vi ? 'Gửi nhắc thử ngay' : 'Test reminder'),
                    style: AppText.sans(
                        size: 12.5, weight: FontWeight.w600, color: color),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: color.withOpacity(0.45)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// Interactive bottom sheet to toggle Journal Prompts across Check-In & Close Day.
void _showJournalPromptsSheet(
  BuildContext context, {
  required String title,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final app = ctx.watch<AppState>();
      final vi = app.lang == Lang.vi;
      final on = app.journalPromptsEnabled;
      final samples = vi
          ? const [
              'Điều gì vừa làm mình dao động nhiều nhất?',
              'Cơ thể mình đang nhắn nhủ điều gì lúc này?',
              'Một điều nhỏ mình biết ơn ngay lúc này là...',
            ]
          : const [
              'What shifted my energy the most just now?',
              'What is my body quietly asking for today?',
              'One small thing I feel grateful for right now is...',
            ];

      return _profileSheetShell(
        color: AppColors.teal,
        icon: Icons.menu_book_outlined,
        title: title,
        children: [
          Material(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.teal.withOpacity(0.24)),
              ),
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.teal,
                value: on,
                onChanged: (v) => app.setJournalPromptsEnabled(v),
                title: Text(
                  vi ? 'Hiện câu gợi ý khi viết nhật ký' : 'Show guided writing prompts',
                  style: AppText.sans(
                      size: 14.5, weight: FontWeight.w600, color: AppColors.text),
                ),
                subtitle: Text(
                  on
                      ? (vi
                          ? 'Đang bật ở màn Ghi nhận & Kết thúc ngày'
                          : 'Enabled in Check-In & Close Day')
                      : (vi
                          ? 'Đang tắt — khung viết để trống tối giản'
                          : 'Disabled — minimal blank journal box'),
                  style: AppText.sans(size: 12, color: AppColors.muted),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            vi ? 'Mẫu gợi ý có thể chạm để điền nhanh:' : 'Tap-to-insert prompt examples:',
            style: AppText.sans(
                size: 12, weight: FontWeight.w600, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          for (final p in samples)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.teal.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.teal.withOpacity(0.2)),
              ),
              child: Text('“$p”',
                  style: AppText.sans(size: 12.8, color: AppColors.textSoft)),
            ),
        ],
      );
    },
  );
}

/// Interactive Consciousness Map reference sheet showing Hawkins 20-1000 spectrum.
void _showConsciousnessMapSheet(
  BuildContext context, {
  required Strings s,
  required bool vi,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (_, scrollCtrl) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF4),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.lavender.withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
                color: const Color(0xFF7A5A20).withOpacity(0.14),
                blurRadius: 24,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.muted3,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.lavender.withOpacity(0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.info_outline,
                      color: AppColors.lavender, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.profileAboutMap,
                      style: AppText.serif(size: 20, color: AppColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              vi
                  ? 'Thang đo Hawkins trải từ 20 (Hổ thẹn) đến 1000 (Thuần thức). Mốc 200 (Can đảm) là ranh giới giữa co lại và mở rộng.'
                  : 'The Hawkins Map spans 20 (Shame) to 1000 (Pure Consciousness). Level 200 (Courage) marks the shift from contraction to expansion.',
              style: AppText.sans(
                  size: 13.2, color: AppColors.textSoft, height: 1.5),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                itemCount: hawkinsLevels.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) {
                  final lv = hawkinsLevels.reversed.toList()[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: lv.score == 200
                            ? AppColors.teal
                            : lv.auraOuter.withOpacity(0.28),
                        width: lv.score == 200 ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: lv.score == 1000
                                ? const Color(0xFFD6B25E)
                                : lv.auraInner,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${lv.score}',
                            textAlign: TextAlign.center,
                            style: AppText.sans(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.levelName(lv.name),
                                style: AppText.sans(
                                    size: 13.5,
                                    weight: FontWeight.w600,
                                    color: AppColors.text),
                              ),
                              Text(
                                s.levelDescription(lv.name),
                                style: AppText.sans(
                                    size: 11.5, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void _showAcknowledgementsSheet(
  BuildContext context, {
  required String title,
  required bool vi,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _profileSheetShell(
      color: AppColors.pink,
      icon: Icons.favorite_border,
      title: title,
      children: [
        Text(
          vi
              ? 'EnergyUp lấy cảm hứng từ công trình Bản đồ Ý thức của Tiến sĩ David Hawkins. Được xây dựng bằng Flutter & Three.js với lòng biết ơn dành cho tất cả những ai đang lắng nghe và chăm sóc đời sống nội tâm của chính mình. ♡'
              : 'EnergyUp is inspired by Dr. David Hawkins’ Map of Consciousness and crafted with Flutter & Three.js for everyone tending to their inner life. ♡',
          style: AppText.sans(size: 14, color: AppColors.textSoft, height: 1.6),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.pink,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    vi
                        ? 'Cảm ơn bạn đã đồng hành cùng EnergyUp mỗi ngày ♡'
                        : 'Thank you for caring for your inner journey with EnergyUp ♡',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.favorite_rounded, size: 17),
            label: Text(
              vi ? 'Gửi lời cảm ơn tới bản thân ♡' : 'Send gratitude to yourself ♡',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Interactive Privacy & Data management sheet (view stats, copy JSON backup, clear local cache).
void _showPrivacyAndDataSheet(
  BuildContext context, {
  required String title,
  required bool vi,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final app = ctx.watch<AppState>();
      return _profileSheetShell(
        color: AppColors.teal,
        icon: Icons.shield_outlined,
        title: title,
        children: [
          Text(
            vi
                ? 'Dữ liệu ghi nhận năng lượng, chiêm nghiệm và lịch sử trò chuyện AI của bạn được lưu riêng tư trên thiết bị và đồng bộ bảo mật qua tài khoản cá nhân khi đăng nhập.'
                : 'Your energy check-ins, reflections, and AI conversations stay private on your device and sync securely to your account when signed in.',
            style:
                AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.55),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.teal.withOpacity(0.22)),
            ),
            child: Column(
              children: [
                _dataStatRow(
                  vi ? 'Số lần ghi nhận năng lượng' : 'Energy check-ins',
                  '${app.checkIns.length}',
                ),
                const Divider(height: 14),
                _dataStatRow(
                  vi ? 'Chiêm nghiệm cuối ngày' : 'Daily reflections',
                  '${app.dailyReflections.length}',
                ),
                const Divider(height: 14),
                _dataStatRow(
                  vi ? 'Cuộc trò chuyện Trợ lý AI' : 'AI conversations',
                  '${app.chatConversations.length}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () async {
                final json = app.exportLocalDataJson();
                await Clipboard.setData(ClipboardData(text: json));
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      vi
                          ? 'Đã sao chép bản sao lưu JSON vào bộ nhớ tạm!'
                          : 'Copied JSON backup to clipboard!',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.copy_all_rounded, size: 18),
              label: Text(
                vi ? 'Sao chép bản sao lưu (JSON)' : 'Copy JSON Backup',
                style: AppText.sans(
                    size: 13, weight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.pink,
                side: BorderSide(color: AppColors.pink.withOpacity(0.45)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (dCtx) => AlertDialog(
                    backgroundColor: AppColors.paper,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    title: Text(
                      vi ? 'Xóa dữ liệu cục bộ?' : 'Clear local data?',
                      style: AppText.serif(size: 18, color: AppColors.text),
                    ),
                    content: Text(
                      vi
                          ? 'Thao tác này sẽ xóa toàn bộ ghi nhận, chiêm nghiệm và lịch sử trò chuyện lưu trên thiết bị này.'
                          : 'This removes check-ins, reflections, and AI chat history cached on this device.',
                      style: AppText.sans(size: 13.5, color: AppColors.textSoft),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dCtx).pop(false),
                        child: Text(vi ? 'Hủy' : 'Cancel',
                            style: AppText.sans(color: AppColors.muted)),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.pink),
                        onPressed: () => Navigator.of(dCtx).pop(true),
                        child: Text(
                          vi ? 'Xóa dữ liệu' : 'Clear',
                          style: AppText.sans(
                              weight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await app.clearLocalPracticeData();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          vi
                              ? 'Đã xóa sạch dữ liệu cục bộ trên thiết bị.'
                              : 'Local device data cleared.',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(
                vi ? 'Xóa dữ liệu trên thiết bị' : 'Clear local device data',
                style: AppText.sans(
                    size: 13, weight: FontWeight.w600, color: AppColors.pink),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _dataStatRow(String label, String value) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: AppText.sans(size: 13, color: AppColors.textSoft)),
      Text(value,
          style: AppText.sans(
              size: 13.5, weight: FontWeight.w700, color: AppColors.teal)),
    ],
  );
}

Widget _profileSheetShell({
  required Color color,
  required IconData icon,
  required String title,
  required List<Widget> children,
}) {
  return Container(
    margin: const EdgeInsets.all(12),
    padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBF4),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: color.withOpacity(0.18)),
      boxShadow: [
        BoxShadow(
            color: const Color(0xFF7A5A20).withOpacity(0.14),
            blurRadius: 24,
            offset: const Offset(0, 10)),
      ],
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.muted3,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withOpacity(0.4), width: 1.4),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: AppText.serif(size: 20, color: AppColors.text)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
}

Future<void> _confirmLogout(BuildContext context, bool vi) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        vi ? 'Đăng xuất?' : 'Sign out?',
        style: AppText.serif(size: 20, color: AppColors.text),
      ),
      content: Text(
        vi
            ? 'Dữ liệu của bạn vẫn được lưu an toàn trên tài khoản. Bạn có muốn đăng xuất khỏi thiết bị này không?'
            : 'Your data remains safely saved to your account. Do you want to sign out of this device?',
        style: AppText.sans(size: 14, color: AppColors.textSoft, height: 1.55),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            vi ? 'Hủy' : 'Cancel',
            style: AppText.sans(size: 13.5, color: AppColors.muted),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            vi ? 'Đăng xuất' : 'Sign Out',
            style: AppText.sans(
              size: 13.5,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );

  if (ok == true && context.mounted) {
    await context.read<AppState>().logout();
  }
}

Future<void> _editDisplayName(
  BuildContext context,
  bool vi,
  String currentName,
) async {
  final ctrl = TextEditingController(text: currentName);
  final result = await showDialog<String?>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        vi ? 'Đổi tên hiển thị' : 'Edit display name',
        style: AppText.serif(size: 18, color: AppColors.text),
      ),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: 80,
        textCapitalization: TextCapitalization.words,
        style: AppText.sans(size: 14, color: AppColors.text),
        decoration: InputDecoration(
          hintText: vi ? 'Nhập tên của bạn...' : 'Enter your name...',
          filled: true,
          fillColor: AppColors.canvas,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text(vi ? 'Hủy' : 'Cancel',
              style: AppText.sans(size: 13, color: AppColors.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.lavender),
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
          child: Text(vi ? 'Lưu' : 'Save',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white)),
        ),
      ],
    ),
  );
  ctrl.dispose();

  if (result == null || !context.mounted) return;
  final trimmed = result.trim();
  if (trimmed.length < 2) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vi ? 'Tên cần ít nhất 2 ký tự.' : 'Name must be at least 2 characters.',
        ),
      ),
    );
    return;
  }
  try {
    await context.read<AppState>().updateUserName(trimmed);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vi ? 'Không cập nhật được tên lúc này.' : 'Could not update name right now.',
        ),
      ),
    );
  }
}
