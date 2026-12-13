import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../screens/settings_screen.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// Top-right circular avatar with a hover (and tap-friendly) quick popup menu
/// putting Profile at the top, plus Settings, EN / VI language switching, and Sign out.
class AvatarHoverMenu extends StatefulWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback? onOpenSettings;
  final double size;
  final int? energyScore;
  final bool showAuraFrame;

  const AvatarHoverMenu({
    super.key,
    required this.onOpenProfile,
    this.onOpenSettings,
    this.size = 42,
    this.energyScore,
    this.showAuraFrame = true,
  });

  @override
  State<AvatarHoverMenu> createState() => _AvatarHoverMenuState();
}

class _AvatarHoverMenuState extends State<AvatarHoverMenu> {
  final OverlayPortalController _overlayController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();
  final Object _tapGroupId = Object();
  Timer? _closeTimer;
  bool _isOpen = false;

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _cancelClose() {
    _closeTimer?.cancel();
    _closeTimer = null;
  }

  void _showNow() {
    _cancelClose();
    if (!_isOpen) {
      _isOpen = true;
      _overlayController.show();
      if (mounted) setState(() {});
    }
  }

  void _hideNow() {
    _cancelClose();
    if (_isOpen) {
      _isOpen = false;
      if (_overlayController.isShowing) {
        _overlayController.hide();
      }
      if (mounted) setState(() {});
    }
  }

  void _scheduleClose() {
    _cancelClose();
    _closeTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) _hideNow();
    });
  }

  void _toggleTap() {
    if (_isOpen) {
      _hideNow();
    } else {
      _showNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;
    final displayName = app.user?.name.isNotEmpty == true
        ? app.user!.name
        : (vi ? 'Bạn đồng hành' : 'Companion');
    final subLabel = app.isAuthenticated
        ? (app.user?.contactLabel.isNotEmpty == true
            ? app.user!.contactLabel
            : (vi ? 'Tài khoản đã đồng bộ' : 'Cloud synced'))
        : (vi ? 'Chế độ Khách' : 'Guest Mode');
    final aura = widget.showAuraFrame
        ? AuraFrameSpec.forScore(widget.energyScore)
        : null;
    final menuWidth = math.min(268.0, MediaQuery.sizeOf(context).width - 24);

    return OverlayPortal(
      controller: _overlayController,
      overlayChildBuilder: (overlayCtx) {
        final liveApp = overlayCtx.watch<AppState>();
        final liveVi = liveApp.lang == Lang.vi;
        return Positioned(
          width: menuWidth,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 8),
            child: TapRegion(
              groupId: _tapGroupId,
              onTapOutside: (_) => _hideNow(),
              child: MouseRegion(
                onEnter: (_) => _cancelClose(),
                onExit: (_) => _scheduleClose(),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.lavender.withOpacity(0.24),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4A3C2C).withOpacity(0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // User summary header
                        Row(
                          children: [
                            UserAvatar(
                              avatarDataUrl: liveApp.avatarDataUrl,
                              size: 40,
                              energyScore: widget.energyScore,
                              showAuraFrame: widget.showAuraFrame,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.serif(
                                      size: 16,
                                      weight: FontWeight.w600,
                                      color: AppColors.text,
                                    ),
                                  ),
                                  Text(
                                    subLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.sans(
                                      size: 11.2,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (aura != null && widget.energyScore != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: aura.glowColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: aura.glowColor.withOpacity(0.32)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(aura.icon,
                                    size: 13.5, color: aura.glowColor),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    '${liveVi ? aura.labelVi : aura.labelEn} · ${widget.energyScore}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.sans(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: aura.glowColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        // 1. Hồ sơ ở đầu menu (Profile first!)
                        _menuActionTile(
                          icon: Icons.person_outline_rounded,
                          color: AppColors.teal,
                          label: liveVi ? 'Hồ sơ' : 'Profile',
                          onTap: () {
                            _hideNow();
                            widget.onOpenProfile();
                          },
                        ),
                        const SizedBox(height: 4),
                        // 2. Cài đặt (Settings)
                        _menuActionTile(
                          icon: Icons.settings_outlined,
                          color: AppColors.lavender,
                          label: liveVi ? 'Cài đặt' : 'Settings',
                          onTap: () {
                            _hideNow();
                            if (widget.onOpenSettings != null) {
                              widget.onOpenSettings!();
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SettingsScreen(),
                                ),
                              );
                            }
                          },
                        ),
                        if (liveApp.isAuthenticated) ...[
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: () async {
                              final code = liveApp.user!.shareFriendCode;
                              await Clipboard.setData(
                                  ClipboardData(text: code));
                              if (!context.mounted) return;
                              _hideNow();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    liveVi
                                        ? 'Đã sao chép ID kết bạn: $code'
                                        : 'Copied Friend ID: $code',
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.teal.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.qr_code_2_rounded,
                                      size: 14, color: AppColors.teal),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'ID: ${liveApp.user!.shareFriendCode}',
                                      style: AppText.sans(
                                        size: 11.5,
                                        weight: FontWeight.w700,
                                        color: AppColors.teal,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.copy_rounded,
                                      size: 12.5, color: AppColors.teal),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Divider(
                          height: 1,
                          color: AppColors.lavender.withOpacity(0.14),
                        ),
                        const SizedBox(height: 10),
                        // Language switcher inside avatar hover popup
                        Text(
                          liveVi ? 'Ngôn ngữ' : 'Language',
                          style: AppText.sans(
                            size: 11,
                            weight: FontWeight.w700,
                            color: AppColors.muted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.lavender.withOpacity(0.18),
                            ),
                          ),
                          child: Row(
                            children: Lang.values.map((l) {
                              final active = liveApp.lang == l;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => liveApp.setLang(l),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.gold
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(
                                      l == Lang.en ? '🇬🇧 EN' : '🇻🇳 VI',
                                      textAlign: TextAlign.center,
                                      style: AppText.sans(
                                        size: 12,
                                        weight: active
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: active
                                            ? Colors.white
                                            : AppColors.textSoft,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Sign out / Switch account
                        _menuActionTile(
                          icon: liveApp.isAuthenticated
                              ? Icons.logout_rounded
                              : Icons.login_rounded,
                          color: liveApp.isAuthenticated
                              ? AppColors.pink
                              : AppColors.lavender,
                          label: liveApp.isAuthenticated
                              ? (liveVi ? 'Đăng xuất' : 'Sign out')
                              : (liveVi
                                  ? 'Đăng nhập / Đăng ký'
                                  : 'Sign in / Register'),
                          onTap: () async {
                            _hideNow();
                            await liveApp.logout();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: TapRegion(
        groupId: _tapGroupId,
        child: CompositedTransformTarget(
          link: _layerLink,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => _showNow(),
            onExit: (_) => _scheduleClose(),
            child: Tooltip(
              message: vi
                  ? 'Tùy chọn tài khoản & ngôn ngữ'
                  : 'Account & language menu',
              child: UserAvatar(
                avatarDataUrl: app.avatarDataUrl,
                size: widget.size,
                energyScore: widget.energyScore,
                showAuraFrame: widget.showAuraFrame,
                onTap: _toggleTap,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuActionTile({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: color.withOpacity(0.1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 13,
                    weight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: AppColors.muted2),
            ],
          ),
        ),
      ),
    );
  }
}
