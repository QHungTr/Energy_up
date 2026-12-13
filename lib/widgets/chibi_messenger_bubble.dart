import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/check_in.dart';
import '../models/hawkins.dart';
import '../theme/app_theme.dart';

/// Miniature custom-drawn 3D Chibi Companion avatar icon matching the pastel
/// sky-blue TFT chibi character in `web/chibi_3d.html`.
class MiniChibi3DIcon extends StatelessWidget {
  final double size;
  final String expression; // 'worried' | 'frustrated' | 'care'
  final bool showAlertBadge;

  const MiniChibi3DIcon({
    super.key,
    this.size = 54,
    this.expression = 'worried',
    this.showAlertBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = expression == 'frustrated'
        ? const Color(0xFFE0533C)
        : const Color(0xFFE58C2D);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEBF7FC), Color(0xFFFFFBF4)],
              ),
              border: Border.all(
                color: badgeColor.withOpacity(0.85),
                width: 2.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: badgeColor.withOpacity(0.32),
                  blurRadius: 14,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: CustomPaint(
                size: Size.square(size),
                painter: _MiniChibi3DPainter(expression: expression),
              ),
            ),
          ),
          if (showAlertBadge)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: const Color(0xFFE53935),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE53935).withOpacity(0.42),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    '1',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniChibi3DPainter extends CustomPainter {
  final String expression;

  const _MiniChibi3DPainter({required this.expression});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Tiny white coat shoulders + teal collar accent at bottom
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.94),
          width: w * 0.64,
          height: h * 0.32,
        ),
        Radius.circular(w * 0.16),
      ),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(
      Offset(cx, h * 0.87),
      w * 0.055,
      Paint()..color = AppColors.teal,
    );

    // Chibi pastel sky-blue back hair silhouette
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.49),
        width: w * 0.78,
        height: h * 0.72,
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8BD6F6), Color(0xFF59AED9)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Chibi ahoge bounce hair strand on top
    final ahoge = Path()
      ..moveTo(cx - w * 0.02, h * 0.15)
      ..quadraticBezierTo(cx + w * 0.10, h * 0.02, cx + w * 0.16, h * 0.14)
      ..quadraticBezierTo(cx + w * 0.05, h * 0.12, cx - w * 0.02, h * 0.15)
      ..close();
    canvas.drawPath(ahoge, Paint()..color = const Color(0xFF69BEE8));

    // Chibi warm porcelain face circle
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.55),
        width: w * 0.60,
        height: h * 0.52,
      ),
      Paint()..color = const Color(0xFFFFEFE4),
    );

    // Front sky-blue bangs
    final bangs = Path()
      ..moveTo(cx - w * 0.30, h * 0.44)
      ..quadraticBezierTo(cx - w * 0.16, h * 0.25, cx, h * 0.36)
      ..quadraticBezierTo(cx + w * 0.16, h * 0.25, cx + w * 0.30, h * 0.44)
      ..quadraticBezierTo(cx + w * 0.16, h * 0.36, cx, h * 0.42)
      ..quadraticBezierTo(cx - w * 0.16, h * 0.36, cx - w * 0.30, h * 0.44)
      ..close();
    canvas.drawPath(bangs, Paint()..color = const Color(0xFF72C5ED));

    // Rosy cheeks
    final cheekPaint = Paint()..color = const Color(0xFFF6999E).withOpacity(0.55);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.16, h * 0.63),
        width: w * 0.11,
        height: h * 0.06,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.16, h * 0.63),
        width: w * 0.11,
        height: h * 0.06,
      ),
      cheekPaint,
    );

    // Big glossy anime eyes
    final eyeY = h * 0.56;
    for (final side in [-1, 1]) {
      final ex = cx + side * w * 0.125;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(ex, eyeY),
          width: w * 0.105,
          height: h * 0.12,
        ),
        Paint()..color = const Color(0xFF243254),
      );
      canvas.drawCircle(
        Offset(ex - w * 0.018, eyeY - h * 0.024),
        w * 0.022,
        Paint()..color = Colors.white,
      );
    }

    // Eyebrows & mouth matching worried vs overworked frustrated
    final browPaint = Paint()
      ..color = const Color(0xFF2B3042)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (expression == 'frustrated') {
      // Furrowed V-brows
      canvas.drawLine(
        Offset(cx - w * 0.18, h * 0.46),
        Offset(cx - w * 0.06, h * 0.49),
        browPaint,
      );
      canvas.drawLine(
        Offset(cx + w * 0.18, h * 0.46),
        Offset(cx + w * 0.06, h * 0.49),
        browPaint,
      );
      // Red cross anger vein at top right temple
      final vein = Paint()
        ..color = const Color(0xFFE04D4D)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final vx = cx + w * 0.21;
      final vy = h * 0.40;
      canvas.drawLine(Offset(vx - 3, vy - 1), Offset(vx - 1, vy - 3), vein);
      canvas.drawLine(Offset(vx + 3, vy - 1), Offset(vx + 1, vy - 3), vein);
      canvas.drawLine(Offset(vx - 3, vy + 1), Offset(vx - 1, vy + 3), vein);
      canvas.drawLine(Offset(vx + 3, vy + 1), Offset(vx + 1, vy + 3), vein);
      // Tense frown
      final frown = Path()
        ..moveTo(cx - w * 0.07, h * 0.69)
        ..lineTo(cx - w * 0.025, h * 0.665)
        ..lineTo(cx + w * 0.025, h * 0.69)
        ..lineTo(cx + w * 0.07, h * 0.665);
      canvas.drawPath(
        frown,
        Paint()
          ..color = const Color(0xFFC44545)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    } else {
      // Worried inner-upturned brows + nervous sweat bead + wavy ~ mouth
      canvas.drawLine(
        Offset(cx - w * 0.18, h * 0.49),
        Offset(cx - w * 0.07, h * 0.455),
        browPaint,
      );
      canvas.drawLine(
        Offset(cx + w * 0.18, h * 0.49),
        Offset(cx + w * 0.07, h * 0.455),
        browPaint,
      );
      // Blue sweat bead
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + w * 0.22, h * 0.46),
          width: w * 0.06,
          height: h * 0.085,
        ),
        Paint()..color = const Color(0xFF7EC8FF),
      );
      // Wavy worried mouth
      final mouth = Path()
        ..moveTo(cx - w * 0.065, h * 0.68)
        ..quadraticBezierTo(cx - w * 0.02, h * 0.655, cx, h * 0.68)
        ..quadraticBezierTo(cx + w * 0.02, h * 0.705, cx + w * 0.065, h * 0.68);
      canvas.drawPath(
        mouth,
        Paint()
          ..color = const Color(0xFFB8626B)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniChibi3DPainter oldDelegate) =>
      oldDelegate.expression != expression;
}

/// Messenger-style floating mini 3D Chibi reminder bubble that appears when
/// today's energy score drops below 200 (< Courage threshold).
class ChibiMessengerBubble extends StatefulWidget {
  final int lowScore;
  final CheckIn? latestCheckIn;
  final String doctorName;
  final bool vi;
  final VoidCallback onOpenCompanion;
  final VoidCallback onDismiss;

  const ChibiMessengerBubble({
    super.key,
    required this.lowScore,
    this.latestCheckIn,
    required this.doctorName,
    required this.vi,
    required this.onOpenCompanion,
    required this.onDismiss,
  });

  @override
  State<ChibiMessengerBubble> createState() => _ChibiMessengerBubbleState();
}

class _ChibiMessengerBubbleState extends State<ChibiMessengerBubble> {
  bool _expanded = true;
  double _dx = 0;
  double _dy = 0;

  String get _expression {
    final emo = (widget.latestCheckIn?.emotion ?? '').toLowerCase();
    if (emo.contains('anger') || emo.contains('tức') || emo.contains('frustrat')) {
      return 'frustrated';
    }
    return 'worried';
  }

  String _reminderText(String? emotionName) {
    final lvl = getLevelForScore(widget.lowScore);
    if (!widget.vi) {
      if (_expression == 'frustrated') {
        return 'Hey, your energy today is low (${widget.lowScore}). Taking on too much? Pause for a breath and talk with me!';
      }
      return 'Your energy today is dipping (${widget.lowScore}${emotionName != null ? ' · $emotionName' : ''}). Remember you do not have to carry it alone—tap to chat with me!';
    }
    if (_expression == 'frustrated') {
      return 'Năng lượng hôm nay đang thấp (${widget.lowScore} · ${lvl.name}) do căng thẳng hay làm việc quá nhiều đúng không? Nghỉ tay chút rồi tâm sự với mình nhé!';
    }
    return 'Hôm nay điểm năng lượng hơi thấp (${widget.lowScore}). Mình đang hơi lo cho bạn nè — bấm vào đây để tâm sự hoặc nghỉ ngơi nhẹ nhé!';
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < 600;
    final bubbleMaxW = math.min(268.0, size.width - 104);
    final baseRight = isMobile ? 12.0 : 22.0;
    final baseBottom = isMobile ? 84.0 : 24.0;

    final clampedRight =
        (baseRight - _dx).clamp(8.0, math.max(8.0, size.width - 72.0)).toDouble();
    final clampedBottom = (baseBottom - _dy)
        .clamp(12.0, math.max(12.0, size.height - 180.0))
        .toDouble();

    return Positioned(
      right: clampedRight,
      bottom: clampedBottom,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _dx += details.delta.dx;
            _dy += details.delta.dy;
          });
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_expanded) ...[
              Material(
                color: Colors.transparent,
                child: Container(
                  width: bubbleMaxW,
                  padding: const EdgeInsets.fromLTRB(13, 10, 12, 11),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(6),
                    ),
                    border: Border.all(
                      color: AppColors.pink.withOpacity(0.38),
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5D4B36).withOpacity(0.16),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.pink.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${widget.doctorName} · ${widget.lowScore}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.sans(
                                    size: 10.5,
                                    weight: FontWeight.w700,
                                    color: AppColors.pink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => setState(() => _expanded = false),
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.remove_rounded,
                                size: 15,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: widget.onDismiss,
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _reminderText(widget.latestCheckIn?.emotion),
                        style: AppText.sans(
                          size: 12,
                          color: AppColors.textSoft,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: widget.onOpenCompanion,
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: Text(
                            widget.vi ? 'Trò chuyện ngay' : 'Chat now',
                            style: AppText.sans(
                              size: 11.8,
                              weight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: MiniChibi3DIcon(
                size: 54,
                expression: _expression,
                showAlertBadge: !_expanded,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
