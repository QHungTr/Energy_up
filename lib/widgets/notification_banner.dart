import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/app_notification.dart';
import '../theme/app_theme.dart';

/// Sleek crystal-clear floating glass notification banner displayed at the top
/// of both mobile and desktop viewports for warm check-in reminders and
/// low-energy friend comfort alerts.
class AppNotificationBanner extends StatelessWidget {
  final AppNotificationItem item;
  final bool vi;
  final VoidCallback onPrimaryAction;
  final VoidCallback onDismiss;

  const AppNotificationBanner({
    super.key,
    required this.item,
    required this.vi,
    required this.onPrimaryAction,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isFriend = item.isFriendLowEnergy;
    final accent = isFriend ? AppColors.pink : AppColors.teal;

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Material(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.84),
                          (isFriend
                                  ? const Color(0xFFFFEFE6)
                                  : const Color(0xFFEAF6EE))
                              .withOpacity(0.82),
                        ],
                      ),
                      border: Border.all(
                        color: accent.withOpacity(0.38),
                        width: 1.25,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withOpacity(0.18),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isFriend
                                ? Icons.volunteer_activism_rounded
                                : Icons.notifications_active_rounded,
                            size: 20,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                style: AppText.sans(
                                  size: 13.2,
                                  weight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.body,
                                style: AppText.sans(
                                  size: 12,
                                  color: AppColors.textSoft,
                                  height: 1.38,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: accent,
                                      foregroundColor: Colors.white,
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 11, vertical: 6),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: onPrimaryAction,
                                    icon: Icon(
                                      isFriend
                                          ? Icons.favorite_rounded
                                          : Icons.edit_note_rounded,
                                      size: 15,
                                    ),
                                    label: Text(
                                      isFriend
                                          ? (vi ? 'An ủi ngay' : 'Comfort now')
                                          : (vi
                                              ? 'Ghi nhận ngay'
                                              : 'Check in now'),
                                      style: AppText.sans(
                                        size: 11.8,
                                        weight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 6),
                                    ),
                                    onPressed: onDismiss,
                                    child: Text(
                                      vi ? 'Để sau' : 'Later',
                                      style: AppText.sans(
                                        size: 11.5,
                                        weight: FontWeight.w600,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                              minWidth: 28, minHeight: 28),
                          onPressed: onDismiss,
                          icon: const Icon(Icons.close_rounded,
                              size: 18, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
