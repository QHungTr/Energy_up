import '../models/hawkins.dart';

/// Result returned by the Beta AI Face Recognition camera scanner.
class FaceAiScanResult {
  final String emotionKey;
  final String labelVi;
  final String labelEn;
  final int score;
  final String emoji;
  final int confidence;
  final String summaryVi;
  final String summaryEn;
  final String engine; // 'mediapipe' | 'local_vision' | 'preview'

  const FaceAiScanResult({
    required this.emotionKey,
    required this.labelVi,
    required this.labelEn,
    required this.score,
    required this.emoji,
    required this.confidence,
    required this.summaryVi,
    required this.summaryEn,
    this.engine = 'mediapipe',
  });

  bool get isHigh => score >= 200;

  HawkinsLevel get level => getLevelForScore(score);

  Emotion toEmotion({required bool vi}) {
    // Prefer matching built-in Emotion if exact key exists, otherwise wrap as custom
    for (final e in emotions) {
      if (e.label == emotionKey) {
        return Emotion(
          'face_${e.id}',
          e.label,
          emoji.isNotEmpty ? emoji : e.emoji,
          score,
          isHigh ? 'high' : 'low',
        );
      }
    }
    return Emotion(
      'face_${emotionKey.toLowerCase()}',
      vi ? labelVi : labelEn,
      emoji.isNotEmpty ? emoji : '✨',
      score,
      isHigh ? 'high' : 'low',
    );
  }
}
