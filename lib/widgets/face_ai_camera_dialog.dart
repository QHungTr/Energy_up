import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../models/face_ai_result.dart';
import '../theme/app_theme.dart';
import 'face_ai_camera_view.dart';

/// Opens the experimental AI Face Recognition (Beta) camera modal dialog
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

    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Beta badge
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
                              vi
                                  ? 'AI Face Recognition'
                                  : 'AI Face Recognition',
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
                              ? 'Xác nhận biểu cảm khuôn mặt qua camera để gợi ý trạng thái'
                              : 'Read your facial expression via camera to estimate your state',
                          style: AppText.sans(
                              size: 11.5, color: AppColors.muted),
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
              const SizedBox(height: 12),

              // Live Camera + AI Scanner View
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: FaceAiCameraView(
                  lang: vi ? 'vi' : 'en',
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
                    border: Border.all(color: accent.withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(res.emoji, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  vi ? res.labelVi : res.labelEn,
                                  style: AppText.serif(
                                    size: 16,
                                    weight: FontWeight.w700,
                                    color: AppColors.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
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
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if ((vi ? res.summaryVi : res.summaryEn).isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          vi ? res.summaryVi : res.summaryEn,
                          style: AppText.sans(
                            size: 12.2,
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
              Text(
                vi
                    ? 'Lưu ý (Beta): AI Face Recognition đang trong giai đoạn thử nghiệm, chỉ xử lý cục bộ trên thiết bị và không lưu ảnh mặt lên máy chủ. Bạn có thể tự chỉnh lại trạng thái nếu thấy chưa chính xác.'
                    : 'Beta notice: AI Face Recognition is experimental, runs locally on-device without uploading camera frames, and you can adjust the result anytime.',
                style: AppText.sans(
                  size: 11,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 14),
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
}
