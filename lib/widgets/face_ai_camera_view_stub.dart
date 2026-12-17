import 'package:flutter/material.dart';

import '../models/face_ai_result.dart';
import '../theme/app_theme.dart';

/// Non-web / test fallback view for Beta AI Face Recognition camera scanner.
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
  bool _scanning = false;

  Future<void> _runPreviewScan(FaceAiScanResult sample) async {
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() => _scanning = false);
    widget.onResult(sample);
  }

  @override
  Widget build(BuildContext context) {
    final vi = widget.lang != 'en';
    return Container(
      height: 240,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pink.withOpacity(0.85),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'AI FACE RECOGNITION · BETA',
              style: AppText.sans(
                size: 10,
                weight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.7,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Icon(Icons.face_retouching_natural_rounded,
              size: 40, color: Color(0xFF8DE4AC)),
          const SizedBox(height: 8),
          Text(
            vi
                ? 'Camera AI nhận diện biểu cảm khuôn mặt (Đang thử nghiệm)'
                : 'AI Facial Expression Camera (Experimental Beta)',
            textAlign: TextAlign.center,
            style: AppText.sans(
                size: 12.5, weight: FontWeight.w600, color: Colors.white),
          ),
          const SizedBox(height: 14),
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
                            labelVi: 'Cười rạng rỡ · Niềm vui',
                            labelEn: 'Radiant Smile · Joy',
                            score: 540,
                            emoji: '☀️',
                            confidence: 88,
                            summaryVi:
                                'Khóe miệng nâng rõ cùng ánh mắt cười tích cực — năng lượng ở Mức Cao (540).',
                            summaryEn:
                                'Uplifted smile and warm eyes — rated High energy (540).',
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
            ],
          ),
        ],
      ),
    );
  }
}
