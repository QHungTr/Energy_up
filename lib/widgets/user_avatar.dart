import 'dart:convert';
import 'dart:math' as math;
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
  final int rayCount;
  final bool hasSunbeams;

  const AuraFrameSpec({
    required this.colors,
    required this.glowColor,
    required this.labelVi,
    required this.labelEn,
    required this.icon,
    required this.minScore,
    this.rayCount = 10,
    this.hasSunbeams = false,
  });

  static AuraFrameSpec? forScore(int? score) {
    if (score == null || score < 200) return null;
    if (score >= 600) {
      return const AuraFrameSpec(
        colors: [
          Color(0xFFFFD86B),
          Color(0xFF9C78C4),
          Color(0xFF4ECDC4),
          Color(0xFFFF80AB),
          Color(0xFFFFB74D),
          Color(0xFFFFD86B),
        ],
        glowColor: Color(0xFF9C78C4),
        labelVi: 'Hào quang Mặt trời Tối cao (600+)',
        labelEn: 'Celestial Solar Aura (600+)',
        icon: Icons.auto_awesome,
        minScore: 600,
        rayCount: 24,
        hasSunbeams: true,
      );
    }
    if (score >= 500) {
      return const AuraFrameSpec(
        colors: [
          Color(0xFFFFD54F),
          Color(0xFFFF9800),
          Color(0xFFFFEE58),
          Color(0xFFF39C7B),
          Color(0xFFFFD54F),
        ],
        glowColor: Color(0xFFE59A1A),
        labelVi: 'Tia sáng Mặt trời Rực rỡ (500+)',
        labelEn: 'Radiant Sunbeam Aura (500+)',
        icon: Icons.wb_sunny_rounded,
        minScore: 500,
        rayCount: 14,
        hasSunbeams: true,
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
        labelVi: 'Vầng sáng Tia Lam (350+)',
        labelEn: 'Sapphire Rays Aura (350+)',
        icon: Icons.star_rounded,
        minScore: 350,
        rayCount: 12,
        hasSunbeams: false,
      );
    }
    return const AuraFrameSpec(
      colors: [
        Color(0xFF5E9E72),
        Color(0xFFA7D397),
        Color(0xFF81C784),
        Color(0xFF5E9E72),
      ],
      glowColor: Color(0xFF5E9E72),
      labelVi: 'Vầng sáng Tích cực (200+)',
      labelEn: 'Courage Rays Aura (200+)',
      icon: Icons.bolt_rounded,
      minScore: 200,
      rayCount: 10,
      hasSunbeams: false,
    );
  }
}

/// Displays the user's custom uploaded/camera photo when set (`data:image/...` or
/// HTTPS URL), or falls back cleanly to a distinct monogram/lotus circle.
/// When [energyScore] >= 200 and [showAuraFrame] is true, draws vivid outward
/// light rays around the avatar — upgrading to dramatic Solar Sunbeams at 500+.
class UserAvatar extends StatefulWidget {
  final String avatarDataUrl;
  final String? fallbackName;
  final double size;
  final double iconSize;
  final bool showCameraBadge;
  final int? energyScore;
  final bool showAuraFrame;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    required this.avatarDataUrl,
    this.fallbackName,
    this.size = 40,
    double? iconSize,
    this.showCameraBadge = false,
    this.energyScore,
    this.showAuraFrame = true,
    this.onTap,
  }) : iconSize = iconSize ?? (size * 0.48);

  static Uint8List? decodeDataUrl(String dataUrl) {
    final raw = dataUrl.trim();
    if (raw.isEmpty ||
        raw.startsWith('http://') ||
        raw.startsWith('https://')) {
      return null;
    }
    final comma = raw.indexOf(',');
    final payload = (comma >= 0 ? raw.substring(comma + 1) : raw)
        .replaceAll(RegExp(r'\s+'), '');
    if (payload.isEmpty) return null;
    try {
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  static bool isNetworkUrl(String dataUrl) {
    final low = dataUrl.trim().toLowerCase();
    return low.startsWith('https://') || low.startsWith('http://');
  }

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar>
    with SingleTickerProviderStateMixin {
  AnimationController? _rayCtrl;

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.energyScore != widget.energyScore ||
        oldWidget.showAuraFrame != widget.showAuraFrame) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final aura = widget.showAuraFrame
        ? AuraFrameSpec.forScore(widget.energyScore)
        : null;
    if (aura != null && !_isWidgetTest) {
      _rayCtrl ??= AnimationController(
        vsync: this,
        duration: Duration(seconds: aura.hasSunbeams ? 14 : 22),
      )..repeat();
    } else {
      _rayCtrl?.dispose();
      _rayCtrl = null;
    }
  }

  @override
  void dispose() {
    _rayCtrl?.dispose();
    super.dispose();
  }

  Widget _buildFallback() {
    final cleanName = (widget.fallbackName ?? '').trim();
    if (cleanName.isNotEmpty) {
      final initial = cleanName.characters.first.toUpperCase();
      return Center(
        child: Text(
          initial,
          style: AppText.serif(
            size: widget.size * 0.44,
            weight: FontWeight.w700,
            color: Colors.white,
          ).copyWith(
            shadows: const [
              Shadow(
                color: Color(0x443E322A),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Icon(
        Icons.spa_rounded,
        size: widget.iconSize * 0.96,
        color: Colors.white,
        shadows: const [
          Shadow(
            color: Color(0x443E322A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = UserAvatar.decodeDataUrl(widget.avatarDataUrl);
    final isNet = UserAvatar.isNetworkUrl(widget.avatarDataUrl);
    final aura = widget.showAuraFrame
        ? AuraFrameSpec.forScore(widget.energyScore)
        : null;
    final size = widget.size;
    final ringWidth = aura == null ? 0.0 : (size >= 60 ? 4.2 : 2.8);
    final innerSize = size - (ringWidth * 2);

    Widget photoContent;
    if (bytes != null) {
      photoContent = ClipOval(
        child: Image.memory(
          bytes,
          width: innerSize,
          height: innerSize,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _buildFallback(),
        ),
      );
    } else if (isNet) {
      photoContent = ClipOval(
        child: Image.network(
          widget.avatarDataUrl.trim(),
          width: innerSize,
          height: innerSize,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildFallback(),
        ),
      );
    } else {
      photoContent = _buildFallback();
    }

    final innerCircle = Container(
      width: innerSize,
      height: innerSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC99063), Color(0xFFD99A82)],
        ),
        border: aura != null
            ? Border.all(
                color: aura.hasSunbeams
                    ? const Color(0xFFFFF8DC)
                    : AppColors.paper,
                width: size >= 60 ? 2.0 : 1.3,
              )
            : null,
      ),
      child: photoContent,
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
                  color: aura.glowColor.withOpacity(
                    aura.hasSunbeams
                        ? (size >= 60 ? 0.62 : 0.48)
                        : (size >= 60 ? 0.46 : 0.36),
                  ),
                  blurRadius: aura.hasSunbeams
                      ? (size >= 60 ? 22 : 13)
                      : (size >= 60 ? 16 : 10),
                  spreadRadius: aura.hasSunbeams
                      ? (size >= 60 ? 4 : 2)
                      : (size >= 60 ? 2.5 : 1.5),
                ),
              ],
            ),
            child: innerCircle,
          );

    Widget avatarCore = circle;
    if (aura != null) {
      final isSupreme = aura.minScore >= 600;
      final maxRayExt = isSupreme
          ? math.max(18.0, size * 0.44)
          : aura.hasSunbeams
              ? math.max(12.5, size * 0.30)
              : math.max(8.0, size * 0.20);
      final totalBox = size + (maxRayExt * 2);
      Widget buildPainted(double phase) => SizedBox(
            width: totalBox,
            height: totalBox,
            child: CustomPaint(
              painter: _AuraRaysPainter(
                aura: aura,
                avatarRadius: size / 2,
                maxRayExt: maxRayExt,
                phase: phase,
                foregroundLayer: false,
              ),
              foregroundPainter: _AuraRaysPainter(
                aura: aura,
                avatarRadius: size / 2,
                maxRayExt: maxRayExt,
                phase: phase,
                foregroundLayer: true,
              ),
              child: Center(child: circle),
            ),
          );

      avatarCore = _rayCtrl != null
          ? AnimatedBuilder(
              animation: _rayCtrl!,
              builder: (_, __) => buildPainted(_rayCtrl!.value),
            )
          : buildPainted(0.0);
    }

    if (aura != null && !widget.showCameraBadge && size >= 38) {
      final badgeSize = size >= 60 ? 22.0 : 16.0;
      avatarCore = Stack(
        clipBehavior: Clip.none,
        children: [
          avatarCore,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: aura.hasSunbeams
                    ? const Color(0xFFFFB300)
                    : aura.glowColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: aura.glowColor.withOpacity(0.55),
                    blurRadius: 6,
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

    final widgetWithBadge = !widget.showCameraBadge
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

    if (widget.onTap == null) return widgetWithBadge;
    return GestureDetector(
      onTap: widget.onTap,
      child: widgetWithBadge,
    );
  }
}

class _AuraRaysPainter extends CustomPainter {
  final AuraFrameSpec aura;
  final double avatarRadius;
  final double maxRayExt;
  final double phase;
  final bool foregroundLayer;

  const _AuraRaysPainter({
    required this.aura,
    required this.avatarRadius,
    required this.maxRayExt,
    required this.phase,
    required this.foregroundLayer,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rimR = avatarRadius * 0.99;
    final rot = phase * math.pi * 2;
    final count = aura.rayCount;

    if (!foregroundLayer) {
      final isSupreme = aura.minScore >= 600;
      // Soft wide aura halo behind the avatar (triple layered glow for 600+!)
      final coronaPaint = Paint()
        ..shader = RadialGradient(
          colors: isSupreme
              ? [
                  const Color(0xFFFFE082).withOpacity(0.68),
                  const Color(0xFF9C78C4).withOpacity(0.45),
                  const Color(0xFF4ECDC4).withOpacity(0.24),
                  Colors.transparent,
                ]
              : [
                  aura.glowColor.withOpacity(aura.hasSunbeams ? 0.50 : 0.30),
                  aura.colors.first.withOpacity(aura.hasSunbeams ? 0.26 : 0.14),
                  Colors.transparent,
                ],
          stops: isSupreme ? const [0.34, 0.58, 0.80, 1.0] : const [0.42, 0.76, 1.0],
        ).createShader(
          Rect.fromCircle(center: center, radius: rimR + maxRayExt * 1.2),
        );
      canvas.drawCircle(center, rimR + maxRayExt * 1.15, coronaPaint);

      if (isSupreme) {
        // Extra outer celestial halo rings for 600+ so it visibly outshines 500+
        canvas.drawCircle(
          center,
          rimR + maxRayExt * 0.68,
          Paint()
            ..color = const Color(0xFF4ECDC4).withOpacity(0.32)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.drawCircle(
          center,
          rimR + maxRayExt * 0.92,
          Paint()
            ..color = const Color(0xFFE9B44C).withOpacity(0.24)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
      return;
    }

    // Crisp outward radiating light beams / 500+ sunbeams / 600+ supreme sunbeams
    final isSupreme = aura.minScore >= 600;
    for (var i = 0; i < count; i++) {
      final isPrimary = i.isEven;
      final angle = rot + (i * 2 * math.pi / count);
      final rayLen = isPrimary
          ? maxRayExt
          : maxRayExt * (isSupreme ? 0.68 : 0.56);
      final outerR = rimR + rayLen;
      final halfSpanRad = isSupreme
          ? (isPrimary ? 0.14 : 0.085)
          : aura.hasSunbeams
              ? (isPrimary ? 0.12 : 0.07)
              : (isPrimary ? 0.095 : 0.055);

      final tip = Offset(
        center.dx + math.cos(angle) * outerR,
        center.dy + math.sin(angle) * outerR,
      );
      final leftBase = Offset(
        center.dx + math.cos(angle - halfSpanRad) * rimR,
        center.dy + math.sin(angle - halfSpanRad) * rimR,
      );
      final rightBase = Offset(
        center.dx + math.cos(angle + halfSpanRad) * rimR,
        center.dy + math.sin(angle + halfSpanRad) * rimR,
      );

      final path = Path()
        ..moveTo(leftBase.dx, leftBase.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(rightBase.dx, rightBase.dy)
        ..close();

      final beamColor = aura.hasSunbeams
          ? (isSupreme
              ? aura.colors[i % aura.colors.length]
              : (isPrimary
                  ? const Color(0xFFE68A00)
                  : const Color(0xFFFFB300)))
          : aura.glowColor;

      final startPt = Offset(
        center.dx + math.cos(angle) * rimR,
        center.dy + math.sin(angle) * rimR,
      );
      final rayPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.center,
          end: Alignment(math.cos(angle), math.sin(angle)),
          colors: [
            beamColor.withOpacity(isSupreme ? 0.96 : (aura.hasSunbeams ? 0.90 : 0.78)),
            beamColor.withOpacity(isSupreme ? 0.42 : (aura.hasSunbeams ? 0.30 : 0.18)),
          ],
        ).createShader(Rect.fromPoints(startPt, tip));

      canvas.drawPath(path, rayPaint);

      // Sharp glowing core needle along each beam
      final needlePaint = Paint()
        ..color = (aura.hasSunbeams
                ? (isSupreme
                    ? const Color(0xFFFFF59D)
                    : const Color(0xFFFFC107))
                : aura.glowColor)
            .withOpacity(
                isPrimary ? (aura.hasSunbeams ? 0.95 : 0.85) : 0.65)
        ..strokeWidth = isPrimary ? (isSupreme ? 2.4 : (aura.hasSunbeams ? 1.9 : 1.5)) : 1.1
        ..strokeCap = StrokeCap.round;
      final needleEnd = Offset(
        center.dx + math.cos(angle) * (rimR + rayLen * 0.92),
        center.dy + math.sin(angle) * (rimR + rayLen * 0.92),
      );
      canvas.drawLine(startPt, needleEnd, needlePaint);

      // Luminous star glint at the tip of every primary 600+ ray
      if (isSupreme && isPrimary && i % 4 == 0) {
        canvas.drawCircle(
          tip,
          2.2,
          Paint()..color = const Color(0xFFFFF9C4).withOpacity(0.95),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AuraRaysPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.aura.minScore != aura.minScore ||
      oldDelegate.avatarRadius != avatarRadius ||
      oldDelegate.foregroundLayer != foregroundLayer;
}
