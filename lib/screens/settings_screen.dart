import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/face_ai_camera_dialog.dart';
import '../widgets/paper_background.dart';
import 'close_the_day.dart';

/// Dedicated Settings screen housing Language, Account & Cloud Sync, Practice
/// Reminders, AI Voice / Haptics / Aura Frame preferences, Friend Privacy,
/// Backup & Local Data management, and About EnergyUp.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = s.lang == Lang.vi;

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: PaperBackground(
        tint: const Color(0xFFF4E6D2),
        blob: AppColors.lavenderLight,
        child: SafeArea(
          bottom: canPop,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 20,
              14,
              MediaQuery.sizeOf(context).width < 600 ? 16 : 20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                children: [
                  if (canPop) ...[
                    IconButton(
                      tooltip: vi ? 'Quay lại' : 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 20, color: AppColors.text),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vi ? 'TÙY CHỈNH ỨNG DỤNG' : 'PREFERENCES',
                          style: AppText.sans(
                            size: 11,
                            color: AppColors.lavender,
                            letterSpacing: 1.1,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          vi ? 'Cài đặt' : 'Settings',
                          style: AppText.serif(size: 25, color: AppColors.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Language selector
              Text(
                s.profileLanguage.toUpperCase(),
                style: AppText.sans(
                    size: 12, color: AppColors.muted, letterSpacing: 0.9),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.88),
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
                                ? const LinearGradient(colors: [
                                    AppColors.lavender,
                                    AppColors.lavenderLight
                                  ])
                                : null,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(l == Lang.en ? '🇬🇧' : '🇻🇳',
                                      style: const TextStyle(fontSize: 18)),
                                  const SizedBox(width: 8),
                                  Text(
                                    l == Lang.en ? 'English' : 'Tiếng Việt',
                                    style: AppText.sans(
                                      size: 14,
                                      weight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color:
                                          active ? Colors.white : AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 18),

              // Account & Cloud or Guest Mode
              if (app.isGuest) ...[
                _section(vi ? 'Chế độ Khách' : 'Guest Mode', [
                  _SettingsRow(
                    Icons.person_outline_rounded,
                    vi ? 'Đang trải nghiệm nhanh (Khách)' : 'Exploring as Guest',
                    vi ? 'Lưu trên máy' : 'Local only',
                    AppColors.teal,
                  ),
                  _SettingsRow(
                    Icons.login_rounded,
                    vi ? 'Đăng nhập / Tạo tài khoản' : 'Sign In / Create Account',
                    '',
                    AppColors.lavender,
                    onTap: () async {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                      await app.logout();
                    },
                  ),
                ]),
                const SizedBox(height: 16),
              ],

              if (app.isAuthenticated) ...[
                _section(vi ? 'Tài khoản & Đám mây' : 'Account & Cloud', [
                  _SettingsRow(
                    Icons.badge_outlined,
                    vi ? 'Tên người dùng & Họ tên' : 'Username & Full name',
                    '${app.user?.displayUsername ?? ''} · ${app.user?.displayFullName ?? ''}',
                    AppColors.lavender,
                    onTap: () => editDisplayNameDialog(
                      context,
                      vi,
                      app.user?.displayFullName ?? '',
                      currentFirstName: app.user?.displayUsername ?? '',
                    ),
                  ),
                  _SettingsRow(
                    Icons.qr_code_2_rounded,
                    vi ? 'ID kết bạn của bạn' : 'Your Friend ID',
                    app.user?.shareFriendCode ?? '',
                    AppColors.teal,
                    onTap: () async {
                      final code = app.user!.shareFriendCode;
                      await Clipboard.setData(ClipboardData(text: code));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            vi
                                ? 'Đã sao chép ID kết bạn: $code'
                                : 'Copied Friend ID: $code',
                          ),
                        ),
                      );
                    },
                  ),
                  _SettingsRow(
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
                            final ok =
                                await context.read<AppState>().syncWithCloud();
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
                  _SettingsRow(
                    Icons.logout_rounded,
                    vi ? 'Đăng xuất' : 'Sign Out',
                    '',
                    AppColors.pink,
                    onTap: () => _confirmLogout(context, vi),
                  ),
                ]),
                const SizedBox(height: 16),
              ],

              // Notifications & Practice
              _section(
                vi
                    ? 'Thông báo Điện thoại & Máy tính'
                    : 'Mobile & Desktop Notifications',
                [
                  _SettingsSwitchRow(
                    icon: Icons.notifications_active_outlined,
                    label: vi
                        ? 'Nhắc chào hỏi & ghi nhận trạng thái'
                        : 'Check-in greeting reminders',
                    subtitle: vi
                        ? 'Hỏi thăm "Hôm nay bạn thế nào?" trên điện thoại & máy tính'
                        : 'Friendly check-in prompts on mobile & desktop',
                    color: AppColors.teal,
                    value: app.deviceNotificationsEnabled,
                    onChanged: (v) => app.setDeviceNotificationsEnabled(v),
                  ),
                  _SettingsSwitchRow(
                    icon: Icons.volunteer_activism_outlined,
                    label: vi
                        ? 'Thông báo bạn bè năng lượng thấp'
                        : 'Low-energy friend comfort alerts',
                    subtitle: vi
                        ? 'Báo ngay khi bạn bè dưới ngưỡng 200 để kịp gửi lời an ủi'
                        : 'Alert when a friend drops below 200 so you can cheer them up',
                    color: AppColors.pink,
                    value: app.friendLowEnergyAlertsEnabled,
                    onChanged: (v) => app.setFriendLowEnergyAlertsEnabled(v),
                  ),
                  _SettingsRow(
                    Icons.phonelink_ring_rounded,
                    vi
                        ? 'Quyền thông báo thiết bị (OS/Trình duyệt)'
                        : 'Device / Browser notification permission',
                    app.browserNotificationPermission == 'granted'
                        ? (vi ? 'Đã bật' : 'Granted')
                        : app.browserNotificationPermission == 'denied'
                            ? (vi ? 'Đang chặn' : 'Blocked')
                            : (vi ? 'Chạm để bật' : 'Tap to enable'),
                    AppColors.lavender,
                    onTap: () async {
                      final status =
                          await app.requestDeviceNotificationPermission();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            status == 'granted'
                                ? (vi
                                    ? 'Đã bật thông báo trên thiết bị thành công!'
                                    : 'Device notifications enabled!')
                                : (vi
                                    ? 'Thiết bị chưa cấp quyền thông báo (trên iPhone: Cài đặt → EnergyUp → Thông báo) — thông báo nổi trong ứng dụng vẫn hoạt động.'
                                    : 'OS permission not granted (on iPhone: Settings → EnergyUp → Notifications) — in-app floating notifications remain active.'),
                          ),
                        ),
                      );
                    },
                  ),
                  _SettingsRow(
                    Icons.waving_hand_outlined,
                    vi
                        ? 'Gửi thử thông báo chào hỏi'
                        : 'Preview check-in greeting notification',
                    vi ? 'Thử ngay' : 'Test',
                    AppColors.teal,
                    onTap: () {
                      app.triggerGreetingCheckInNotification(force: true);
                    },
                  ),
                  _SettingsRow(
                    Icons.favorite_outline_rounded,
                    vi
                        ? 'Gửi thử thông báo bạn bè năng lượng thấp'
                        : 'Preview low-energy friend alert',
                    vi ? 'Thử ngay' : 'Test',
                    AppColors.pink,
                    onTap: () {
                      app.triggerTestFriendLowNotification();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _section(s.profilePracticeSection, [
                _SettingsRow(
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
                _SettingsRow(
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
                _SettingsRow(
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

              // Experience & AI Companion settings
              _section(
                vi ? 'Trải nghiệm & Trợ lý AI' : 'Experience & AI Companion',
                [
                  _TextSizeSettingsRow(
                    vi: vi,
                    currentScale: app.textScale,
                    onChanged: (v) => app.setTextScale(v),
                  ),
                  _SettingsSwitchRow(
                    icon: Icons.volume_up_outlined,
                    label: vi
                        ? 'Tự động phát giọng nói AI'
                        : 'Auto-speak AI Doctor',
                    subtitle: vi
                        ? 'Tự động đọc câu trả lời khi trò chuyện'
                        : 'Speak replies aloud automatically',
                    color: AppColors.teal,
                    value: app.autoSpeakEnabled,
                    onChanged: (v) => app.setAutoSpeakEnabled(v),
                  ),
                  _SettingsSwitchRow(
                    icon: Icons.vibration_rounded,
                    label: vi ? 'Rung phản hồi (Haptics)' : 'Haptic feedback',
                    subtitle: vi
                        ? 'Rung nhẹ khi trượt thanh điều hướng kính'
                        : 'Subtle vibration when sliding Glass dock',
                    color: AppColors.gold,
                    value: app.hapticsEnabled,
                    onChanged: (v) => app.setHapticsEnabled(v),
                  ),
                  _SettingsSwitchRow(
                    icon: Icons.auto_awesome_outlined,
                    label: vi
                        ? 'Vầng hào quang Avatar'
                        : 'Avatar Halo Frame',
                    subtitle: vi
                        ? 'Phát sáng viền theo thang điểm Hawkins'
                        : 'Glow avatar border from energy score',
                    color: AppColors.lavender,
                    value: app.showAuraFrame,
                    onChanged: (v) => app.setShowAuraFrame(v),
                  ),
                  _SettingsRow(
                    Icons.face_retouching_natural_rounded,
                    vi
                        ? 'Hiệu chuẩn khuôn mặt (AI Face)'
                        : 'Face AI Calibration',
                    app.faceCalibrated
                        ? (vi ? 'Đã hiệu chuẩn' : 'Calibrated')
                        : (vi ? 'Chưa hiệu chuẩn' : 'Not set'),
                    AppColors.teal,
                    onTap: () => showFaceAiCalibrationDialog(
                      context,
                      vi: vi,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Privacy & Data
              _section(
                vi ? 'Quyền riêng tư & Dữ liệu' : 'Privacy & Data',
                [
                  _SettingsSwitchRow(
                    icon: Icons.visibility_outlined,
                    label: vi
                        ? 'Chia sẻ điểm với bạn bè'
                        : 'Share score with friends',
                    subtitle: vi
                        ? 'Cho phép bạn bè xem điểm & vầng hào quang'
                        : 'Let friends see your score & Halo frame',
                    color: AppColors.teal,
                    value: app.shareScoreWithFriends,
                    onChanged: (v) => app.setShareScoreWithFriends(v),
                  ),
                  _SettingsRow(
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
                ],
              ),
              const SizedBox(height: 16),

              // About EnergyUp
              _section(s.profileAboutSection, [
                _SettingsRow(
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
                _SettingsRow(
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
              ]),
              const SizedBox(height: 16),

              // Disclaimer
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.pinkLight.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.pinkLight.withOpacity(0.25), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '◦ ${s.profileDisclaimerTitle.toUpperCase()}',
                      style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: AppColors.pink,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.profileDisclaimerBody,
                      style: AppText.sans(
                          size: 13, color: AppColors.textSoft, height: 1.7),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  s.profileVersion,
                  textAlign: TextAlign.center,
                  style: AppText.sans(size: 12, color: AppColors.muted3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style:
              AppText.sans(size: 12, color: AppColors.muted, letterSpacing: 0.9),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.paper.withOpacity(0.88),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++)
                Container(
                  decoration: BoxDecoration(
                    border: i > 0
                        ? Border(
                            top: BorderSide(
                              color: AppColors.lavender.withOpacity(0.08),
                            ),
                          )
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

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String detail;
  final Color color;
  final VoidCallback? onTap;
  const _SettingsRow(this.icon, this.label, this.detail, this.color,
      {this.onTap});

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
              child: Text(label,
                  style: AppText.sans(size: 14.5, color: AppColors.text)),
            ),
            if (detail.isNotEmpty) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppText.sans(size: 12.8, color: AppColors.muted2),
                ),
              ),
            ],
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.muted3),
          ],
        ),
      ),
    );
  }
}

class _TextSizeSettingsRow extends StatelessWidget {
  final bool vi;
  final double currentScale;
  final ValueChanged<double> onChanged;

  const _TextSizeSettingsRow({
    required this.vi,
    required this.currentScale,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final options = <(String, double)>[
      (vi ? 'Nhỏ' : 'Small', 0.90),
      (vi ? 'Vừa' : 'Normal', 1.00),
      (vi ? 'Lớn' : 'Large', 1.12),
      (vi ? 'Rất lớn' : 'XL', 1.24),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.lavender.withOpacity(0.125),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.text_fields_rounded,
                    size: 18, color: AppColors.lavender),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vi ? 'Cỡ chữ (Text Size)' : 'Text Size',
                      style: AppText.sans(size: 14.5, color: AppColors.text),
                    ),
                    Text(
                      vi
                          ? 'Điều chỉnh kích thước chữ dễ đọc toàn ứng dụng'
                          : 'Adjust text readability across the app',
                      style: AppText.sans(size: 11.8, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((opt) {
              final selected = (currentScale - opt.$2).abs() < 0.04;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => onChanged(opt.$2),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.lavender
                            : AppColors.canvas.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? AppColors.lavender
                              : AppColors.lavender.withOpacity(0.22),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          opt.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                            size: 12,
                            weight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? Colors.white : AppColors.textSoft,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppText.sans(size: 14.5, color: AppColors.text)),
                Text(subtitle,
                    style: AppText.sans(size: 11.8, color: AppColors.muted)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeColor: color,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

Widget buildSettingsSheetShell({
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
          offset: const Offset(0, 10),
        ),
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
                borderRadius: BorderRadius.circular(2),
              ),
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
          ? const [(20, 0), (21, 0), (22, 0)]
          : const [(7, 30), (8, 0), (9, 0), (12, 30)];

      return buildSettingsSheetShell(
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
            style: AppText.sans(
                size: 13.5, color: AppColors.textSoft, height: 1.55),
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
                      size: 14.5,
                      weight: FontWeight.w600,
                      color: AppColors.text),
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
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: AppColors.muted),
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

      return buildSettingsSheetShell(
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
                  vi
                      ? 'Hiện câu gợi ý khi viết nhật ký'
                      : 'Show guided writing prompts',
                  style: AppText.sans(
                      size: 14.5,
                      weight: FontWeight.w600,
                      color: AppColors.text),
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
            vi
                ? 'Mẫu gợi ý có thể chạm để điền nhanh:'
                : 'Tap-to-insert prompt examples:',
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
              offset: const Offset(0, 10),
            ),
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
    builder: (ctx) => buildSettingsSheetShell(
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
              vi
                  ? 'Gửi lời cảm ơn tới bản thân ♡'
                  : 'Send gratitude to yourself ♡',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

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
      return buildSettingsSheetShell(
        color: AppColors.teal,
        icon: Icons.shield_outlined,
        title: title,
        children: [
          Text(
            vi
                ? 'Sự riêng tư của bạn luôn được đặt lên hàng đầu. Mọi ghi nhận cảm xúc, nhật ký và tâm sự của bạn được bảo vệ riêng tư và bạn luôn toàn quyền kiểm soát.'
                : 'Your privacy always comes first. Your emotional check-ins, reflections, and personal notes stay private and under your full control.',
            style: AppText.sans(
                size: 13.5, color: AppColors.textSoft, height: 1.55),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.teal.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.teal.withOpacity(0.24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _privacyPromiseRow(
                  Icons.lock_outline_rounded,
                  vi
                      ? 'Nhật ký & Trợ lý AI thuộc về riêng bạn, không công khai.'
                      : 'Your journal & AI chats remain strictly private.',
                ),
                const SizedBox(height: 8),
                _privacyPromiseRow(
                  Icons.no_photography_outlined,
                  vi
                      ? 'Quét khuôn mặt bằng Camera chỉ xử lý trên máy, không lưu hay gửi ảnh.'
                      : 'Camera expression scan runs locally on-device — no photos are saved or uploaded.',
                ),
                const SizedBox(height: 8),
                _privacyPromiseRow(
                  Icons.group_outlined,
                  vi
                      ? 'Chỉ bạn mới quyết định việc chia sẻ điểm năng lượng với bạn bè.'
                      : 'Only you choose whether friends can see your energy score.',
                ),
              ],
            ),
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

Widget _privacyPromiseRow(IconData icon, String text) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: AppColors.teal),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          text,
          style: AppText.sans(
            size: 12.6,
            color: AppColors.textSoft,
            height: 1.4,
          ),
        ),
      ),
    ],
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
    Navigator.of(context).popUntil((r) => r.isFirst);
    await context.read<AppState>().logout();
  }
}

Future<void> _editServerUrlDialog(
  BuildContext context,
  bool vi,
  AppState app,
) async {
  final ctrl = TextEditingController(text: app.apiBaseUrl);
  final result = await showDialog<String?>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        vi ? 'Đổi URL Máy chủ API' : 'Backend API Server URL',
        style: AppText.serif(size: 18, color: AppColors.text),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            vi
                ? 'Nhập URL Vercel / Render hoặc localhost:4000 đang chạy backend mới nhất:'
                : 'Enter your Vercel, Render, or localhost:4000 backend URL:',
            style: AppText.sans(size: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            style: AppText.sans(size: 13.5, color: AppColors.text),
            decoration: InputDecoration(
              hintText: 'https://your-api.vercel.app',
              filled: true,
              fillColor: AppColors.canvas,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text(vi ? 'Hủy' : 'Cancel',
              style: AppText.sans(size: 13, color: AppColors.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
          child: Text(vi ? 'Lưu URL' : 'Save URL',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white)),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (result == null || result.trim().isEmpty || !context.mounted) return;
  await app.setApiBaseUrl(result);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        vi
            ? 'Đã đổi máy chủ API sang ${app.apiBaseUrl}'
            : 'Updated API server to ${app.apiBaseUrl}',
      ),
    ),
  );
}

Future<void> editDisplayNameDialog(
  BuildContext context,
  bool vi,
  String currentName, {
  String currentFirstName = '',
}) async {
  final ctrl = TextEditingController(text: currentName);
  final firstNameCtrl = TextEditingController(text: currentFirstName);
  final result = await showDialog<Map<String, String>?>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        vi ? 'Đổi tên hiển thị' : 'Edit display name',
        style: AppText.serif(size: 18, color: AppColors.text),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vi ? 'Tên người dùng (Username)' : 'Username',
              style: AppText.sans(
                  size: 12, weight: FontWeight.w600, color: AppColors.textSoft),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: firstNameCtrl,
              autofocus: true,
              maxLength: 40,
              style: AppText.sans(size: 14, color: AppColors.text),
              decoration: InputDecoration(
                hintText: vi ? 'VD: hung' : 'e.g. alex',
                helperText: vi
                    ? 'Chỉ tên người dùng này được hiển thị trong lời cổ vũ, an ủi.'
                    : 'Only this username is shown in cheer & comfort messages.',
                helperMaxLines: 2,
                filled: true,
                fillColor: AppColors.canvas,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            Text(
              vi ? 'Họ và tên (Full name)' : 'Full name',
              style: AppText.sans(
                  size: 12, weight: FontWeight.w600, color: AppColors.textSoft),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: ctrl,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              style: AppText.sans(size: 14, color: AppColors.text),
              decoration: InputDecoration(
                hintText: vi ? 'VD: Trần Quang Hưng' : 'e.g. Alex Rivera',
                filled: true,
                fillColor: AppColors.canvas,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onSubmitted: (_) => Navigator.of(ctx).pop({
                'name': ctrl.text,
                'firstName': firstNameCtrl.text,
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text(vi ? 'Hủy' : 'Cancel',
              style: AppText.sans(size: 13, color: AppColors.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.lavender),
          onPressed: () => Navigator.of(ctx).pop({
            'name': ctrl.text,
            'firstName': firstNameCtrl.text,
          }),
          child: Text(vi ? 'Lưu' : 'Save',
              style: AppText.sans(
                  size: 13, weight: FontWeight.w600, color: Colors.white)),
        ),
      ],
    ),
  );
  ctrl.dispose();
  firstNameCtrl.dispose();

  if (result == null || !context.mounted) return;
  final trimmed = (result['name'] ?? '').trim();
  final trimmedFirst = (result['firstName'] ?? '').trim();
  if (trimmed.length < 2) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vi
              ? 'Tên cần ít nhất 2 ký tự.'
              : 'Name must be at least 2 characters.',
        ),
      ),
    );
    return;
  }
  try {
    await context.read<AppState>().updateUserName(
          trimmed,
          fullName: trimmed,
          username: trimmedFirst.length >= 2 ? trimmedFirst : null,
          firstName: trimmedFirst,
        );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vi
              ? 'Không cập nhật được tên lúc này.'
              : 'Could not update name right now.',
        ),
      ),
    );
  }
}
