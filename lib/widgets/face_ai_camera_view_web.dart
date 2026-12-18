import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../models/face_ai_result.dart';

/// Live Web Camera + Beta AI Face Recognition view embedded via iframe
/// (`web/face_ai_beta.html`) with explicit `camera` permission.
class FaceAiCameraView extends StatefulWidget {
  final String lang;
  final ValueChanged<FaceAiScanResult> onResult;

  const FaceAiCameraView({
    super.key,
    required this.lang,
    required this.onResult,
  });

  @override
  State<FaceAiCameraView> createState() => _FaceAiCameraViewState();
}

class _FaceAiCameraViewState extends State<FaceAiCameraView> {
  static int _seq = 0;
  late final String _viewType;
  web.HTMLIFrameElement? _iframe;
  StreamSubscription<web.MessageEvent>? _msgSub;

  @override
  void initState() {
    super.initState();
    _seq++;
    _viewType = 'energyup-face-ai-beta-$_seq';
    final langParam = widget.lang == 'en' ? 'en' : 'vi';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final el = web.HTMLIFrameElement()
        ..src = './face_ai_beta.html?v=3&lang=$langParam'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '16px'
        ..allow = 'camera; microphone';
      _iframe = el;
      return el;
    });

    _msgSub = web.window.onMessage.listen((event) {
      final raw = event.data?.dartify();
      if (raw is Map && raw['type']?.toString() == 'face_emotion_result') {
        final score = (raw['score'] is num) ? (raw['score'] as num).round() : 250;
        final conf =
            (raw['confidence'] is num) ? (raw['confidence'] as num).round() : 75;
        widget.onResult(
          FaceAiScanResult(
            emotionKey: raw['emotionKey']?.toString() ?? 'Neutral',
            labelVi: raw['labelVi']?.toString() ?? 'Bình thản',
            labelEn: raw['labelEn']?.toString() ?? 'Neutral',
            score: score.clamp(20, 1000),
            emoji: raw['emoji']?.toString() ?? '😌',
            confidence: conf.clamp(50, 99),
            summaryVi: raw['summaryVi']?.toString() ?? '',
            summaryEn: raw['summaryEn']?.toString() ?? '',
            engine: raw['engine']?.toString() ?? 'mediapipe',
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    try {
      _iframe?.contentWindow?.postMessage({'type': 'stop_camera'}.jsify(), '*'.toJS);
    } catch (_) {}
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 365,
      width: double.infinity,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
