import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays the user's custom uploaded/camera photo when set (`data:image/...`),
/// or falls back smoothly to the warm lavender-pink lotus gradient circle.
class UserAvatar extends StatelessWidget {
  final String avatarDataUrl;
  final double size;
  final double iconSize;
  final bool showCameraBadge;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    required this.avatarDataUrl,
    this.size = 40,
    double? iconSize,
    this.showCameraBadge = false,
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

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppColors.lavender2, AppColors.pinkLight],
        ),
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
      child: bytes != null
          ? ClipOval(
              child: Image.memory(
                bytes,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(Icons.spa_rounded,
                      size: iconSize, color: Colors.white),
                ),
              ),
            )
          : Center(
              child:
                  Icon(Icons.spa_rounded, size: iconSize, color: Colors.white),
            ),
    );

    final widgetWithBadge = !showCameraBadge
        ? circle
        : Stack(
            clipBehavior: Clip.none,
            children: [
              circle,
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
