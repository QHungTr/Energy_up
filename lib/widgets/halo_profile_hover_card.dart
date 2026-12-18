import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/achievement.dart';
import '../models/hawkins.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// Hover-activated floating Halo card (styled like AvatarHoverMenu) used when
/// viewing a user's or friend's energy profile. Surrounds the card and avatar
/// with a glowing Aura border tinted to their Hawkins consciousness level.
class HaloProfileHoverCard extends StatefulWidget {
  final Widget child;
  final String name;
  final String avatarDataUrl;
  final String friendCode;
  final int? energyScore;
  final int? bestScore;
  final int streak;
  final int totalCheckIns;
  final bool scoreHidden;
  final bool showAuraFrame;
  final Alignment targetAnchor;
  final Alignment followerAnchor;
  final VoidCallback? onCheer;
  final VoidCallback? onComfort;

  const HaloProfileHoverCard({
    super.key,
    required this.child,
    required this.name,
    required this.avatarDataUrl,
    this.friendCode = '',
    this.energyScore,
    this.bestScore,
    this.streak = 0,
    this.totalCheckIns = 0,
    this.scoreHidden = false,
    this.showAuraFrame = true,
    this.targetAnchor = Alignment.bottomLeft,
    this.followerAnchor = Alignment.topLeft,
    this.onCheer,
    this.onComfort,
  });

  @override
  State<HaloProfileHoverCard> createState() => _HaloProfileHoverCardState();
}

class _HaloProfileHoverCardState extends State<HaloProfileHoverCard> {
  final OverlayPortalController _overlay = OverlayPortalController();
  final GlobalKey _targetKey = GlobalKey();
  final Object _tapGroup = Object();
  Timer? _closeTimer;
  bool _open = false;
  Rect? _targetRect;

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _cancelClose() {
    _closeTimer?.cancel();
    _closeTimer = null;
  }

  void _measureTarget() {
    final box = _targetKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.attached) {
      final topLeft = box.localToGlobal(Offset.zero);
      _targetRect = topLeft & box.size;
    }
  }

  void _show() {
    _cancelClose();
    _measureTarget();
    if (!_open) {
      _open = true;
      _overlay.show();
      if (mounted) setState(() {});
    }
  }

  void _hide() {
    _cancelClose();
    if (_open) {
      _open = false;
      if (_overlay.isShowing) _overlay.hide();
      if (mounted) setState(() {});
    }
  }

  void _scheduleClose() {
    _cancelClose();
    _closeTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted) _hide();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final screenH = MediaQuery.sizeOf(context).height;
    final pad = MediaQuery.paddingOf(context);
    final cardW = math.min(296.0, screenW - 24);

    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (overlayCtx) {
        final app = overlayCtx.watch<AppState>();
        final vi = app.lang == Lang.vi;
        final s = app.s;
        final score = widget.scoreHidden ? null : widget.energyScore;
        final aura =
            widget.showAuraFrame ? AuraFrameSpec.forScore(score) : null;
        final level = score != null && score > 0 ? getLevelForScore(score) : null;
        final borderColor = aura?.glowColor ??
            (level != null ? level.auraOuter : AppColors.lavender);
        final allAchievements = EnergyAchievement.evaluate(
          totalCheckIns: widget.totalCheckIns,
          streak: widget.streak,
          bestScore: widget.scoreHidden
              ? 0
              : (widget.bestScore ?? score ?? 0),
        );
        final achievements =
            allAchievements.where((a) => a.unlocked).toList();

        // Compute smart viewport-safe position around the avatar so it never
        // covers the avatar/row awkwardly or clips off mobile/desktop edges.
        final rect = _targetRect ??
            Rect.fromCenter(
              center: Offset(screenW / 2, screenH * 0.35),
              width: 52,
              height: 52,
            );
        const estCardH = 295.0;
        final isMobile = screenW < 600;
        final bottomSafeReserve = isMobile ? 116.0 : 14.0;
        final minTop = pad.top + 10.0;
        final maxTop = math.max(
          minTop,
          screenH - pad.bottom - estCardH - bottomSafeReserve,
        );

        double left;
        double top;
        if (!isMobile) {
          // Desktop: place cleanly to the right of the avatar (or left if near right edge)
          if (rect.right + 14 + cardW <= screenW - 12) {
            left = rect.right + 14;
          } else if (rect.left - 14 - cardW >= 12) {
            left = rect.left - 14 - cardW;
          } else {
            left = ((screenW - cardW) / 2).clamp(12.0, screenW - cardW - 12.0);
          }
          top = (rect.top - 16).clamp(minTop, maxTop);
        } else {
          // Mobile: center horizontally and place above or below the avatar cleanly
          left = ((screenW - cardW) / 2).clamp(12.0, screenW - cardW - 12.0);
          final spaceBelow = (screenH - pad.bottom - bottomSafeReserve) - (rect.bottom + 10);
          if (spaceBelow >= estCardH * 0.72) {
            top = (rect.bottom + 10).clamp(minTop, maxTop);
          } else {
            top = (rect.top - estCardH - 10).clamp(minTop, maxTop);
          }
        }

        return Positioned(
          left: left,
          top: top,
          width: cardW,
          child: TapRegion(
            groupId: _tapGroup,
            onTapOutside: (_) => _hide(),
            child: MouseRegion(
              onEnter: (_) => _cancelClose(),
              onExit: (_) => _scheduleClose(),
              child: Material(
                color: Colors.transparent,
                child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: aura != null
                          ? SweepGradient(colors: aura.colors)
                          : LinearGradient(
                              colors: [
                                borderColor.withOpacity(0.45),
                                borderColor.withOpacity(0.18),
                              ],
                            ),
                      boxShadow: [
                        BoxShadow(
                          color: borderColor.withOpacity(
                            aura != null
                                ? (aura.hasSunbeams ? 0.56 : 0.42)
                                : 0.14,
                          ),
                          blurRadius: aura != null
                              ? (aura.hasSunbeams ? 30 : 22)
                              : 16,
                          spreadRadius: aura != null
                              ? (aura.hasSunbeams ? 4 : 2)
                              : 0,
                          offset: const Offset(0, 6),
                        ),
                        if (aura != null && aura.hasSunbeams)
                          BoxShadow(
                            color: const Color(0xFFFFD54F).withOpacity(0.42),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.circular(19.5),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              UserAvatar(
                                avatarDataUrl: widget.avatarDataUrl,
                                fallbackName: widget.name,
                                size: 48,
                                energyScore: score,
                                showAuraFrame: widget.showAuraFrame,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.serif(
                                        size: 16.5,
                                        weight: FontWeight.w600,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    if (widget.friendCode.isNotEmpty)
                                      Text(
                                        'ID: ${widget.friendCode}',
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
                          if (widget.scoreHidden)
                            Text(
                              vi
                                  ? 'Người dùng này đang ẩn điểm năng lượng.'
                                  : 'This user hides their energy score.',
                              style: AppText.sans(
                                  size: 12, color: AppColors.muted),
                            )
                          else ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: borderColor.withOpacity(0.11),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: borderColor.withOpacity(0.32)),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    aura?.icon ?? Icons.auto_graph_rounded,
                                    size: 16,
                                    color: borderColor,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      aura != null
                                          ? (vi ? aura.labelVi : aura.labelEn)
                                          : (level != null
                                              ? s.levelName(level.name)
                                              : (vi
                                                  ? 'Chưa có điểm hôm nay'
                                                  : 'No score yet')),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.sans(
                                        size: 11.8,
                                        weight: FontWeight.w700,
                                        color: borderColor,
                                      ),
                                    ),
                                  ),
                                  if (score != null && score > 0)
                                    Text(
                                      '$score',
                                      style: AppText.serif(
                                        size: 18,
                                        weight: FontWeight.w700,
                                        color: borderColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _miniStat(
                                    vi ? 'Cao nhất' : 'Best',
                                    widget.bestScore != null
                                        ? '${widget.bestScore}'
                                        : '—',
                                  ),
                                ),
                                Expanded(
                                  child: _miniStat(
                                    vi ? 'Chuỗi ngày' : 'Streak',
                                    '${widget.streak}',
                                  ),
                                ),
                                Expanded(
                                  child: _miniStat(
                                    vi ? 'Thành tựu' : 'Badges',
                                    '${achievements.length}/${allAchievements.length}',
                                  ),
                                ),
                              ],
                            ),
                            if (achievements.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: achievements.take(3).map((a) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: a.color.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(a.icon,
                                            size: 11, color: a.color),
                                        const SizedBox(width: 3),
                                        Text(
                                          vi ? a.titleVi : a.titleEn,
                                          style: AppText.sans(
                                            size: 10,
                                            weight: FontWeight.w600,
                                            color: a.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                          if (widget.onCheer != null ||
                              widget.onComfort != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (widget.onCheer != null)
                                  Expanded(
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.teal,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () {
                                        _hide();
                                        widget.onCheer?.call();
                                      },
                                      icon: const Icon(
                                        Icons.celebration_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                      label: Text(
                                        vi ? 'Cổ vũ' : 'Cheer',
                                        style: AppText.sans(
                                          size: 12,
                                          weight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (widget.onCheer != null &&
                                    widget.onComfort != null)
                                  const SizedBox(width: 8),
                                if (widget.onComfort != null)
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.pink,
                                        side: BorderSide(
                                            color:
                                                AppColors.pink.withOpacity(0.5)),
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () {
                                        _hide();
                                        widget.onComfort?.call();
                                      },
                                      icon: const Icon(
                                        Icons.favorite_rounded,
                                        size: 15,
                                        color: AppColors.pink,
                                      ),
                                      label: Text(
                                        vi ? 'An ủi' : 'Comfort',
                                        style: AppText.sans(
                                          size: 12,
                                          weight: FontWeight.w700,
                                          color: AppColors.pink,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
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
        groupId: _tapGroup,
        child: GestureDetector(
          key: _targetKey,
          behavior: HitTestBehavior.translucent,
          onTap: () => _open ? _hide() : _show(),
          child: MouseRegion(
            onEnter: (_) => _show(),
            onExit: (_) => _scheduleClose(),
            child: widget.child,
          ),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value) => Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.serif(
              size: 15.5,
              weight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppText.sans(size: 10.5, color: AppColors.muted),
          ),
        ],
      );
}
