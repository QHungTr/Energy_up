import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/face_ai_result.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'face_ai_camera_view.dart';

/// Opens the Settings Face AI Calibration dialog (guide clip replay, 7s deep
/// resting face calibration, and reset).
Future<void> showFaceAiCalibrationDialog(
  BuildContext context, {
  required bool vi,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _FaceAiCalibrationDialog(vi: vi),
  );
}

/// Opens the experimental AI Face Recognition (Beta) 5-second strict camera modal
/// and returns the evaluated [FaceAiScanResult] when the user applies it.
Future<FaceAiScanResult?> showFaceAiRecognitionDialog(
  BuildContext context, {
  required bool vi,
  required Strings s,
}) {
  return showDialog<FaceAiScanResult?>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _FaceAiRecognitionDialog(vi: vi, s: s),
  );
}

class _FaceAiRecognitionDialog extends StatefulWidget {
  final bool vi;
  final Strings s;
  const _FaceAiRecognitionDialog({required this.vi, required this.s});

  @override
  State<_FaceAiRecognitionDialog> createState() =>
      _FaceAiRecognitionDialogState();
}

class _FaceAiRecognitionDialogState extends State<_FaceAiRecognitionDialog> {
  FaceAiScanResult? _result;

  @override
  Widget build(BuildContext context) {
    final vi = widget.vi;
    final res = _result;
    final accent = res == null
        ? AppColors.teal
        : (res.isHigh ? AppColors.teal : AppColors.pink);
    const warnColor = Color(0xFFD97706);

    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Beta badge (pinned)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.teal.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.face_retouching_natural_rounded,
                      size: 20,
                      color: AppColors.teal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'AI Face Recognition',
                              style: AppText.serif(
                                size: 17.5,
                                weight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.pink.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: AppColors.pink.withOpacity(0.4)),
                              ),
                              child: Text(
                                vi
                                    ? 'BETA · Đang thử nghiệm'
                                    : 'BETA · Experimental',
                                style: AppText.sans(
                                  size: 10,
                                  weight: FontWeight.w800,
                                  color: AppColors.pink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vi
                              ? 'Quét liên tục 5 giây từ đầu đến cuối · Đánh giá khắt khe biểu cảm thật & đổi nét mặt'
                              : 'Continuous 5-second timeline scan · Strict check for genuine vs shifted expressions',
                          style: AppText.sans(
                              size: 11.4, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: AppColors.muted),
                    onPressed: () => Navigator.of(context).pop(null),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [

              // Live Camera + 8-AI 20-Expression 5s Strict AI Scanner View
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: FaceAiCameraView(
                  lang: vi ? 'vi' : 'en',
                  mode: 'scan',
                  onCalibrationStatusSync: (done) {
                    try {
                      context.read<AppState>().setFaceCalibrated(done);
                    } catch (_) {}
                  },
                  onCalibrationChanged: (done) {
                    try {
                      context.read<AppState>().setFaceCalibrated(done);
                    } catch (_) {}
                  },
                  onResult: (scan) {
                    if (!mounted) return;
                    setState(() => _result = scan);
                  },
                ),
              ),

              if (res != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (res.hasAuthenticityWarning ? warnColor : accent)
                          .withOpacity(0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(res.emoji, style: const TextStyle(fontSize: 25)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  vi ? res.labelVi : res.labelEn,
                                  style: AppText.serif(
                                    size: 15.8,
                                    weight: FontWeight.w700,
                                    color: AppColors.text,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        res.isHigh
                                            ? (vi
                                                ? 'Mức Cao · ${res.score}'
                                                : 'High · ${res.score}')
                                            : (vi
                                                ? 'Mức Thấp · ${res.score}'
                                                : 'Low · ${res.score}'),
                                        style: AppText.sans(
                                          size: 10.5,
                                          weight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.paper,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${widget.s.levelName(res.level.name)} · ${res.confidence}%',
                                        style: AppText.sans(
                                          size: 10.5,
                                          weight: FontWeight.w600,
                                          color: AppColors.textSoft,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (res.hasAuthenticityWarning
                                                ? warnColor
                                                : AppColors.teal)
                                            .withOpacity(0.15),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: (res.hasAuthenticityWarning
                                                  ? warnColor
                                                  : AppColors.teal)
                                              .withOpacity(0.45),
                                        ),
                                      ),
                                      child: Text(
                                        vi
                                            ? 'Độ chân thực ${res.authenticityScore}%'
                                            : 'Authenticity ${res.authenticityScore}%',
                                        style: AppText.sans(
                                          size: 10.3,
                                          weight: FontWeight.w700,
                                          color: res.hasAuthenticityWarning
                                              ? warnColor
                                              : AppColors.teal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Authenticity / Anti-Masking Verdict Pill
                      if ((vi
                              ? res.authenticityBadgeVi
                              : res.authenticityBadgeEn)
                          .isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: (res.hasAuthenticityWarning
                                    ? warnColor
                                    : AppColors.teal)
                                .withOpacity(0.12),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: (res.hasAuthenticityWarning
                                      ? warnColor
                                      : AppColors.teal)
                                  .withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                res.hasAuthenticityWarning
                                    ? Icons.warning_amber_rounded
                                    : Icons.verified_rounded,
                                size: 16,
                                color: res.hasAuthenticityWarning
                                    ? warnColor
                                    : AppColors.teal,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  vi
                                      ? res.authenticityBadgeVi
                                      : res.authenticityBadgeEn,
                                  style: AppText.sans(
                                    size: 11.4,
                                    weight: FontWeight.w700,
                                    color: res.hasAuthenticityWarning
                                        ? const Color(0xFF9A4D10)
                                        : AppColors.teal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // 3-Phase 5-Second Full Timeline Strip (Early -> Mid -> Late)
                      if (res.timelinePhases.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Text(
                          vi
                              ? 'DIỄN BIẾN BIỂU CẢM 5 GIÂY (ĐẦU → CUỐI)'
                              : '5-SECOND EXPRESSION TIMELINE (START → END)',
                          style: AppText.sans(
                            size: 9.8,
                            weight: FontWeight.w800,
                            color: AppColors.muted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            for (var i = 0;
                                i < res.timelinePhases.length;
                                i++) ...[
                              if (i > 0)
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 3),
                                  child: Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 13,
                                    color: AppColors.muted,
                                  ),
                                ),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.paper,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.muted.withOpacity(0.22),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        res.timelinePhases[i].timeRange,
                                        style: AppText.sans(
                                          size: 9.5,
                                          weight: FontWeight.w700,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${res.timelinePhases[i].emoji} ${vi ? res.timelinePhases[i].emotionVi : res.timelinePhases[i].emotionEn}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.sans(
                                          size: 10.8,
                                          weight: FontWeight.w700,
                                          color: AppColors.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],

                      // Biometric Audit Metrics (Sample Count, PERCLOS, Blinks, Duchenne AU6, Calibration)
                      if (res.sampleCount > 1 ||
                          res.duchennePct >= 0 ||
                          res.normalBlinkCount > 0 ||
                          res.isCalibrated) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            if (res.isCalibrated)
                              _metricChip(
                                vi
                                    ? '✓ Đã hiệu chuẩn mặt gốc'
                                    : '✓ Resting Face Calibrated',
                              ),
                            if (res.sampleCount > 0)
                              _metricChip(
                                vi
                                    ? '${res.sampleCount} khung / ${res.scanDurationSec}s'
                                    : '${res.sampleCount} frames / ${res.scanDurationSec}s',
                              ),
                            if (res.normalBlinkCount > 0)
                              _metricChip(
                                vi
                                    ? 'Chớp mắt tự nhiên: ${res.normalBlinkCount} (đã lọc)'
                                    : 'Normal blinks: ${res.normalBlinkCount} (filtered)',
                              ),
                            if (res.slowBlinkCount > 0)
                              _metricChip(
                                vi
                                    ? 'Nhắm mắt chậm: ${res.slowBlinkCount}'
                                    : 'Slow blinks: ${res.slowBlinkCount}',
                                warn: true,
                              ),
                            _metricChip(
                              vi
                                  ? 'Mí nặng (PERCLOS): ${res.perclosPct}%'
                                  : 'Eye Fatigue (PERCLOS): ${res.perclosPct}%',
                              warn: res.perclosPct >= 18,
                            ),
                            if (res.duchennePct >= 0)
                              _metricChip(
                                vi
                                    ? 'Cười thật: ${res.duchennePct}%'
                                    : 'Smile Auth: ${res.duchennePct}%',
                                warn: res.duchennePct < 40,
                              ),
                          ],
                        ),
                      ],

                      if ((vi ? res.summaryVi : res.summaryEn).isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          vi ? res.summaryVi : res.summaryEn,
                          style: AppText.sans(
                            size: 11.9,
                            color: AppColors.textSoft,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: Material(
                  color: AppColors.teal.withOpacity(0.06),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: AppColors.teal.withOpacity(0.22)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    title: Text(
                      vi
                          ? 'Thư viện 20 biểu cảm con người AI quét được (8 AI · 52 FACS)'
                          : '20 Human Expressions Library Detected by 8 AIs · 52 FACS',
                      style: AppText.sans(
                        size: 11.2,
                        weight: FontWeight.w700,
                        color: AppColors.teal,
                      ),
                    ),
                    children: [
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: (vi
                                ? const [
                                    '🕊 Bình an', '☀️ Vui vẻ', '🎉 Phấn khích', '💡 Ngỡ ngàng',
                                    '🎯 Tập trung', '✨ Ngạc nhiên', '😊 Hài lòng', '💪 Tự tin',
                                    '😌 Bình thản', '😒 Hoài nghi', '🤢 Chán ghét', '😤 Tức giận',
                                    '😕 Bối rối', '😰 Lo âu', '😣 Căng thẳng', '😨 Hoảng sợ',
                                    '😢 Trầm buồn', '😑 Chán nản', '😮‍💨 Mệt mỏi', '😔 Ngại ngùng',
                                  ]
                                : const [
                                    '🕊 Peaceful', '☀️ Joy', '🎉 Excited', '💡 Awe',
                                    '🎯 Focused', '✨ Surprised', '😊 Content', '💪 Confident',
                                    '😌 Neutral', '😒 Skeptical', '🤢 Disgust', '😤 Angry',
                                    '😕 Confused', '😰 Anxious', '😣 Stressed', '😨 Fearful',
                                    '😢 Sad', '😑 Bored', '😮‍💨 Fatigued', '😔 Downcast',
                                  ])
                            .map((label) => _metricChip(label))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                vi
                    ? 'Lưu ý (Beta): Hội đồng 8 AI (MobileViT-MTL + HSEmotion EfficientNet & MobileFaceNet Valence/Arousal + Microsoft FER+ 8 lớp + AffectNet + FaceAPI + Mini-Xception + 52-FACS 3D) chạy cục bộ trên thiết bị, không gửi ảnh lên máy chủ.'
                    : 'Beta notice: 8-AI Ensemble (MobileViT-MTL + HSEmotion EfficientNet & MobileFaceNet Valence/Arousal + Microsoft FER+ 8-class + AffectNet + FaceAPI + Mini-Xception + 52-FACS 3D) runs strictly on-device without uploading frames.',
                style: AppText.sans(
                  size: 10.8,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.muted,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(null),
                      child: Text(
                        vi ? 'Đóng' : 'Close',
                        style: AppText.sans(size: 13, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                  if (res != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(res),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: Text(
                          vi
                              ? 'Dùng trạng thái này'
                              : 'Use this expression',
                          style: AppText.sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricChip(String text, {bool warn = false}) {
    final c = warn ? const Color(0xFFD97706) : AppColors.textSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: warn ? c.withOpacity(0.12) : AppColors.paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: warn ? c.withOpacity(0.45) : AppColors.muted.withOpacity(0.22),
        ),
      ),
      child: Text(
        text,
        style: AppText.sans(
          size: 10.2,
          weight: FontWeight.w600,
          color: c,
        ),
      ),
    );
  }
}

class _FaceAiCalibrationDialog extends StatefulWidget {
  final bool vi;
  const _FaceAiCalibrationDialog({required this.vi});

  @override
  State<_FaceAiCalibrationDialog> createState() =>
      _FaceAiCalibrationDialogState();
}

class _FaceAiCalibrationDialogState extends State<_FaceAiCalibrationDialog> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final vi = widget.vi;
    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.teal.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.center_focus_strong_rounded,
                      size: 20,
                      color: AppColors.teal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vi
                              ? 'Hiệu chuẩn khuôn mặt (AI Face)'
                              : 'Face AI Calibration',
                          style: AppText.serif(
                            size: 17.5,
                            weight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vi
                              ? 'Hiệu chuẩn sâu 7 giây (nhìn thẳng · xoay nhẹ & chớp mắt · khóa chuẩn) để loại bỏ sai số cơ địa.'
                              : 'Deep 7-second baseline calibration (frontal · slight turn & blink · lock) to eliminate resting-face bias.',
                          style: AppText.sans(
                              size: 11.4, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: AppColors.muted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: FaceAiCameraView(
                  lang: vi ? 'vi' : 'en',
                  mode: 'calibrate',
                  onResult: (_) {},
                  onCalibrationStatusSync: (done) {
                    try {
                      context.read<AppState>().setFaceCalibrated(done);
                    } catch (_) {}
                  },
                  onCalibrationChanged: (done) {
                    try {
                      context.read<AppState>().setFaceCalibrated(done);
                    } catch (_) {}
                    if (!mounted) return;
                    setState(() {
                      _statusMsg = done
                          ? (vi
                              ? '✓ Đã lưu hồ sơ khuôn mặt gốc thành công! Từ giờ quét mặt sẽ đi thẳng vào quét 5s.'
                              : '✓ Resting face baseline saved! Future scans go directly to 5s expression scan.')
                          : (vi
                              ? 'Đã xóa dữ liệu hiệu chuẩn cũ. Lần quét mặt tiếp theo sẽ hiện lại clip hướng dẫn & hiệu chuẩn 1 lần.'
                              : 'Calibration cleared. Next face scan will show the onboarding clip & one-time calibration.');
                    });
                  },
                ),
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.teal.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.teal.withOpacity(0.35)),
                  ),
                  child: Text(
                    _statusMsg!,
                    style: AppText.sans(
                      size: 11.8,
                      weight: FontWeight.w600,
                      color: AppColors.teal,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.muted,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  vi ? 'Đóng' : 'Close',
                  style: AppText.sans(size: 13, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
