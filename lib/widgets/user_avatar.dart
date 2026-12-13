import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Visual specification for a high-energy-score Aura Frame rendered around a
/// user's avatar on Today, Profile, and Friends screens.
class AuraFrameSpec {
  final List<Color> colors;
  final Color glowColor;
  final String labelVi;
  final String labelEn;
  final IconData icon;
  final int minScore;

  const AuraFrameSpec({
    required this.colors,
    required this.glowColor,
    required this.labelVi,
    required this.labelEn,
    required this.icon,
    required this.minScore,
  });

  static AuraFrameSpec? forScore(int? score) {
    if (score == null || score < 200) return null;
    if (score >= 600) {
      return const AuraFrameSpec(
        colors: [
          Color(0xFF8D6CAB),
          Color(0xFFE9B44C),
          Color(0xFF4ECDC4),
          Color(0xFFE980B8),
          Color(0xFF8D6CAB),
        ],
        glowColor: Color(0xFF9C78C4),
        labelVi: 'Hào quang Đỉnh cao (600+)',
        labelEn: 'Celestial Aura (600+)',
        icon: Icons.auto_awesome,
        minScore: 600,
      );
    }
    if (score >= 500) {
      return const AuraFrameSpec(
        colors: [
          Color(0xFFE9B44C),
          Color(0xFFF39C7B),
          Color(0xFF68B684),
          Color(0xFFE9B44C),
        ],
        glowColor: Color(0xFFE0A43B),
        labelVi: 'Hào quang Rực rỡ (500+)',
        labelEn: 'Golden Aura (500+)',
        icon: Icons.wb_sunny_rounded,
        minScore: 500,
      );
    }
    if (score >= 350) {
      return const AuraFrameSpec(
        colors: [
          Color(0xFF4FA3D1),
          Color(0xFF5E9E72),
          Color(0xFF95D5F2),
          Color(0xFF4FA3D1),
        ],
        glowColor: Color(0xFF4FA3D1),
        labelVi: 'Vầng sáng Cao (350+)',
        labelEn: 'Sapphire Aura (350+)',
        icon: Icons.star_rounded,
        minScore: 350,
      );
    }
    return const AuraFrameSpec(
      colors: [
        Color(0xFF5E9E72),
        Color(0xFFA7D397),
        Color(0xFF5E9E72),
      ],
      glowColor: Color(0xFF5E9E72),
      labelVi: 'Vầng sáng Tích cực (200+)',
      labelEn: 'Courage Aura (200+)',
      icon: Icons.bolt_rounded,
      minScore: 200,
    );
  }
}

/// Displays the user's custom uploaded/camera photo when set (`data:image/...`),
/// or falls back smoothly to the warm lavender-pink lotus gradient circle.
/// When [energyScore] >= 200 and [showAuraFrame] is true, wraps the avatar in a
/// tiered glowing Aura Frame.
class UserAvatar extends StatelessWidget {
  final String avatarDataUrl;
  final double size;
  final double iconSize;
  final bool showCameraBadge;
  final int? energyScore;
  final bool showAuraFrame;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    required this.avatarDataUrl,
    this.size = 40,
    double? iconSize,
    this.showCameraBadge = false,
    this.energyScore,
    this.showAuraFrame = true,
    this.onTap,
  }) : iconSize = iconSize ?? (size * 0.48);

  static Uint8List? decodeDataUrl(String dataUrl) {
    final raw = dataUrl.trim();
    if (raw.isEmpty) return null;
    final comma = raw.indexOf(',');
    final payload = comma >= 0 ? raw.substring(comma + 1) : raw;
    try {
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = decodeDataUrl(avatarDataUrl);
    final aura = showAuraFrame ? AuraFrameSpec.forScore(energyScore) : null;
    final ringWidth = aura == null ? 0.0 : (size >= 60 ? 4.0 : 2.6);
    final innerSize = size - (ringWidth * 2);

    final innerCircle = Container(
      width: innerSize,
      height: innerSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppColors.lavender2, AppColors.pinkLight],
        ),
        border: aura != null
            ? Border.all(color: AppColors.paper, width: size >= 60 ? 2.0 : 1.3)
            : null,
      ),
      child: bytes != null
          ? ClipOval(
              child: Image.memory(
                bytes,
                width: innerSize,
                height: innerSize,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(Icons.spa_rounded,
                      size: iconSize * 0.9, color: Colors.white),
                ),
              ),
            )
          : Center(
              child: Icon(Icons.spa_rounded,
                  size: iconSize * 0.9, color: Colors.white),
            ),
    );

    final circle = aura == null
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: size >= 60
                  ? [
                      BoxShadow(
                        color: AppColors.lavender2.withOpacity(0.24),
                        spreadRadius: 4,
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: innerCircle,
          )
        : Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(ringWidth),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(colors: aura.colors),
              boxShadow: [
                BoxShadow(
                  color: aura.glowColor.withOpacity(size >= 60 ? 0.42 : 0.34),
                  blurRadius: size >= 60 ? 16 : 9,
                  spreadRadius: size >= 60 ? 3 : 1.5,
                ),
              ],
            ),
            child: innerCircle,
          );

    Widget avatarCore = circle;
    if (aura != null && !showCameraBadge && size >= 38) {
      final badgeSize = size >= 60 ? 22.0 : 16.0;
      avatarCore = Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: aura.glowColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: aura.glowColor.withOpacity(0.4),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Icon(
                aura.icon,
                size: badgeSize * 0.58,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    final widgetWithBadge = !showCameraBadge
        ? avatarCore
        : Stack(
            clipBehavior: Clip.none,
            children: [
              avatarCore,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.lavender.withOpacity(0.38),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    size: 15,
                    color: AppColors.lavender,
                  ),
                ),
              ),
            ],
          );

    if (onTap == null) return widgetWithBadge;
    return GestureDetector(
      onTap: onTap,
      child: widgetWithBadge,
    );
  }
}
