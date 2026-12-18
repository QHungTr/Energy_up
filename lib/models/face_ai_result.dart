import '../models/hawkins.dart';

/// A chronological segment inside the 5-second strict face expression scan
/// (e.g., Early 0–1.7s, Mid 1.7–3.4s, Late 3.4–5.0s).
class FaceTimelinePhase {
  final String stageVi;
  final String stageEn;
  final String timeRange;
  final String emotionVi;
  final String emotionEn;
  final String emoji;
  final int score;

  const FaceTimelinePhase({
    required this.stageVi,
    required this.stageEn,
    required this.timeRange,
    required this.emotionVi,
    required this.emotionEn,
    required this.emoji,
    required this.score,
  });

  factory FaceTimelinePhase.fromMap(Map<dynamic, dynamic> raw) {
    return FaceTimelinePhase(
      stageVi: raw['stageVi']?.toString() ?? '',
      stageEn: raw['stageEn']?.toString() ?? '',
      timeRange: raw['timeRange']?.toString() ?? '',
      emotionVi: raw['emotionVi']?.toString() ?? '',
      emotionEn: raw['emotionEn']?.toString() ?? '',
      emoji: raw['emoji']?.toString() ?? '😌',
      score: (raw['score'] is num)
          ? (raw['score'] as num).round().clamp(20, 1000)
          : 250,
    );
  }
}

/// Result returned by the Beta AI Face Recognition camera scanner
/// with self-calibrated resting morphology bias filtering, blink-duration
/// discrimination, and strict 5-second full-timeline authenticity audit.
class FaceAiScanResult {
  final String emotionKey;
  final String labelVi;
  final String labelEn;
  final int score;
  final String emoji;
  final int confidence;
  final String summaryVi;
  final String summaryEn;
  final String engine;

  /// 0–100 score indicating how genuine and temporally consistent the 5s scan was.
  final int authenticityScore;

  /// 'authentic' | 'masked_shift' | 'forced_smile' | 'volatile_shift' | 'static_photo'
  final String authenticityStatus;
  final String authenticityBadgeVi;
  final String authenticityBadgeEn;
  final List<FaceTimelinePhase> timelinePhases;
  final bool shiftDetected;
  final bool forcedSmileDetected;
  final int scanDurationSec;
  final int sampleCount;
  final int perclosPct;
  final int duchennePct; // -1 when no smile was present
  final int normalBlinkCount; // 100–390ms natural blinks filtered cleanly
  final int slowBlinkCount; // 390–750ms fatigued heavy blinks
  final bool isCalibrated; // true when user's personal resting baseline was applied
  final bool morphologyGuarded; // true when static stern/wrinkled resting bias was guarded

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
    this.authenticityScore = 88,
    this.authenticityStatus = 'authentic',
    this.authenticityBadgeVi = '',
    this.authenticityBadgeEn = '',
    this.timelinePhases = const [],
    this.shiftDetected = false,
    this.forcedSmileDetected = false,
    this.scanDurationSec = 5,
    this.sampleCount = 0,
    this.perclosPct = 0,
    this.duchennePct = -1,
    this.normalBlinkCount = 0,
    this.slowBlinkCount = 0,
    this.isCalibrated = false,
    this.morphologyGuarded = false,
  });

  bool get isHigh => score >= 200;

  bool get hasAuthenticityWarning =>
      authenticityStatus == 'masked_shift' ||
      authenticityStatus == 'forced_smile' ||
      authenticityStatus == 'volatile_shift' ||
      shiftDetected ||
      forcedSmileDetected;

  HawkinsLevel get level => getLevelForScore(score);

  Emotion toEmotion({required bool vi}) {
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
