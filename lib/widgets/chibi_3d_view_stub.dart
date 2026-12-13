import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Interactive 3D-perspective Doctor card used on Android & headless widget tests.
class Chibi3dView extends StatefulWidget {
  final String mood;
  final String emotion;
  final String lang;
  final String doctorName;
  final bool interactive;
  final String? emote;
  final int emoteSeq;
  final double height;
  final VoidCallback? onTap;
  final ValueChanged<String>? onEmote;

  const Chibi3dView({
    super.key,
    required this.mood,
    this.emotion = 'neutral',
    required this.lang,
    this.doctorName = '',
    this.interactive = true,
    this.emote,
    this.emoteSeq = 0,
    this.height = 330,
    this.onTap,
    this.onEmote,
  });

  @override
  State<Chibi3dView> createState() => _Chibi3dViewState();
}

class _Chibi3dViewState extends State<Chibi3dView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  double _rotY = 0;
  double _rotX = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final en = widget.lang == 'en';
    final name = widget.doctorName.trim().isNotEmpty
        ? widget.doctorName.trim()
        : (en ? 'Your Doctor' : 'Bác sĩ của bạn');
    final moodColor = widget.mood == 'listening' || widget.mood == 'alert'
        ? AppColors.pink
        : (widget.emotion == 'cry' || widget.emotion == 'sad')
            ? const Color(0xFF4E8BE0)
            : (widget.emotion == 'happy' ||
                    widget.emotion == 'dance' ||
                    widget.emotion == 'love')
                ? const Color(0xFFEC7FA9)
                : widget.mood == 'thinking'
                    ? AppColors.gold
                    : AppColors.teal;

    return GestureDetector(
      onPanUpdate: (d) {
        setState(() {
          _rotY = (_rotY + d.delta.dx * 0.012).clamp(-0.65, 0.65);
          _rotX = (_rotX - d.delta.dy * 0.008).clamp(-0.3, 0.3);
        });
      },
      onPanEnd: (_) => setState(() {
        _rotY = 0;
        _rotX = 0;
      }),
      onTap: () {
        if (widget.onEmote != null) {
          widget.onEmote!('wave');
        } else {
          widget.onTap?.call();
        }
      },
      child: Container(
        width: double.infinity,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const RadialGradient(
            center: Alignment(0, -0.2),
            radius: 0.9,
            colors: [Color(0xFFFFFBF4), Color(0xFFEAF3EC), Color(0xFFDCECE0)],
          ),
          border: Border.all(color: moodColor.withOpacity(0.32)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _anim,
              builder: (_, __) {
                final bob = math.sin(_anim.value * math.pi) * 6;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002)
                    ..rotateY(_rotY)
                    ..rotateX(_rotX)
                    ..translate(0.0, -bob),
                  child: Image.asset(
                    'assets/chibi_doctor.png',
                    height: widget.height * 0.78,
                    fit: BoxFit.contain,
                  ),
                );
              },
            ),
            Positioned(
              bottom: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: moodColor.withOpacity(0.28)),
                ),
                child: Text(
                  en ? 'Tap $name to talk' : 'Chạm vào $name để trò chuyện',
                  style: AppText.sans(size: 10.5, color: AppColors.textSoft),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
