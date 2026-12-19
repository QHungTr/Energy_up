import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../models/face_ai_result.dart';

/// Live Web Camera + 8-AI 20-Expression 5-Second Strict AI Face Recognition view embedded
/// via iframe (`web/face_ai_beta.html`) with explicit `camera` permission.
/// Supports `mode = 'scan'` (first-time guide clip + one-time 7s calibration, then direct 5s scan)
/// and `mode = 'calibrate'` (Settings recalibration & guide replay).
class FaceAiCameraView extends StatefulWidget {
  final String lang;
  final String mode;
  final ValueChanged<FaceAiScanResult> onResult;
  final ValueChanged<bool>? onCalibrationChanged;
  final ValueChanged<bool>? onCalibrationStatusSync;

  const FaceAiCameraView({
    super.key,
    required this.lang,
    this.mode = 'scan',
    required this.onResult,
    this.onCalibrationChanged,
    this.onCalibrationStatusSync,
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
    final modeParam = widget.mode == 'calibrate' ? 'calibrate' : 'scan';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final el = web.HTMLIFrameElement()
        ..src = './face_ai_beta.html?v=13&lang=$langParam&mode=$modeParam'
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
      if (raw is Map && raw['type']?.toString() == 'face_calibration_status') {
        widget.onCalibrationStatusSync?.call(raw['calibrated'] == true);
        return;
      }
      if (raw is Map && raw['type']?.toString() == 'face_calibration_saved') {
        widget.onCalibrationChanged?.call(true);
        return;
      }
      if (raw is Map && raw['type']?.toString() == 'face_calibration_cleared') {
        widget.onCalibrationChanged?.call(false);
        return;
      }
      if (raw is Map && raw['type']?.toString() == 'face_emotion_result') {
        final score = (raw['score'] is num) ? (raw['score'] as num).round() : 250;
        final conf =
            (raw['confidence'] is num) ? (raw['confidence'] as num).round() : 75;
        final authScore = (raw['authenticityScore'] is num)
            ? (raw['authenticityScore'] as num).round().clamp(0, 100)
            : 85;
        final perclosPct = (raw['perclosPct'] is num)
            ? (raw['perclosPct'] as num).round().clamp(0, 100)
            : 0;
        final duchennePct = (raw['duchennePct'] is num)
            ? (raw['duchennePct'] as num).round().clamp(-1, 100)
            : -1;
        final sampleCount = (raw['sampleCount'] is num)
            ? (raw['sampleCount'] as num).round().clamp(0, 999)
            : 0;
        final scanDurationSec = (raw['scanDurationSec'] is num)
            ? (raw['scanDurationSec'] as num).round().clamp(0, 30)
            : 5;
        final normalBlinkCount = (raw['normalBlinkCount'] is num)
            ? (raw['normalBlinkCount'] as num).round().clamp(0, 99)
            : 0;
        final slowBlinkCount = (raw['slowBlinkCount'] is num)
            ? (raw['slowBlinkCount'] as num).round().clamp(0, 99)
            : 0;

        final rawPhases = raw['timelinePhases'];
        final phases = <FaceTimelinePhase>[];
        if (rawPhases is List) {
          for (final item in rawPhases) {
            if (item is Map) {
              phases.add(FaceTimelinePhase.fromMap(item));
            }
          }
        }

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
            authenticityScore: authScore,
            authenticityStatus:
                raw['authenticityStatus']?.toString() ?? 'authentic',
            authenticityBadgeVi: raw['authenticityBadgeVi']?.toString() ?? '',
            authenticityBadgeEn: raw['authenticityBadgeEn']?.toString() ?? '',
            timelinePhases: phases,
            shiftDetected: raw['shiftDetected'] == true,
            forcedSmileDetected: raw['forcedSmileDetected'] == true,
            scanDurationSec: scanDurationSec,
            sampleCount: sampleCount,
            perclosPct: perclosPct,
            duchennePct: duchennePct,
            normalBlinkCount: normalBlinkCount,
            slowBlinkCount: slowBlinkCount,
            isCalibrated: raw['isCalibrated'] == true,
            morphologyGuarded: raw['morphologyGuarded'] == true,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    try {
      _iframe?.contentWindow
          ?.postMessage({'type': 'stop_camera'}.jsify(), '*'.toJS);
    } catch (_) {}
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 445,
      width: double.infinity,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
