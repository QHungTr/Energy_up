import 'package:flutter/material.dart';

import '../models/face_ai_result.dart';
import '../services/face_timeline_analyzer.dart';
import '../theme/app_theme.dart';

/// Non-web / test fallback view for Beta AI Face Recognition camera scanner.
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
  bool _scanning = false;

  Future<void> _runPreviewScan(FaceAiScanResult sample) async {
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() => _scanning = false);
    widget.onResult(sample);
  }

  FaceAiScanResult _buildMaskedFatigueSample() {
    // Simulates: 0–3.2s tired/droopy eyes -> 3.3–5.0s sudden forced smile at end
    final frames = <FaceFrameObservation>[];
    for (var i = 0; i < 30; i++) {
      final tMs = (i * 170).clamp(0, 4950);
      if (tMs < 3300) {
        frames.add(FaceFrameObservation(
          tMs: tMs,
          probs: const {'fatigue': 0.68, 'sadness': 0.14, 'calm_neutral': 0.12, 'joy': 0.02},
          ear: 0.20,
          perclosHit: true,
          au12Smile: 0.04,
          au6Cheek: 0.02,
          upperFatigue: 0.65,
        ));
      } else {
        frames.add(FaceFrameObservation(
          tMs: tMs,
          probs: const {'joy': 0.56, 'warm_smile': 0.20, 'fatigue': 0.14, 'calm_neutral': 0.08},
          ear: 0.215,
          perclosHit: true,
          au12Smile: 0.55,
          au6Cheek: 0.07,
          upperFatigue: 0.45,
        ));
      }
    }
    return FaceTimelineAnalyzer.evaluate5sTimeline(frames, engine: 'preview');
  }

  @override
  Widget build(BuildContext context) {
    final vi = widget.lang != 'en';
    final isCalibMode = widget.mode == 'calibrate';
    if (isCalibMode) {
      return Container(
        constraints: const BoxConstraints(minHeight: 230),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B3431), Color(0xFF1E2321)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.teal.withOpacity(0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.face_retouching_natural_rounded,
                size: 38, color: Color(0xFF8DE4AC)),
            const SizedBox(height: 8),
            Text(
              vi
                  ? 'Hiệu chuẩn khuôn mặt gốc chuyên sâu (7 giây · 3 giai đoạn)'
                  : 'Deep Resting Face Calibration (7s · 3 Stages)',
              textAlign: TextAlign.center,
              style: AppText.sans(
                  size: 12.5, weight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => widget.onCalibrationChanged?.call(true),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: Text(
                    vi ? 'Hiệu chuẩn chuyên sâu (7s)' : 'Run 7s Calibration',
                    style: AppText.sans(
                        size: 12, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFFAB91),
                    side: const BorderSide(color: Color(0xFFFFAB91)),
                  ),
                  onPressed: () => widget.onCalibrationChanged?.call(false),
                  child: Text(
                    vi ? 'Xóa hiệu chuẩn' : 'Reset calibration',
                    style: AppText.sans(
                        size: 11.5,
                        weight: FontWeight.w700,
                        color: const Color(0xFFFFAB91)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 230),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B3431), Color(0xFF1E2321)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.teal.withOpacity(0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pink.withOpacity(0.85),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'AI FACE RECOGNITION · 5S STRICT BETA',
              style: AppText.sans(
                size: 10,
                weight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.7,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Icon(Icons.face_retouching_natural_rounded,
              size: 38, color: Color(0xFF8DE4AC)),
          const SizedBox(height: 8),
          Text(
            vi
                ? 'Quét toàn chuỗi 5 giây (4 AI) kiểm tra biểu cảm thật & đổi nét mặt'
                : '5-Second Full-Timeline Scan (4 AIs) verifying genuine vs forced expressions',
            textAlign: TextAlign.center,
            style: AppText.sans(
                size: 12, weight: FontWeight.w600, color: Colors.white),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: _scanning
                    ? null
                    : () => _runPreviewScan(
                          const FaceAiScanResult(
                            emotionKey: 'Joy',
                            labelVi: 'Cười rạng rỡ chân thực · Niềm vui',
                            labelEn: 'Genuine Radiant Smile · Joy',
                            score: 540,
                            emoji: '☀️',
                            confidence: 92,
                            authenticityScore: 94,
                            authenticityStatus: 'authentic',
                            authenticityBadgeVi:
                                'Biểu cảm nhất quán & chân thực (5s)',
                            authenticityBadgeEn:
                                'Consistent & Genuine Expression (5s)',
                            timelinePhases: [
                              FaceTimelinePhase(
                                stageVi: 'Đầu phiên',
                                stageEn: 'Early',
                                timeRange: '0–1.7s',
                                emotionVi: 'Vui vẻ',
                                emotionEn: 'Joy',
                                emoji: '☀️',
                                score: 520,
                              ),
                              FaceTimelinePhase(
                                stageVi: 'Giữa phiên',
                                stageEn: 'Mid',
                                timeRange: '1.7–3.4s',
                                emotionVi: 'Vui vẻ',
                                emotionEn: 'Joy',
                                emoji: '☀️',
                                score: 540,
                              ),
                              FaceTimelinePhase(
                                stageVi: 'Cuối phiên',
                                stageEn: 'Late',
                                timeRange: '3.4–5.0s',
                                emotionVi: 'Vui vẻ',
                                emotionEn: 'Joy',
                                emoji: '☀️',
                                score: 540,
                              ),
                            ],
                            scanDurationSec: 5,
                            sampleCount: 36,
                            perclosPct: 6,
                            duchennePct: 86,
                            summaryVi:
                                'Khóe miệng nâng rõ cùng cơ gò má Duchenne (AU6 86%) ổn định xuyên suốt 5 giây — năng lượng Mức Cao (540).',
                            summaryEn:
                                'Consistent Duchenne smile (AU6 86%) across all 5 seconds — rated High energy (540).',
                            engine: 'preview',
                          ),
                        ),
                icon: const Icon(Icons.camera_alt_rounded, size: 16),
                label: Text(
                  vi ? 'Quét biểu cảm (Beta)' : 'Scan Expression (Beta)',
                  style: AppText.sans(
                      size: 12, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFFD54F),
                  side: const BorderSide(color: Color(0xFFFFD54F)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                onPressed: _scanning
                    ? null
                    : () => _runPreviewScan(_buildMaskedFatigueSample()),
                icon: const Icon(Icons.verified_user_outlined, size: 15),
                label: Text(
                  vi ? 'Test: Mệt → Cười cuối' : 'Test: Tired → Late Smile',
                  style: AppText.sans(
                      size: 11.5,
                      weight: FontWeight.w700,
                      color: const Color(0xFFFFD54F)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
