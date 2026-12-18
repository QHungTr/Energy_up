import 'dart:math' as math;

import '../models/face_ai_result.dart';

/// User's personalized resting facial anatomy zero-point (captured in 2s calibration),
/// eliminating false Fatigue/Fear/Anger caused by hooded/narrow eyelids, natural brow
/// wrinkles, marionette folds, or resting serious/stern bone structure.
class PersonalFaceBaseline {
  final double baseEar;
  final Map<String, double> baseFacs;
  final Map<String, double> baseCnn;
  final double baseMouthCurve;
  final double basePitchDeg;

  const PersonalFaceBaseline({
    required this.baseEar,
    this.baseFacs = const {},
    this.baseCnn = const {},
    this.baseMouthCurve = 0.0,
    this.basePitchDeg = 6.0,
  });
}

/// Raw multi-model sensor frame from the 8 AI engines
/// (MobileViT-MTL + HSEmotion EfficientNet-B0 MTL + HSEmotion MobileFaceNet MTL +
/// Microsoft FER+ int8 + AffectNet + FaceExpressionNet + Mini-Xception +
/// MediaPipe 52-FACS 3D + Gaze + HeadPose).
class FaceRawFrame {
  final int tMs;
  final Map<String, double> cnn; // happy, sad, angry, fearful, disgusted, surprised, neutral
  final double? aiValence; // continuous Valence (-1..+1) from MTL ONNX
  final double? aiArousal; // continuous Arousal (-1..+1) from MTL ONNX
  final double aiContempt; // Contempt (0..1) from MTL ONNX + Microsoft FER+
  final double ear;
  final double mar;
  final double mouthCurve;
  final double headPitchDeg;
  final double headYawDeg;
  final double headRollDeg;
  final bool hasFacs;
  final double au12Smile;
  final double smileAsymmetry;
  final double au6Cheek;
  final double au7EyeSquint;
  final double au4BrowDown;
  final double browAsymmetry;
  final double au1BrowInner;
  final double au2BrowOuter;
  final double au5EyeWide;
  final double au9NoseSneer;
  final double au10UpperLip;
  final double au14Dimple;
  final double dimpleAsymmetry;
  final double au15Frown;
  final double au17Chin;
  final double au18Pucker;
  final double au20MouthStretch;
  final double au23MouthPress;
  final double au26JawOpen;
  final double au43EyeBlink;
  final double eyeLookDown;
  final double gazeAversion;
  final double modelAgreement;

  const FaceRawFrame({
    required this.tMs,
    required this.cnn,
    this.aiValence,
    this.aiArousal,
    this.aiContempt = 0.0,
    this.ear = 0.27,
    this.mar = 0.08,
    this.mouthCurve = 0.0,
    this.headPitchDeg = 6.0,
    this.headYawDeg = 0.0,
    this.headRollDeg = 0.0,
    this.hasFacs = true,
    this.au12Smile = 0.0,
    this.smileAsymmetry = 0.0,
    this.au6Cheek = 0.0,
    this.au7EyeSquint = 0.0,
    this.au4BrowDown = 0.0,
    this.browAsymmetry = 0.0,
    this.au1BrowInner = 0.0,
    this.au2BrowOuter = 0.0,
    this.au5EyeWide = 0.0,
    this.au9NoseSneer = 0.0,
    this.au10UpperLip = 0.0,
    this.au14Dimple = 0.0,
    this.dimpleAsymmetry = 0.0,
    this.au15Frown = 0.0,
    this.au17Chin = 0.0,
    this.au18Pucker = 0.0,
    this.au20MouthStretch = 0.0,
    this.au23MouthPress = 0.0,
    this.au26JawOpen = 0.0,
    this.au43EyeBlink = 0.0,
    this.eyeLookDown = 0.15,
    this.gazeAversion = 0.08,
    this.modelAgreement = 0.86,
  });

  double facsValue(String key) {
    switch (key) {
      case 'au4BrowDown': return au4BrowDown;
      case 'au1BrowInner': return au1BrowInner;
      case 'au2BrowOuter': return au2BrowOuter;
      case 'au5EyeWide': return au5EyeWide;
      case 'au6Cheek': return au6Cheek;
      case 'au7EyeSquint': return au7EyeSquint;
      case 'au9NoseSneer': return au9NoseSneer;
      case 'au10UpperLip': return au10UpperLip;
      case 'au12Smile': return au12Smile;
      case 'au14Dimple': return au14Dimple;
      case 'au15Frown': return au15Frown;
      case 'au17Chin': return au17Chin;
      case 'au18Pucker': return au18Pucker;
      case 'au20MouthStretch': return au20MouthStretch;
      case 'au23MouthPress': return au23MouthPress;
      case 'au26JawOpen': return au26JawOpen;
      case 'au43EyeBlink': return au43EyeBlink;
      case 'eyeLookDown': return eyeLookDown;
      case 'gazeAversion': return gazeAversion;
      default: return 0.0;
    }
  }
}

/// A single timestamped frame observation captured during a 5-second Face AI scan.
class FaceFrameObservation {
  final int tMs; // 0..5000 ms elapsed from scan start
  final Map<String, double> probs; // normalized probabilities over kClasses
  final double ear; // Eye Aspect Ratio
  final bool perclosHit; // heavy/closed eyelid indicator on this frame
  final double droopyEyes;
  final double yawnCue;
  final double au12Smile;
  final double au6Cheek;
  final double au7EyeSquint;
  final double au4BrowDown;
  final double au1BrowInner;
  final double au23MouthPress;
  final double au20MouthStretch;
  final double smileAsymmetry;
  final double? duchenneScoreOverride;
  final bool? isForcedSmileOverride;
  final double upperFatigue;
  final double upperDistress;
  final double fearFacs;
  final double angerFacs;
  final double sadFacs;
  final double rawNeutral;
  final double modelAgreement;

  const FaceFrameObservation({
    required this.tMs,
    required this.probs,
    this.ear = 0.28,
    this.perclosHit = false,
    this.droopyEyes = 0.0,
    this.yawnCue = 0.0,
    this.au12Smile = 0.0,
    this.au6Cheek = 0.0,
    this.au7EyeSquint = 0.0,
    this.au4BrowDown = 0.0,
    this.au1BrowInner = 0.0,
    this.au23MouthPress = 0.0,
    this.au20MouthStretch = 0.0,
    this.smileAsymmetry = 0.0,
    this.duchenneScoreOverride,
    this.isForcedSmileOverride,
    this.upperFatigue = 0.0,
    this.upperDistress = 0.0,
    this.fearFacs = 0.0,
    this.angerFacs = 0.0,
    this.sadFacs = 0.0,
    this.rawNeutral = 0.25,
    this.modelAgreement = 0.85,
  });

  bool get smileSignalPresent =>
      au12Smile >= 0.22 ||
      (probs['joy'] ?? 0) + (probs['warm_smile'] ?? 0) >= 0.36;

  /// Multi-AI + Duchenne genuineness index (0..1) when smiling; -1 when not smiling.
  double get duchenneScore {
    if (duchenneScoreOverride != null) return duchenneScoreOverride!;
    if (!smileSignalPresent) return -1;
    final eyeWarmth = math.max(au6Cheek, au7EyeSquint * 0.82) * 0.62 +
        (au6Cheek * 0.55 + au7EyeSquint * 0.45) * 0.38;
    final expected = math.max(0.11, au12Smile * 0.34);
    final ocularScore = (eyeWarmth / expected).clamp(0.0, 1.0);
    final posHappy = ((probs['joy'] ?? 0) + (probs['warm_smile'] ?? 0)).clamp(0.0, 1.0);
    final tensionLeak = au4BrowDown * 0.90 +
        au1BrowInner * 0.50 +
        au23MouthPress * 0.58 +
        au20MouthStretch * 0.55 +
        droopyEyes * 0.42;
    final asymPenalty = math.max(0.0, smileAsymmetry - 0.24) * 0.75;
    return (ocularScore * 0.55 + posHappy * 0.45 - tensionLeak - asymPenalty).clamp(0.0, 1.0);
  }

  /// True when mouth pulls into a stiff/forced/tense smile without authentic warmth
  /// or multi-AI positive consensus.
  bool get isForcedSmile {
    if (isForcedSmileOverride != null) return isForcedSmileOverride!;
    if (!smileSignalPresent) return false;
    final d = duchenneScore;
    final eyeWarmth = math.max(au6Cheek, au7EyeSquint * 0.82) * 0.62 +
        (au6Cheek * 0.55 + au7EyeSquint * 0.45) * 0.38;
    return d < 0.40 ||
        (au12Smile >= 0.36 && au6Cheek < 0.06 && au7EyeSquint < 0.07) ||
        (upperFatigue >= 0.40 && eyeWarmth < 0.16) ||
        (upperDistress >= 0.32 && au12Smile >= 0.24);
  }
}

class _ClassSpec {
  final String emotionKey;
  final int score;
  final double valence;
  final String emoji;
  final String shortVi;
  final String shortEn;
  final String labelVi;
  final String labelEn;

  const _ClassSpec({
    required this.emotionKey,
    required this.score,
    required this.valence,
    required this.emoji,
    required this.shortVi,
    required this.shortEn,
    required this.labelVi,
    required this.labelEn,
  });
}

class _PhaseStats {
  final String stageVi;
  final String stageEn;
  final String timeRange;
  final Map<String, double> probs;
  final String topKey;
  final String emotionVi;
  final String emotionEn;
  final String emoji;
  final int score;
  final double valence;
  final double lowProb;
  final double posProb;
  final double upperFatigue;
  final double forcedRatio;
  final double meanSmile;

  const _PhaseStats({
    required this.stageVi,
    required this.stageEn,
    required this.timeRange,
    required this.probs,
    required this.topKey,
    required this.emotionVi,
    required this.emotionEn,
    required this.emoji,
    required this.score,
    required this.valence,
    required this.lowProb,
    required this.posProb,
    required this.upperFatigue,
    required this.forcedRatio,
    required this.meanSmile,
  });
}

class _BlinkDynamics {
  final int normalBlinkCount;
  final int slowBlinkCount;
  final int prolongedClosureCount;
  final double effectivePerclos;
  final Set<int> normalBlinkIndices;
  final bool rapidBlinkStress;

  const _BlinkDynamics({
    required this.normalBlinkCount,
    required this.slowBlinkCount,
    required this.prolongedClosureCount,
    required this.effectivePerclos,
    required this.normalBlinkIndices,
    required this.rapidBlinkStress,
  });
}

/// Self-Calibrated, Blink-Filtered, Strict 5-Second Full-Timeline Face AI Engine (v6).
///
/// Mirrors the exact math in `web/face_ai_beta.html` v6:
/// 1. Personal 2s resting baseline calibration (`calibrateRestingBaseline`) OR physiological
///    AU deadzones & laptop-webcam gaze tolerance.
/// 2. Adaptive open-eye EAR (`percentile(ear, 0.85)`) safe for hooded/narrow Asian eyelids.
/// 3. Temporal blink-duration state machine separating normal blinks (100–390ms -> filtered)
///    from slow heavy blinks (390–750ms) and prolonged drowsy closures (>= 750ms).
/// 4. FACS Multi-AU gating + Static Morphology Guard preventing resting stern/wrinkled faces
///    from reading as Fear/Anxiety or Fatigue.
/// 5. Strict 5-second full-timeline anti-masking catching late forced smiles ("ban đầu mệt
///    cuối cùng cười"), mask collapses, persistent non-Duchenne smiles, and volatile acting.
class FaceTimelineAnalyzer {
  static const List<String> kClasses = [
    'peaceful_serene',
    'joy',
    'excited_laugh',
    'awe_inspired',
    'focused_curious',
    'surprise_clarity',
    'warm_smile',
    'confident_proud',
    'calm_neutral',
    'contempt_skeptic',
    'disgust_aversion',
    'anger',
    'confused_puzzled',
    'anxiety',
    'stressed',
    'fear_startled',
    'sadness',
    'bored_apathetic',
    'fatigue',
    'ashamed_downcast',
  ];

  static const Set<String> kLowClasses = {
    'contempt_skeptic',
    'disgust_aversion',
    'anger',
    'confused_puzzled',
    'anxiety',
    'stressed',
    'fear_startled',
    'sadness',
    'bored_apathetic',
    'fatigue',
    'ashamed_downcast',
  };

  static const Set<String> kPosClasses = {
    'peaceful_serene',
    'joy',
    'excited_laugh',
    'awe_inspired',
    'focused_curious',
    'surprise_clarity',
    'warm_smile',
    'confident_proud',
  };

  static const Map<String, double> kAuDeadzones = {
    'au4BrowDown': 0.18,
    'au1BrowInner': 0.17,
    'au2BrowOuter': 0.16,
    'au5EyeWide': 0.18,
    'au15Frown': 0.15,
    'au17Chin': 0.16,
    'au9NoseSneer': 0.15,
    'au10UpperLip': 0.16,
    'au14Dimple': 0.16,
    'au18Pucker': 0.18,
    'au20MouthStretch': 0.16,
    'au23MouthPress': 0.18,
    'au43EyeBlink': 0.22,
    'eyeLookDown': 0.34,
    'gazeAversion': 0.24,
  };

  static const Map<String, _ClassSpec> _meta = {
    'peaceful_serene': _ClassSpec(
      emotionKey: 'Peace',
      score: 600,
      valence: 0.80,
      emoji: '🕊',
      shortVi: 'Bình an',
      shortEn: 'Peaceful',
      labelVi: 'Gương mặt thanh thản sâu · Bình an',
      labelEn: 'Deeply Serene & Relaxed · Peace',
    ),
    'joy': _ClassSpec(
      emotionKey: 'Joy',
      score: 540,
      valence: 0.95,
      emoji: '☀️',
      shortVi: 'Vui vẻ',
      shortEn: 'Joy',
      labelVi: 'Cười rạng rỡ chân thực · Niềm vui',
      labelEn: 'Genuine Radiant Smile · Joy',
    ),
    'excited_laugh': _ClassSpec(
      emotionKey: 'Excited',
      score: 520,
      valence: 0.92,
      emoji: '🎉',
      shortVi: 'Phấn khích',
      shortEn: 'Excited',
      labelVi: 'Cười lớn rạng rỡ · Hào hứng phấn khích',
      labelEn: 'Open Laughing Joy · Excited',
    ),
    'awe_inspired': _ClassSpec(
      emotionKey: 'Inspired',
      score: 450,
      valence: 0.72,
      emoji: '💡',
      shortVi: 'Ngỡ ngàng',
      shortEn: 'Awe',
      labelVi: 'Ngỡ ngàng hứng khởi · Tràn cảm hứng',
      labelEn: 'Delighted Awe · Inspired',
    ),
    'focused_curious': _ClassSpec(
      emotionKey: 'Focused',
      score: 410,
      valence: 0.36,
      emoji: '🎯',
      shortVi: 'Tập trung',
      shortEn: 'Focused',
      labelVi: 'Ánh mắt chăm chú · Tập trung cao độ',
      labelEn: 'Attentive & Engaged · Focused',
    ),
    'surprise_clarity': _ClassSpec(
      emotionKey: 'Clarity',
      score: 400,
      valence: 0.45,
      emoji: '✨',
      shortVi: 'Ngạc nhiên',
      shortEn: 'Surprised',
      labelVi: 'Ngạc nhiên tỉnh táo · Sáng suốt',
      labelEn: 'Alert Surprise · Clarity',
    ),
    'warm_smile': _ClassSpec(
      emotionKey: 'Content',
      score: 360,
      valence: 0.62,
      emoji: '😊',
      shortVi: 'Hài lòng',
      shortEn: 'Content',
      labelVi: 'Mỉm cười tự nhiên · Hài lòng thư thái',
      labelEn: 'Natural Warm Smile · Content',
    ),
    'confident_proud': _ClassSpec(
      emotionKey: 'Confident',
      score: 280,
      valence: 0.54,
      emoji: '💪',
      shortVi: 'Tự tin',
      shortEn: 'Confident',
      labelVi: 'Thần thái bản lĩnh · Tự tin sẵn sàng',
      labelEn: 'Poised & Assured · Confident',
    ),
    'calm_neutral': _ClassSpec(
      emotionKey: 'Neutral',
      score: 250,
      valence: 0.12,
      emoji: '😌',
      shortVi: 'Bình thản',
      shortEn: 'Neutral',
      labelVi: 'Nét mặt bình thản · Ổn định',
      labelEn: 'Calm & Balanced · Neutral',
    ),
    'contempt_skeptic': _ClassSpec(
      emotionKey: 'Pride',
      score: 175,
      valence: -0.44,
      emoji: '😒',
      shortVi: 'Hoài nghi',
      shortEn: 'Skeptical',
      labelVi: 'Nhếch mép / Hoài nghi · Khó chịu ngầm',
      labelEn: 'Contempt / Skeptical Smirk',
    ),
    'disgust_aversion': _ClassSpec(
      emotionKey: 'Frustration',
      score: 155,
      valence: -0.64,
      emoji: '🤢',
      shortVi: 'Chán ghét',
      shortEn: 'Disgust',
      labelVi: 'Nhăn mũi phản cảm · Khó chịu chán ghét',
      labelEn: 'Nose Wrinkle · Disgust / Aversion',
    ),
    'anger': _ClassSpec(
      emotionKey: 'Frustration',
      score: 155,
      valence: -0.68,
      emoji: '😤',
      shortVi: 'Tức giận',
      shortEn: 'Angry',
      labelVi: 'Cau mày căng thẳng · Bực bội tức giận',
      labelEn: 'Furrowed Brow · Anger / Frustration',
    ),
    'confused_puzzled': _ClassSpec(
      emotionKey: 'Confused',
      score: 115,
      valence: -0.36,
      emoji: '😕',
      shortVi: 'Bối rối',
      shortEn: 'Confused',
      labelVi: 'Nhíu mày đắn đo · Bối rối phân vân',
      labelEn: 'Puzzled Brow · Confused',
    ),
    'anxiety': _ClassSpec(
      emotionKey: 'Anxiety',
      score: 110,
      valence: -0.72,
      emoji: '😰',
      shortVi: 'Lo âu',
      shortEn: 'Anxious',
      labelVi: 'Ánh mắt lo âu · Bất an',
      labelEn: 'Worried Gaze · Anxiety',
    ),
    'stressed': _ClassSpec(
      emotionKey: 'Stressed',
      score: 105,
      valence: -0.62,
      emoji: '😣',
      shortVi: 'Căng thẳng',
      shortEn: 'Stressed',
      labelVi: 'Cơ mặt gồng căng · Áp lực căng thẳng',
      labelEn: 'Facial Tension · Stressed',
    ),
    'fear_startled': _ClassSpec(
      emotionKey: 'Fear',
      score: 100,
      valence: -0.82,
      emoji: '😨',
      shortVi: 'Hoảng sợ',
      shortEn: 'Fearful',
      labelVi: 'Mở to mắt giật mình · Hoảng sợ',
      labelEn: 'Wide-Eyed Startle · Fear',
    ),
    'sadness': _ClassSpec(
      emotionKey: 'Grief',
      score: 75,
      valence: -0.85,
      emoji: '😢',
      shortVi: 'Trầm buồn',
      shortEn: 'Sad',
      labelVi: 'Nét mặt trầm buồn · Tụt tâm trạng',
      labelEn: 'Downcast Expression · Sadness',
    ),
    'bored_apathetic': _ClassSpec(
      emotionKey: 'Bored',
      score: 65,
      valence: -0.52,
      emoji: '😑',
      shortVi: 'Chán nản',
      shortEn: 'Bored',
      labelVi: 'Nét mặt trầm lắng vô cảm · Chán nản',
      labelEn: 'Flat Disengaged · Bored / Apathetic',
    ),
    'fatigue': _ClassSpec(
      emotionKey: 'Fatigue',
      score: 60,
      valence: -0.78,
      emoji: '😮‍💨',
      shortVi: 'Mệt mỏi',
      shortEn: 'Fatigued',
      labelVi: 'Ánh mắt mệt mỏi · Uể oải buồn ngủ',
      labelEn: 'Droopy / Tired Gaze · Fatigue',
    ),
    'ashamed_downcast': _ClassSpec(
      emotionKey: 'Shame',
      score: 20,
      valence: -0.76,
      emoji: '😔',
      shortVi: 'Ngại ngùng',
      shortEn: 'Downcast',
      labelVi: 'Cúi né ánh mắt · Ngại ngùng tự ti',
      labelEn: 'Averted Downcast Gaze · Shame / Shy',
    ),
  };

  static double _finite(double? v, double fallback) =>
      (v != null && v.isFinite) ? v : fallback;

  static double _percentile(List<double> values, double p) {
    if (values.isEmpty) return 0.0;
    final sorted = List<double>.from(values)..sort();
    final idx = (sorted.length * p).floor().clamp(0, sorted.length - 1);
    return sorted[idx];
  }

  static double _median(List<double> values) => _percentile(values, 0.5);

  /// Builds a [PersonalFaceBaseline] from a 2-second relaxed resting capture,
  /// automatically stripping transient blinks (lowest 25% EAR).
  static PersonalFaceBaseline calibrateRestingBaseline(List<FaceRawFrame> frames) {
    if (frames.isEmpty) {
      return const PersonalFaceBaseline(baseEar: 0.25);
    }
    final ears = frames.map((f) => f.ear).where((v) => v > 0.05).toList();
    final openCut = ears.length >= 4 ? _percentile(ears, 0.25) : 0.0;
    final openFrames = frames.where((f) => f.ear >= openCut).toList();
    final useFrames = openFrames.length >= 2 ? openFrames : frames;

    final baseEar =
        _percentile(ears.isNotEmpty ? ears : [0.24], 0.75).clamp(0.165, 0.34);

    const facsKeys = [
      'au4BrowDown', 'au1BrowInner', 'au2BrowOuter', 'au5EyeWide', 'au6Cheek',
      'au7EyeSquint', 'au9NoseSneer', 'au10UpperLip', 'au12Smile', 'au14Dimple',
      'au15Frown', 'au17Chin', 'au18Pucker', 'au20MouthStretch', 'au23MouthPress',
      'au26JawOpen', 'au43EyeBlink', 'eyeLookDown', 'gazeAversion',
    ];
    final baseFacs = <String, double>{};
    for (final k in facsKeys) {
      baseFacs[k] = _median(useFrames.map((f) => f.facsValue(k)).toList());
    }

    const cnnKeys = ['happy', 'sad', 'angry', 'fearful', 'disgusted', 'surprised', 'neutral'];
    final baseCnn = <String, double>{};
    for (final k in cnnKeys) {
      baseCnn[k] = _median(useFrames.map((f) => f.cnn[k] ?? 0.0).toList());
    }

    return PersonalFaceBaseline(
      baseEar: baseEar,
      baseFacs: baseFacs,
      baseCnn: baseCnn,
      baseMouthCurve: _median(useFrames.map((f) => f.mouthCurve).toList()),
      basePitchDeg: _median(useFrames.map((f) => f.headPitchDeg).toList()),
    );
  }

  static double _adjAu(FaceRawFrame frame, String key, PersonalFaceBaseline? base) {
    if (!frame.hasFacs) return 0.0;
    final raw = frame.facsValue(key);
    if (base != null && base.baseFacs.containsKey(key)) {
      return math.max(0.0, raw - base.baseFacs[key]! - 0.04);
    }
    return math.max(0.0, raw - (kAuDeadzones[key] ?? 0.0));
  }

  /// Fuses raw CNN + 52-FACS + EAR/MAR/HeadPose into a calibrated [FaceFrameObservation].
  static FaceFrameObservation fuseRawFrame(
    FaceRawFrame f, {
    PersonalFaceBaseline? baseline,
    double? adaptiveOpenEar,
  }) {
    final safeEar = _finite(f.ear, 0.25).clamp(0.0, 0.65);
    final safeMar = _finite(f.mar, 0.08).clamp(0.0, 1.2);
    final safePitch = _finite(f.headPitchDeg, 6.0).clamp(-60.0, 60.0);
    final safeYaw = _finite(f.headYawDeg, 0.0).clamp(-75.0, 75.0);
    final safeRoll = _finite(f.headRollDeg, 0.0).clamp(-60.0, 60.0);
    // Perspective asymmetry damping: turning head >=14° naturally introduces apparent left/right AU asymmetry.
    final yawAsymScale = safeYaw.abs() > 14.0
        ? (1.0 - ((safeYaw.abs() - 14.0) / 30.0) * 0.55).clamp(0.45, 1.0)
        : 1.0;
    final effSmileAsym = _finite(f.smileAsymmetry, 0.0).clamp(0.0, 1.0) * yawAsymScale;
    final effBrowAsym = _finite(f.browAsymmetry, 0.0).clamp(0.0, 1.0) * yawAsymScale;
    final effDimpleAsym = _finite(f.dimpleAsymmetry, 0.0).clamp(0.0, 1.0) * yawAsymScale;

    final e = <String, double>{
      'happy': _finite(f.cnn['happy'], 0.0).clamp(0.0, 1.0),
      'sad': _finite(f.cnn['sad'], 0.0).clamp(0.0, 1.0),
      'angry': _finite(f.cnn['angry'], 0.0).clamp(0.0, 1.0),
      'fearful': _finite(f.cnn['fearful'], 0.0).clamp(0.0, 1.0),
      'disgusted': _finite(f.cnn['disgusted'], 0.0).clamp(0.0, 1.0),
      'surprised': _finite(f.cnn['surprised'], 0.0).clamp(0.0, 1.0),
      'neutral': _finite(f.cnn['neutral'], 0.45).clamp(0.0, 1.0),
    };

    if (baseline != null && baseline.baseCnn.isNotEmpty) {
      double reclaimed = 0;
      for (final neg in ['fearful', 'sad', 'angry', 'disgusted']) {
        final restingNoise =
            math.min(0.45, math.max(0.0, (baseline.baseCnn[neg] ?? 0.0) - 0.08));
        final sub = math.min(e[neg]!, restingNoise * 0.82);
        e[neg] = math.max(0.0, e[neg]! - sub);
        reclaimed += sub;
      }
      e['neutral'] = math.min(0.95, e['neutral']! + reclaimed * 0.88);
    }

    final refOpenEar = baseline != null
        ? baseline.baseEar.clamp(0.165, 0.34)
        : (adaptiveOpenEar != null ? adaptiveOpenEar.clamp(0.165, 0.34) : 0.218);
    final blinkCloseThresh = refOpenEar * 0.72;
    final droopThresh = refOpenEar * 0.82;

    final au4Adj = _adjAu(f, 'au4BrowDown', baseline);
    final au1Adj = _adjAu(f, 'au1BrowInner', baseline);
    final au2Adj = _adjAu(f, 'au2BrowOuter', baseline);
    final au5Adj = _adjAu(f, 'au5EyeWide', baseline);
    final au15Adj = _adjAu(f, 'au15Frown', baseline);
    final au17Adj = _adjAu(f, 'au17Chin', baseline);
    final au9Adj = _adjAu(f, 'au9NoseSneer', baseline);
    final au10Adj = _adjAu(f, 'au10UpperLip', baseline);
    final au14Adj = _adjAu(f, 'au14Dimple', baseline);
    final au18Adj = _adjAu(f, 'au18Pucker', baseline);
    final au20Adj = _adjAu(f, 'au20MouthStretch', baseline);
    final au23Adj = _adjAu(f, 'au23MouthPress', baseline);
    final au43Adj = _adjAu(f, 'au43EyeBlink', baseline);
    final lookDownAdj = _adjAu(f, 'eyeLookDown', baseline);
    final gazeAversionAdj = _adjAu(f, 'gazeAversion', baseline);
    final browAsym = f.hasFacs ? math.max(0.0, effBrowAsym - 0.08) : 0.0;
    final dimpleAsym = f.hasFacs ? math.max(0.0, effDimpleAsym - 0.08) : 0.0;

    final au12Smile = f.hasFacs
        ? math.max(0.0, f.au12Smile - (baseline?.baseFacs['au12Smile'] ?? 0.0) * 0.6)
        : 0.0;
    final au6Cheek = f.hasFacs
        ? math.max(0.0, f.au6Cheek - (baseline?.baseFacs['au6Cheek'] ?? 0.0) * 0.5)
        : 0.0;

    double droopyEyes = 0.0;
    if (safeEar < droopThresh) {
      droopyEyes = ((droopThresh - safeEar) /
              math.max(0.045, droopThresh - refOpenEar * 0.48))
          .clamp(0.0, 1.0);
    } else if (baseline == null && adaptiveOpenEar == null && safeEar < 0.155) {
      droopyEyes = ((0.16 - safeEar) / 0.055).clamp(0.0, 1.0);
    }

    double yawnCue = 0.0;
    if (safeMar > 0.46 && f.mouthCurve < 0.045) {
      yawnCue = ((safeMar - 0.42) / 0.26).clamp(0.0, 1.0);
    }

    final refMouthCurve = baseline?.baseMouthCurve ?? -0.015;
    double bioFrown = 0.0;
    double bioSmile = 0.0;
    if (f.mouthCurve < refMouthCurve - 0.025) {
      bioFrown = math.min(0.75, ((refMouthCurve - 0.020) - f.mouthCurve).abs() * 4.5);
    } else if (f.mouthCurve > math.max(0.045, refMouthCurve + 0.045)) {
      bioSmile = math.min(0.85, (f.mouthCurve - 0.032) * 4.2);
    }

    final refPitch = baseline?.basePitchDeg ?? 8.0;
    final headSlumpCue = (safePitch - refPitch) > 12
        ? ((safePitch - refPitch - 12) / 14).clamp(0.0, 1.0) * 0.40
        : 0.0;

    final isLaughSquint = f.hasFacs &&
        ((au6Cheek >= 0.26 && au12Smile >= 0.36) ||
            (au6Cheek >= 0.14 && f.au7EyeSquint >= 0.18 && au12Smile >= 0.45)) &&
        au43Adj < 0.30;
    final eyeClosedInstant = (safeEar < blinkCloseThresh && !isLaughSquint) ||
        (f.hasFacs && au43Adj > 0.44 && au6Cheek < 0.26 && !isLaughSquint);

    if (f.hasFacs && !isLaughSquint) {
      final lidHeavy = au43Adj * 0.85 + lookDownAdj * 0.42 + headSlumpCue;
      if (lidHeavy > 0.21) {
        droopyEyes = math.max(droopyEyes, (lidHeavy * 1.12).clamp(0.0, 1.0));
      }
      if (au43Adj >= 0.24) {
        droopyEyes = math.max(droopyEyes, (au43Adj * 1.9).clamp(0.0, 1.0));
      }
      if (f.au26JawOpen > 0.46 && au12Smile < 0.14 && au5Adj < 0.16) {
        yawnCue = math.max(yawnCue, 0.80);
      }
    }

    final fearFacs = f.hasFacs ? (au1Adj * 0.85 + au5Adj * 1.05 + au20Adj * 0.80) : 0.0;
    final angerFacs = f.hasFacs ? (au4Adj * 1.35 + au23Adj * 0.65 + au9Adj * 0.60) : 0.0;
    final sadFacs = f.hasFacs ? (au15Adj * 1.40 + au1Adj * 0.65 + au17Adj * 0.40) : 0.0;
    final surpFacs =
        f.hasFacs ? (au2Adj * 0.90 + au5Adj * 0.85 + f.au26JawOpen * 0.65) : 0.0;

    final upperTension = angerFacs.clamp(0.0, 1.0);
    final upperSadness =
        (sadFacs * 0.85 + lookDownAdj * 0.30 + headSlumpCue * 0.45).clamp(0.0, 1.0);
    final upperAnxiety = (fearFacs * 0.90).clamp(0.0, 1.0);

    // Static wrinkle / stern-face CNN hallucination gates
    final fearCnnGate = (f.hasFacs && fearFacs < 0.14 && e['fearful']! < 0.68) ? 0.36 : 1.0;
    final angerCnnGate = (f.hasFacs && angerFacs < 0.14 && e['angry']! < 0.65) ? 0.46 : 1.0;
    final sadCnnGate = (f.hasFacs && sadFacs < 0.14 && e['sad']! < 0.65) ? 0.50 : 1.0;

    final effectiveSmile = f.hasFacs ? au12Smile : math.max(bioSmile, e['happy']! * 0.65);
    final smileSignal = effectiveSmile >= 0.22 || e['happy']! >= 0.36;
    final au7Adj = f.hasFacs
        ? math.max(0.0, f.au7EyeSquint - (baseline?.baseFacs['au7EyeSquint'] ?? 0.0) * 0.5)
        : 0.0;

    double duchenne = -1.0;
    bool isForcedSmile = false;
    if (smileSignal) {
      if (f.hasFacs) {
        final eyeWarmth = math.max(au6Cheek, au7Adj * 0.82) * 0.62 +
            (au6Cheek * 0.55 + au7Adj * 0.45) * 0.38;
        final expectedEyeWarmth = math.max(0.11, effectiveSmile * 0.34);
        final ocularScore = (eyeWarmth / expectedEyeWarmth).clamp(0.0, 1.0);

        final valenceSupport = f.aiValence != null
            ? ((f.aiValence! + 0.05) / 0.75).clamp(0.0, 1.0)
            : e['happy']!;
        final aiSmileVerify =
            (e['happy']! * 0.68 + valenceSupport * 0.32 - f.aiContempt * 0.75)
                .clamp(0.0, 1.0);

        final tensionLeak = au4Adj * 0.90 +
            au1Adj * 0.50 +
            au23Adj * 0.58 +
            au20Adj * 0.55 +
            au15Adj * 0.65 +
            droopyEyes * 0.42;
        final asymPenalty = math.max(0.0, effSmileAsym - 0.24) * 0.75;

        final aiRelaxedConfirm = (e['happy']! >= 0.70 &&
                tensionLeak < 0.14 &&
                droopyEyes < 0.22 &&
                effSmileAsym < 0.28 &&
                f.aiContempt < 0.16)
            ? (((e['happy']! - 0.60) * 1.4) +
                    (f.aiValence != null && f.aiValence! >= 0.32 ? 0.18 : 0.0))
                .clamp(0.0, 1.0)
            : 0.0;

        duchenne = (ocularScore * 0.55 +
                aiSmileVerify * 0.45 +
                aiRelaxedConfirm * 0.18 -
                tensionLeak -
                asymPenalty)
            .clamp(0.0, 1.0);

        final deadEyesStiffSmile = effectiveSmile >= 0.36 &&
            au6Cheek < 0.06 &&
            au7Adj < 0.07 &&
            aiRelaxedConfirm < 0.22;
        final tenseSmile = effectiveSmile >= 0.24 &&
            (tensionLeak >= 0.24 ||
                upperTension >= 0.32 ||
                (droopyEyes >= 0.38 && eyeWarmth < 0.16));
        final awkwardAsymSmile = effectiveSmile >= 0.28 &&
            (effSmileAsym >= 0.38 || f.aiContempt >= 0.26) &&
            eyeWarmth < 0.16;

        isForcedSmile = duchenne < 0.40 ||
            deadEyesStiffSmile ||
            tenseSmile ||
            awkwardAsymSmile;
      } else {
        final valenceBonus = f.aiValence != null
            ? ((f.aiValence! + 0.05) / 0.75).clamp(0.0, 1.0) * 0.22
            : e['happy']! * 0.18;
        duchenne = (0.62 + valenceBonus - droopyEyes * 0.55 - f.aiContempt * 0.6)
            .clamp(0.0, 1.0);
        isForcedSmile = duchenne < 0.40;
      }
    }

    final smileFacs = f.hasFacs
        ? (isForcedSmile ? (effectiveSmile * 0.35 + au6Cheek * 0.85) : (effectiveSmile * 0.92 + au6Cheek * 0.78))
        : bioSmile;
    final happyAuth = !smileSignal
        ? 1.0
        : (isForcedSmile ? (0.28 + math.max(0.0, duchenne) * 0.42) : (0.78 + math.max(0.0, duchenne) * 0.28));

    final rawHappy = math.max(
      e['happy']! * happyAuth,
      (e['happy']! * 0.58 + math.max(smileFacs, bioSmile * 0.8) * 0.42) * happyAuth,
    );
    final rawSad = (e['sad']! * 0.72 * sadCnnGate) + math.max(0.0, sadFacs) * 0.40 + bioFrown * 0.28 + upperSadness * 0.15;
    final disgustFacs = f.hasFacs ? (au9Adj * 1.45 + au10Adj * 1.25 + au15Adj * 0.30) : 0.0;
    final disgustCnnGate = (f.hasFacs && disgustFacs < 0.12 && e['disgusted']! < 0.55) ? 0.42 : 1.0;
    final rawDisgust = (e['disgusted']! * 0.88 * disgustCnnGate) + disgustFacs * 0.52;
    final rawAnger = (e['angry']! * 0.76 * angerCnnGate) + (e['disgusted']! * 0.18 * angerCnnGate) + angerFacs * 0.44;
    final rawAnxiety = (e['fearful']! * 0.78 * fearCnnGate + e['surprised']! * 0.10 * fearCnnGate) + fearFacs * 0.46 + upperAnxiety * 0.16;
    final rawSurprise = math.max(0.0, (e['surprised']! * 0.74) + surpFacs * 0.28 - e['fearful']! * 0.25 - upperTension * 0.25);
    final rawStressed = (isForcedSmile ? 0.30 : 0.0) +
        upperTension * 0.48 +
        (f.hasFacs ? (au23Adj * 0.42 + au20Adj * 0.38) : 0.0) +
        (e['angry']! * 0.18 * angerCnnGate) +
        (e['fearful']! * 0.16 * fearCnnGate);

    final genuineBrightSmile =
        smileSignal && !isForcedSmile && duchenne >= 0.55 && droopyEyes < 0.22;
    final rawFatigue =
        (droopyEyes * 0.68 + yawnCue * 0.62 + headSlumpCue * 0.42 + e['sad']! * 0.18 * sadCnnGate) *
            (genuineBrightSmile ? 0.25 : 1.0);

    // Specialized 20-expression full-FACS + Valence/Arousal scorers
    final jawOpen = f.hasFacs ? f.au26JawOpen : 0.0;
    final openLaughCue = (!isForcedSmile && rawHappy >= 0.48 && (jawOpen >= 0.22 || f.mar >= 0.24))
        ? (rawHappy * 1.05 + math.min(0.45, math.max(jawOpen, f.mar) * 0.95) + ((f.aiArousal ?? 0) > 0.18 ? 0.16 : 0.0))
        : 0.0;

    final aweCue = (rawSurprise >= 0.28 && !isForcedSmile && upperTension < 0.24 && (effectiveSmile >= 0.18 || (f.aiValence ?? 0) >= 0.18))
        ? (rawSurprise * 0.95 + effectiveSmile * 0.55 + (f.aiValence != null ? math.max(0.0, f.aiValence!) * 0.35 : 0.0))
        : 0.0;

    final peacefulCue = (f.aiValence != null &&
            f.aiValence! >= 0.24 &&
            f.aiArousal != null &&
            f.aiArousal! <= 0.12 &&
            upperTension < 0.12 &&
            upperAnxiety < 0.12 &&
            upperSadness < 0.12 &&
            droopyEyes < 0.18 &&
            effectiveSmile < 0.28 &&
            e['neutral']! >= 0.34)
        ? (0.42 + f.aiValence! * 0.65 + (0.12 - f.aiArousal!) * 0.35)
        : 0.0;

    final focusedCue = (gazeAversionAdj < 0.10 &&
            droopyEyes < 0.14 &&
            au4Adj >= 0.07 &&
            au4Adj <= 0.22 &&
            angerFacs < 0.30 &&
            sadFacs < 0.14 &&
            fearFacs < 0.14 &&
            effectiveSmile < 0.16 &&
            e['neutral']! >= 0.42 &&
            (f.aiArousal == null || f.aiArousal! >= 0.10) &&
            (f.aiValence == null || f.aiValence! >= -0.08))
        ? (0.48 + (0.22 - (au4Adj - 0.14).abs()) * 0.9 + (f.aiArousal != null ? math.max(0.0, f.aiArousal!) * 0.30 : 0.10))
        : 0.0;

    final confidentCue = ((f.headPitchDeg - refPitch) <= -6.0 &&
            !isForcedSmile &&
            effectiveSmile >= 0.16 &&
            effectiveSmile < 0.48 &&
            upperTension < 0.14 &&
            upperAnxiety < 0.12 &&
            droopyEyes < 0.18 &&
            (f.aiValence == null || f.aiValence! >= 0.12))
        ? (0.46 + effectiveSmile * 0.72 + math.min(0.28, (refPitch - f.headPitchDeg - 5) * 0.03))
        : 0.0;

    final contemptCue = (f.aiContempt >= 0.22 ||
            (dimpleAsym >= 0.20 && au6Cheek < 0.16) ||
            (f.hasFacs && f.smileAsymmetry >= 0.36 && au6Cheek < 0.14 && effectiveSmile >= 0.18 && (f.aiContempt >= 0.12 || au14Adj >= 0.12)))
        ? (f.aiContempt * 1.45 + dimpleAsym * 0.95 + au14Adj * 0.55 + (f.hasFacs && f.smileAsymmetry >= 0.34 ? 0.24 : 0.0))
        : 0.0;

    final tiltBoost = safeRoll.abs() >= 7.5 ? math.min(0.28, (safeRoll.abs() - 6.5) * 0.03) : 0.0;
    final confusedCue = ((browAsym >= 0.14 && angerFacs < 0.45 && rawHappy < 0.30) ||
            (au18Adj >= 0.18 && (au4Adj >= 0.06 || au1Adj >= 0.06 || browAsym >= 0.08) && rawHappy < 0.28) ||
            (tiltBoost >= 0.12 && (au4Adj >= 0.08 || au1Adj >= 0.08 || au18Adj >= 0.12) && rawHappy < 0.28))
        ? (browAsym * 1.65 + au18Adj * 1.10 + tiltBoost + math.min(0.22, (au4Adj + au1Adj) * 0.45))
        : 0.0;

    final fearStartledCue = (e['fearful']! >= 0.42 &&
            au5Adj >= 0.20 &&
            (jawOpen >= 0.18 || au2Adj >= 0.18) &&
            rawHappy < 0.25)
        ? (e['fearful']! * 0.92 + au5Adj * 0.55 + jawOpen * 0.42 + au2Adj * 0.36 + ((f.aiArousal ?? 0) > 0.20 ? 0.18 : 0.0))
        : 0.0;

    final boredCue = (f.aiValence != null &&
            f.aiValence! <= -0.22 &&
            f.aiArousal != null &&
            f.aiArousal! <= -0.22 &&
            droopyEyes < 0.26 &&
            yawnCue < 0.30 &&
            sadFacs < 0.22 &&
            angerFacs < 0.20 &&
            fearFacs < 0.18 &&
            effectiveSmile < 0.14)
        ? (0.48 + (f.aiValence! + 0.15).abs() * 0.55 + (f.aiArousal! + 0.15).abs() * 0.55)
        : 0.0;

    final ashamedCue = ((f.headPitchDeg - refPitch) >= 11.0 &&
            gazeAversionAdj >= 0.22 &&
            droopyEyes < 0.28 &&
            (sadFacs >= 0.14 || e['sad']! >= 0.30 || (f.aiValence != null && f.aiValence! <= -0.22)) &&
            rawHappy < 0.22)
        ? (0.44 + gazeAversionAdj * 0.72 + math.min(0.32, (f.headPitchDeg - refPitch - 10) * 0.03) + sadFacs * 0.42)
        : 0.0;

    final scores = <String, double>{
      'peaceful_serene': peacefulCue,
      'joy': (rawHappy >= 0.44 && !isForcedSmile && (duchenne < 0 || duchenne >= 0.44))
          ? rawHappy * 1.18
          : rawHappy * 0.34,
      'excited_laugh': openLaughCue,
      'awe_inspired': aweCue,
      'focused_curious': focusedCue,
      'surprise_clarity': aweCue >= 0.42 ? rawSurprise * 0.55 : rawSurprise,
      'warm_smile': (!isForcedSmile && rawHappy >= 0.18 && rawHappy < 0.60)
          ? (0.28 + rawHappy * 0.80)
          : (rawHappy * (isForcedSmile ? 0.26 : 0.50)),
      'confident_proud': confidentCue,
      'calm_neutral': e['neutral']! * (isForcedSmile ? 0.82 : 1.08),
      'contempt_skeptic': contemptCue >= 0.30 ? contemptCue * 1.08 : contemptCue * 0.25,
      'disgust_aversion': rawDisgust >= 0.32 ? rawDisgust * 1.18 : rawDisgust * 0.30,
      'anger': math.max(0.0, rawAnger * 1.12),
      'confused_puzzled': confusedCue >= 0.30 ? confusedCue * 1.14 : confusedCue * 0.25,
      'anxiety': fearStartledCue >= 0.55 ? rawAnxiety * 0.55 : math.max(0.0, rawAnxiety * 1.12),
      'stressed': rawStressed >= 0.32 ? rawStressed * 1.14 : rawStressed * 0.36,
      'fear_startled': fearStartledCue,
      'sadness': math.max(0.0, rawSad * 1.15),
      'bored_apathetic': boredCue,
      'fatigue': rawFatigue >= 0.34 ? rawFatigue * 1.24 : rawFatigue * 0.38,
      'ashamed_downcast': ashamedCue,
    };

    final strongestNonNeutral = kClasses
        .where((k) => k != 'calm_neutral')
        .map((k) => scores[k]!)
        .reduce(math.max);

    if (strongestNonNeutral >= 0.38) {
      scores['calm_neutral'] = scores['calm_neutral']! * 0.56;
    } else if (strongestNonNeutral >= 0.26) {
      scores['calm_neutral'] = scores['calm_neutral']! * 0.82;
    }

    double sum = 0;
    for (final k in kClasses) {
      scores[k] = math.max(0.002, scores[k]!);
      sum += scores[k]!;
    }
    for (final k in kClasses) {
      scores[k] = scores[k]! / sum;
    }

    return FaceFrameObservation(
      tMs: f.tMs,
      probs: scores,
      ear: f.ear,
      perclosHit: eyeClosedInstant,
      droopyEyes: droopyEyes,
      yawnCue: yawnCue,
      au12Smile: effectiveSmile,
      au6Cheek: au6Cheek,
      au7EyeSquint: au7Adj,
      au4BrowDown: au4Adj,
      au1BrowInner: au1Adj,
      au23MouthPress: au23Adj,
      au20MouthStretch: au20Adj,
      smileAsymmetry: effSmileAsym,
      duchenneScoreOverride: duchenne,
      isForcedSmileOverride: isForcedSmile,
      upperFatigue: (droopyEyes * 0.68 + yawnCue * 0.50 + headSlumpCue * 0.38).clamp(0.0, 1.0),
      upperDistress: math.max(
        upperTension,
        math.max(upperSadness, math.max(upperAnxiety, (disgustFacs * 0.75).clamp(0.0, 1.0))),
      ),
      fearFacs: fearFacs,
      angerFacs: angerFacs,
      sadFacs: sadFacs,
      rawNeutral: e['neutral']!,
      modelAgreement: f.modelAgreement,
    );
  }

  /// End-to-end 5-second strict timeline evaluation from raw 4-AI frames with
  /// adaptive open-eye EAR, optional personal resting baseline, blink-duration filtering,
  /// resting morphology guard, and anti-masking audit.
  static FaceAiScanResult evaluateRaw5sTimeline(
    List<FaceRawFrame> rawFrames, {
    PersonalFaceBaseline? baseline,
    String engine = 'faceapi_cnn+xception_fer+affectnet_mobilenet+mediapipe_facs_3d',
  }) {
    if (rawFrames.isEmpty) {
      return evaluate5sTimeline(const [], engine: engine);
    }
    final ears = rawFrames.map((f) => f.ear).where((v) => v > 0.05).toList();
    final openEar = baseline != null
        ? baseline.baseEar.clamp(0.165, 0.34)
        : (ears.length >= 3 ? _percentile(ears, 0.85).clamp(0.165, 0.34) : 0.22);

    final obs = rawFrames
        .map((f) => fuseRawFrame(f, baseline: baseline, adaptiveOpenEar: openEar))
        .toList();

    return evaluate5sTimeline(
      obs,
      engine: engine,
      personalOpenEarOverride: openEar,
      isCalibrated: baseline != null,
    );
  }

  static _BlinkDynamics _analyzeBlinkDynamics(
    List<FaceFrameObservation> samples,
    double personalOpenEar,
  ) {
    final n = samples.length;
    if (n == 0) {
      return const _BlinkDynamics(
        normalBlinkCount: 0,
        slowBlinkCount: 0,
        prolongedClosureCount: 0,
        effectivePerclos: 0.0,
        normalBlinkIndices: {},
        rapidBlinkStress: false,
      );
    }
    final closeThresh = personalOpenEar * 0.72;
    final droopThresh = personalOpenEar * 0.82;
    final normalBlinkIndices = <int>{};

    final spanMs = (samples.last.tMs - samples.first.tMs).toDouble();
    final totalMs = math.max(1000.0, spanMs > 0 ? spanMs : 5000.0);
    final avgStepMs = totalMs / math.max(1, n - 1);

    var normalBlinkCount = 0;
    var slowBlinkCount = 0;
    var prolongedClosureCount = 0;
    var slowClosureMs = 0.0;
    var prolongedClosureMs = 0.0;

    var i = 0;
    while (i < n) {
      final isClosed = samples[i].ear < closeThresh || samples[i].perclosHit;
      if (!isClosed) {
        i++;
        continue;
      }
      final startIdx = i;
      while (i < n && (samples[i].ear < closeThresh || samples[i].perclosHit)) {
        i++;
      }
      final endIdx = i - 1;
      final epMs = math.max(
        avgStepMs,
        (samples[endIdx].tMs - samples[startIdx].tMs) + avgStepMs * 0.75,
      );
      final reopenedAfter =
          i < n && samples[i].ear >= personalOpenEar * 0.80 && !samples[i].perclosHit;
      final reopenedBefore = startIdx > 0 &&
          samples[startIdx - 1].ear >= personalOpenEar * 0.80 &&
          !samples[startIdx - 1].perclosHit;

      if (epMs <= 390 && (reopenedAfter || reopenedBefore)) {
        normalBlinkCount++;
        for (var k = startIdx; k <= endIdx; k++) {
          normalBlinkIndices.add(k);
        }
      } else if (epMs < 750) {
        slowBlinkCount++;
        slowClosureMs += epMs;
      } else {
        prolongedClosureCount++;
        prolongedClosureMs += epMs;
      }
    }

    var sustainedDroopMs = 0.0;
    var j = 0;
    while (j < n) {
      if (normalBlinkIndices.contains(j)) {
        j++;
        continue;
      }
      final isDroop = samples[j].ear < droopThresh || samples[j].droopyEyes >= 0.42;
      if (!isDroop) {
        j++;
        continue;
      }
      final st = j;
      while (j < n &&
          !normalBlinkIndices.contains(j) &&
          (samples[j].ear < droopThresh || samples[j].droopyEyes >= 0.42)) {
        j++;
      }
      final en = j - 1;
      final runMs = (samples[en].tMs - samples[st].tMs) + avgStepMs * 0.6;
      if (runMs >= 950) {
        sustainedDroopMs += runMs;
      }
    }

    final effectivePerclos =
        ((prolongedClosureMs + slowClosureMs * 0.58 + sustainedDroopMs * 0.65) / totalMs)
            .clamp(0.0, 1.0);
    final rapidBlinkStress =
        normalBlinkCount >= 5 && slowBlinkCount == 0 && prolongedClosureCount == 0;

    return _BlinkDynamics(
      normalBlinkCount: normalBlinkCount,
      slowBlinkCount: slowBlinkCount,
      prolongedClosureCount: prolongedClosureCount,
      effectivePerclos: effectivePerclos,
      normalBlinkIndices: normalBlinkIndices,
      rapidBlinkStress: rapidBlinkStress,
    );
  }

  static double _frameEnergy(Map<String, double> probs) {
    double sum = 0;
    for (final k in kClasses) {
      sum += (probs[k] ?? 0) * _meta[k]!.score;
    }
    return sum;
  }

  static double _frameValence(Map<String, double> probs) {
    double sum = 0;
    for (final k in kClasses) {
      sum += (probs[k] ?? 0) * _meta[k]!.valence;
    }
    return sum;
  }

  static double _frameLowProb(Map<String, double> probs) {
    double sum = 0;
    for (final k in kLowClasses) {
      sum += probs[k] ?? 0;
    }
    return sum;
  }

  static double _framePosProb(Map<String, double> probs) {
    double sum = 0;
    for (final k in kPosClasses) {
      sum += probs[k] ?? 0;
    }
    return sum;
  }

  static String _topKey(Map<String, double> probs) {
    var bestK = 'calm_neutral';
    var bestP = -1.0;
    for (final k in kClasses) {
      final p = probs[k] ?? 0;
      if (p > bestP) {
        bestP = p;
        bestK = k;
      }
    }
    return bestK;
  }

  static Map<String, double> _avgProbs(List<FaceFrameObservation> samples) {
    final out = {for (final k in kClasses) k: 0.0};
    if (samples.isEmpty) {
      out['calm_neutral'] = 1.0;
      return out;
    }
    for (final s in samples) {
      for (final k in kClasses) {
        out[k] = out[k]! + (s.probs[k] ?? 0.0);
      }
    }
    for (final k in kClasses) {
      out[k] = out[k]! / samples.length;
    }
    return out;
  }

  static _PhaseStats _summarizePhase(
    List<FaceFrameObservation> samples,
    String stageVi,
    String stageEn,
    String timeRange,
  ) {
    final probs = _avgProbs(samples);
    final top = _topKey(probs);
    final n = math.max(1, samples.length);
    final energy = samples.fold<double>(0, (a, s) => a + _frameEnergy(s.probs)) / n;
    final valence = samples.fold<double>(0, (a, s) => a + _frameValence(s.probs)) / n;
    final lowProb = samples.fold<double>(0, (a, s) => a + _frameLowProb(s.probs)) / n;
    final posProb = samples.fold<double>(0, (a, s) => a + _framePosProb(s.probs)) / n;
    final upperFatigue = samples.fold<double>(0, (a, s) => a + s.upperFatigue) / n;
    final smileFrames = samples.where((s) => s.duchenneScore >= 0).toList();
    final forcedRatio = smileFrames.isEmpty
        ? 0.0
        : smileFrames.where((s) => s.isForcedSmile).length / smileFrames.length;
    final meanSmile = samples.fold<double>(0, (a, s) => a + s.au12Smile) / n;

    final forcedLabel = forcedRatio >= 0.55 &&
        (top == 'joy' || top == 'warm_smile' || meanSmile >= 0.25);
    final spec = _meta[top]!;
    return _PhaseStats(
      stageVi: stageVi,
      stageEn: stageEn,
      timeRange: timeRange,
      probs: probs,
      topKey: top,
      emotionVi: forcedLabel ? 'Cười gượng' : spec.shortVi,
      emotionEn: forcedLabel ? 'Forced smile' : spec.shortEn,
      emoji: forcedLabel ? '😬' : spec.emoji,
      score: energy.round(),
      valence: valence,
      lowProb: lowProb,
      posProb: posProb,
      upperFatigue: upperFatigue,
      forcedRatio: forcedRatio,
      meanSmile: meanSmile,
    );
  }

  /// Evaluates a full 5-second sequence of [FaceFrameObservation] samples
  /// with blink-duration filtering, adaptive open-eye EAR, static morphology guard,
  /// Duchenne smile check, and strict anti-masking shift detection.
  static FaceAiScanResult evaluate5sTimeline(
    List<FaceFrameObservation> rawSamples, {
    String engine = 'faceapi_cnn+xception_fer+affectnet_mobilenet+mediapipe_facs_3d',
    double? personalOpenEarOverride,
    bool isCalibrated = false,
  }) {
    if (rawSamples.isEmpty) {
      return FaceAiScanResult(
        emotionKey: 'Neutral',
        labelVi: 'Nét mặt bình thản · Ổn định',
        labelEn: 'Calm & Balanced · Neutral',
        score: 250,
        emoji: '😌',
        confidence: 66,
        summaryVi: 'Chưa đủ khung hình trong 5 giây để đánh giá.',
        summaryEn: 'Not enough frames captured across 5 seconds.',
        engine: engine,
        authenticityScore: 60,
        authenticityStatus: 'authentic',
        scanDurationSec: 5,
        sampleCount: 0,
        isCalibrated: isCalibrated,
      );
    }

    final sortedRaw = List<FaceFrameObservation>.from(rawSamples)
      ..sort((a, b) => a.tMs.compareTo(b.tMs));
    final ears = sortedRaw.map((s) => s.ear).where((v) => v.isFinite && v > 0.05).toList();
    final personalOpenEar = personalOpenEarOverride ??
        (ears.length >= 3 ? _percentile(ears, 0.85).clamp(0.165, 0.34) : 0.24);

    final blinkStats = _analyzeBlinkDynamics(sortedRaw, personalOpenEar);
    final cleanSamples = <FaceFrameObservation>[];
    for (var i = 0; i < sortedRaw.length; i++) {
      if (!blinkStats.normalBlinkIndices.contains(i)) {
        cleanSamples.add(sortedRaw[i]);
      }
    }
    final samples = cleanSamples.length >= 3 ? cleanSamples : sortedRaw;
    final total = samples.length;

    var s1 = samples.where((s) => s.tMs < 1700).toList();
    var s2 = samples.where((s) => s.tMs >= 1700 && s.tMs < 3400).toList();
    var s3 = samples.where((s) => s.tMs >= 3400).toList();
    if (s1.isEmpty || s2.isEmpty || s3.isEmpty) {
      final c1 = math.max(1, total ~/ 3);
      final c2 = math.max(c1 + 1, (total * 2) ~/ 3);
      s1 = samples.sublist(0, math.min(total, c1));
      s2 = samples.sublist(math.min(total - 1, c1), math.min(total, c2));
      s3 = samples.sublist(math.min(total - 1, c2));
    }

    final s0 = samples.where((s) => s.tMs < 1000).toList();
    final p1 = _summarizePhase(s1, 'Đầu phiên', 'Early', '0–1.7s');
    final p2 = _summarizePhase(s2, 'Giữa phiên', 'Mid', '1.7–3.4s');
    final p3 = _summarizePhase(s3, 'Cuối phiên', 'Late', '3.4–5.0s');
    final p0 = s0.isNotEmpty
        ? _summarizePhase(s0, 'Khởi đầu', 'Start', '0–1.0s')
        : p1;

    final secDominants = <String>[];
    final secEnergies = <double>[];
    final minBucketFrames = total >= 12 ? 2 : 1;
    for (var sec = 0; sec < 5; sec++) {
      final bucket = samples
          .where((s) =>
              s.tMs >= sec * 1000 &&
              s.tMs < (sec + 1) * 1000 + (sec == 4 ? 500 : 0))
          .toList();
      if (bucket.length >= minBucketFrames) {
        secDominants.add(_topKey(_avgProbs(bucket)));
        secEnergies.add(
          bucket.fold<double>(0, (a, s) => a + _frameEnergy(s.probs)) /
              bucket.length,
        );
      }
    }

    var classSwitches = 0;
    for (var i = 1; i < secDominants.length; i++) {
      if (secDominants[i] != secDominants[i - 1]) classSwitches++;
    }
    final maxEnergySwing = secEnergies.length >= 2
        ? secEnergies.reduce(math.max) - secEnergies.reduce(math.min)
        : 0.0;

    final meanValence =
        samples.fold<double>(0, (a, s) => a + _frameValence(s.probs)) / total;
    final valenceStdDev = math.sqrt(
      samples.fold<double>(
            0,
            (a, s) => a + math.pow(_frameValence(s.probs) - meanValence, 2),
          ) /
          total,
    );
    final perclos = blinkStats.effectivePerclos;
    final smilingSamples = samples.where((s) => s.duchenneScore >= 0).toList();
    final forcedSmileRatio = smilingSamples.isEmpty
        ? 0.0
        : smilingSamples.where((s) => s.isForcedSmile).length /
            smilingSamples.length;
    final meanDuchenne = smilingSamples.isEmpty
        ? -1.0
        : smilingSamples.fold<double>(0, (a, s) => a + s.duchenneScore) /
            smilingSamples.length;
    final lowFrameShare =
        samples.where((s) => kLowClasses.contains(_topKey(s.probs))).length /
            total;
    final avgAgreement =
        samples.fold<double>(0, (a, s) => a + s.modelAgreement) / total;

    final sortedFatigue = samples.map((s) => s.upperFatigue).toList()..sort();
    final sortedDistress = samples.map((s) => s.upperDistress).toList()..sort();
    final p85Idx = math.min(total - 1, (total * 0.85).floor());
    final peakUpperFatigue = sortedFatigue[p85Idx];
    final peakUpperDistress = sortedDistress[p85Idx];
    final peakYawn = samples.map((s) => s.yawnCue).reduce(math.max);

    final meanFearFacs = samples.fold<double>(0, (a, s) => a + s.fearFacs) / total;
    final meanAngerFacs = samples.fold<double>(0, (a, s) => a + s.angerFacs) / total;
    final meanSadFacs = samples.fold<double>(0, (a, s) => a + s.sadFacs) / total;
    final meanRawNeutral = samples.fold<double>(0, (a, s) => a + s.rawNeutral) / total;
    final meanSmile = samples.fold<double>(0, (a, s) => a + s.au12Smile) / total;

    final energyJump = p3.score - p1.score;
    final fastEnergyJump = p3.score - p0.score;
    final valenceJump = p3.valence - p1.valence;
    final smileJump = p3.meanSmile - p1.meanSmile;

    // 1. Late Positive Masking
    final earlyWasLow = kLowClasses.contains(p1.topKey) ||
        p1.lowProb >= 0.36 ||
        p1.score < 210 ||
        (p1.upperFatigue >= 0.35 && !kPosClasses.contains(p1.topKey)) ||
        (s0.length >= 2 &&
            (p0.lowProb >= 0.48 ||
                (kLowClasses.contains(p0.topKey) && p0.score < 175)) &&
            fastEnergyJump >= 130);
    final hasUpwardShift =
        (!kPosClasses.contains(p1.topKey) && kPosClasses.contains(p3.topKey)) ||
            (p3.posProb - p1.posProb >= 0.18) ||
            (p3.posProb - p0.posProb >= 0.26) ||
            energyJump >= 95 ||
            fastEnergyJump >= 130 ||
            valenceJump >= 0.28 ||
            smileJump >= 0.18;
    final latePositiveMasking = earlyWasLow && hasUpwardShift;

    // 2. Mask Collapse
    final maskCollapsedToLow = (p1.posProb >= 0.34 || p1.score >= 250) &&
        (kLowClasses.contains(p3.topKey) || p3.lowProb >= 0.40) &&
        (energyJump <= -95 || p3.lowProb - p1.lowProb >= 0.24);

    // 3. Persistent Forced / Non-Duchenne Smile
    final persistentForcedSmile =
        smilingSamples.length >= math.max(2, (total * 0.24).floor()) &&
            forcedSmileRatio >= 0.58 &&
            meanDuchenne >= 0 &&
            meanDuchenne < 0.42;

    // 4. Volatile / Deliberate Expression Switching
    final volatileActing =
        (classSwitches >= 2 && (valenceStdDev >= 0.24 || maxEnergySwing >= 160)) ||
            valenceStdDev >= 0.32 ||
            maxEnergySwing >= 210;

    final finalProbs = {for (final k in kClasses) k: 0.0};
    var authenticityStatus = 'authentic';
    var authenticityScore = 92;
    var shiftDetected = false;
    var forcedSmileDetected =
        persistentForcedSmile || (p3.forcedRatio >= 0.55 && latePositiveMasking);
    var morphologyGuarded = false;

    if (latePositiveMasking || maskCollapsedToLow) {
      authenticityStatus = 'masked_shift';
      shiftDetected = true;

      final candidatePool = latePositiveMasking ? [...s1, ...s2] : [...s3, ...s2];
      final baseLowSamples = candidatePool
          .where((s) => _frameLowProb(s.probs) >= 0.30 || s.upperFatigue >= 0.32)
          .toList();
      final anchorProbs = _avgProbs(
        baseLowSamples.isNotEmpty
            ? baseLowSamples
            : (latePositiveMasking ? (s0.isNotEmpty ? s0 : s1) : s3),
      );

      for (final k in kClasses) {
        var v = anchorProbs[k]! * 0.78 + p2.probs[k]! * 0.22;
        if (kPosClasses.contains(k)) v *= 0.12;
        if (k == 'calm_neutral') v *= 0.45;
        finalProbs[k] = v;
      }
      if (perclos >= 0.16 ||
          blinkStats.slowBlinkCount >= 2 ||
          blinkStats.prolongedClosureCount >= 1 ||
          peakUpperFatigue >= 0.36) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.30 + perclos * 0.45;
      }
      if (peakUpperDistress >= 0.34) {
        finalProbs['stressed'] = finalProbs['stressed']! + 0.16;
      }

      final shiftPenalty = math.min(
        48,
        (energyJump.abs() / 7 +
                valenceStdDev * 55 +
                (forcedSmileDetected ? 14 : 0))
            .round(),
      );
      authenticityScore = (76 - shiftPenalty).clamp(24, 58);
    } else if (persistentForcedSmile) {
      authenticityStatus = 'forced_smile';
      forcedSmileDetected = true;
      final fullAvg = _avgProbs(samples);
      for (final k in kClasses) {
        finalProbs[k] = fullAvg[k]!;
      }
      finalProbs['joy'] = finalProbs['joy']! * 0.14;
      finalProbs['excited_laugh'] = finalProbs['excited_laugh']! * 0.12;
      finalProbs['warm_smile'] = finalProbs['warm_smile']! * 0.26;
      finalProbs['confident_proud'] = finalProbs['confident_proud']! * 0.24;
      if (perclos >= 0.15 ||
          blinkStats.slowBlinkCount >= 2 ||
          peakUpperFatigue >= 0.35 ||
          peakYawn >= 0.45) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.40;
      } else if (peakUpperDistress >= 0.26 || lowFrameShare >= 0.25) {
        finalProbs['stressed'] = finalProbs['stressed']! + 0.40;
      } else {
        finalProbs['calm_neutral'] = finalProbs['calm_neutral']! + 0.38;
      }
      authenticityScore =
          (28 + math.max(0.0, meanDuchenne) * 75).round().clamp(30, 62);
    } else if (volatileActing) {
      authenticityStatus = 'volatile_shift';
      shiftDetected = true;
      for (final k in kClasses) {
        var v = p1.probs[k]! * 0.50 + p2.probs[k]! * 0.32 + p3.probs[k]! * 0.18;
        if ((lowFrameShare >= 0.30 || p1.lowProb >= 0.34) &&
            kPosClasses.contains(k)) {
          v *= 0.28;
        }
        finalProbs[k] = v;
      }
      if (perclos >= 0.18 || blinkStats.prolongedClosureCount >= 1) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.26;
      }
      authenticityScore =
          (74 - classSwitches * 10 - valenceStdDev * 52).round().clamp(28, 60);
    } else {
      authenticityStatus = 'authentic';
      for (final k in kClasses) {
        finalProbs[k] =
            p1.probs[k]! * 0.35 + p2.probs[k]! * 0.38 + p3.probs[k]! * 0.27;
      }
      if (perclos >= 0.18 ||
          blinkStats.slowBlinkCount >= 2 ||
          blinkStats.prolongedClosureCount >= 1 ||
          peakYawn >= 0.50) {
        if (meanDuchenne < 0.45) {
          finalProbs['fatigue'] = finalProbs['fatigue']! + 0.32 + perclos * 0.40;
          finalProbs['joy'] = finalProbs['joy']! * 0.35;
        }
      }
      if (blinkStats.rapidBlinkStress && peakUpperDistress >= 0.22) {
        finalProbs['stressed'] = finalProbs['stressed']! + 0.26;
      }

      // Static Morphology Guard for resting stern/wrinkled/hooded-eyelid faces.
      // Only guards the 4 morphology-prone classes so active Confused/Contempt/Disgust/Bored/Shame pass cleanly!
      const morphologyProne = {'anxiety', 'fatigue', 'anger', 'sadness'};
      final hasRealFatigue = perclos >= 0.14 ||
          blinkStats.slowBlinkCount >= 1 ||
          blinkStats.prolongedClosureCount >= 1 ||
          peakYawn >= 0.42 ||
          peakUpperFatigue >= 0.34;
      final hasActiveNegativeFacs = meanFearFacs >= 0.18 ||
          meanAngerFacs >= 0.22 ||
          meanSadFacs >= 0.18 ||
          peakUpperDistress >= 0.34;
      final tentativeTop = _topKey(finalProbs);
      final tentativeProb = finalProbs[tentativeTop]!;
      if (morphologyProne.contains(tentativeTop) &&
          !hasRealFatigue &&
          !hasActiveNegativeFacs &&
          valenceStdDev < 0.14 &&
          meanSmile < 0.18 &&
          meanRawNeutral >= 0.28 &&
          tentativeProb < 0.56) {
        morphologyGuarded = true;
        finalProbs['calm_neutral'] =
            math.max(finalProbs['calm_neutral']! * 1.65, tentativeProb + 0.12);
        finalProbs['anxiety'] = finalProbs['anxiety']! * 0.55;
        finalProbs['fatigue'] = finalProbs['fatigue']! * 0.50;
        finalProbs['anger'] = finalProbs['anger']! * 0.65;
        finalProbs['sadness'] = finalProbs['sadness']! * 0.65;
      }

      final stabilityBonus =
          ((1.0 - math.min(0.4, valenceStdDev)) * 18).round();
      final duchenneBonus = meanDuchenne >= 0.52 ? 5 : 0;
      authenticityScore =
          (72 + stabilityBonus + duchenneBonus + (avgAgreement * 6).round())
              .clamp(78, 98);
    }

    double fSum = 0;
    for (final k in kClasses) {
      finalProbs[k] = math.max(0.002, finalProbs[k]!);
      fSum += finalProbs[k]!;
    }
    for (final k in kClasses) {
      finalProbs[k] = finalProbs[k]! / fSum;
    }

    var ranked = kClasses
        .map((k) => MapEntry(k, finalProbs[k]!))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (authenticityStatus == 'masked_shift' &&
        !kLowClasses.contains(ranked.first.key)) {
      final bestLow = ranked.firstWhere((r) => kLowClasses.contains(r.key));
      finalProbs[bestLow.key] =
          math.max(finalProbs[bestLow.key]!, ranked.first.value + 0.14);
      final rSum = finalProbs.values.fold<double>(0, (a, b) => a + b);
      for (final k in kClasses) {
        finalProbs[k] = finalProbs[k]! / rSum;
      }
      ranked = kClasses
          .map((k) => MapEntry(k, finalProbs[k]!))
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
    }

    final topKey = ranked.first.key;
    final topProb = ranked.first.value;
    final secondProb = ranked.length > 1 ? ranked[1].value : 0.0;
    final spec = _meta[topKey]!;
    final conf = (58 + topProb * 30 + (topProb - secondProb) * 16)
        .round()
        .clamp(66, 98);

    final perclosPct = (perclos * 100).round();
    final duchennePct = meanDuchenne >= 0 ? (meanDuchenne * 100).round() : -1;

    final phases = [
      FaceTimelinePhase(
        stageVi: p1.stageVi,
        stageEn: p1.stageEn,
        timeRange: p1.timeRange,
        emotionVi: p1.emotionVi,
        emotionEn: p1.emotionEn,
        emoji: p1.emoji,
        score: p1.score,
      ),
      FaceTimelinePhase(
        stageVi: p2.stageVi,
        stageEn: p2.stageEn,
        timeRange: p2.timeRange,
        emotionVi: p2.emotionVi,
        emotionEn: p2.emotionEn,
        emoji: p2.emoji,
        score: p2.score,
      ),
      FaceTimelinePhase(
        stageVi: p3.stageVi,
        stageEn: p3.stageEn,
        timeRange: p3.timeRange,
        emotionVi: p3.emotionVi,
        emotionEn: p3.emotionEn,
        emoji: p3.emoji,
        score: p3.score,
      ),
    ];

    final blinkNoteVi = blinkStats.normalBlinkCount > 0
        ? ' Đã tự lọc ${blinkStats.normalBlinkCount} nhịp chớp mắt tự nhiên.'
        : '';
    final blinkNoteEn = blinkStats.normalBlinkCount > 0
        ? ' Filtered ${blinkStats.normalBlinkCount} normal reflexive blink(s).'
        : '';

    String badgeVi = isCalibrated
        ? 'Biểu cảm chân thực (đã trừ cơ địa mặt gốc)'
        : 'Biểu cảm nhất quán & chân thực (5s)';
    String badgeEn = isCalibrated
        ? 'Genuine Expression (Personal Baseline Applied)'
        : 'Consistent & Genuine Expression (5s)';
    String summaryVi;
    String summaryEn;

    if (authenticityStatus == 'masked_shift') {
      if (latePositiveMasking) {
        badgeVi = 'Phát hiện đổi biểu cảm cuối · Che giấu năng lượng thấp';
        badgeEn = 'Late Expression Shift · Masking Low Energy';
        summaryVi =
            'Cảnh báo đánh giá khắt khe 5s: Đầu phiên (${p1.timeRange}) ghi nhận "${p1.emotionVi}" nhưng cuối phiên (${p3.timeRange}) bạn đổi sang "${p3.emotionVi}". Hệ thống giữ trạng thái gốc thực tế (${spec.shortVi} · ${spec.score}) thay vì chấm năng lượng cao ảo.$blinkNoteVi';
        summaryEn =
            'Strict 5s audit: Early baseline (${p1.timeRange}) showed "${p1.emotionEn}" before shifting to "${p3.emotionEn}" at the end. Kept authentic underlying state (${spec.shortEn} · ${spec.score}).$blinkNoteEn';
      } else {
        badgeVi = 'Biểu cảm đầu phiên suy giảm · Lộ trạng thái thật cuối 5s';
        badgeEn = 'Initial Expression Faded · True State Revealed';
        summaryVi =
            'Cảnh báo 5s: Nét mặt mở đầu không duy trì được và tụt về trạng thái "${spec.shortVi}" ở nửa sau (PERCLOS mí mệt $perclosPct%). Hệ thống chấm theo trạng thái thật lộ ra.$blinkNoteVi';
        summaryEn =
            'Strict 5s audit: Opening expression faded into "${spec.shortEn}" in the second half (eye fatigue PERCLOS $perclosPct%). Scored by the true unmasked state.$blinkNoteEn';
      }
    } else if (authenticityStatus == 'forced_smile') {
      badgeVi = 'Nụ cười chưa tự nhiên (thiếu cơ mắt Duchenne AU6)';
      badgeEn = 'Non-Duchenne / Forced Smile (Low AU6 Eye Warmth)';
      summaryVi =
          'Phát hiện khóe miệng kéo cười nhưng cơ gò má/đuôi mắt Duchenne (AU6) thấp (${math.max(0, duchennePct)}%). Không chấm mức hưng phấn cao.$blinkNoteVi';
      summaryEn =
          'Detected mouth-only smile with low Duchenne cheek/eye warmth AU6 (${math.max(0, duchennePct)}%). Prevented inflated high-energy rating.$blinkNoteEn';
    } else if (authenticityStatus == 'volatile_shift') {
      badgeVi = 'Biểu cảm thay đổi liên tục ($classSwitches+ lần trong 5s)';
      badgeEn = 'Volatile Expression ($classSwitches+ shifts in 5s)';
      summaryVi =
          'Bạn thay đổi biểu cảm nhiều lần trong 5 giây. Hệ thống ưu tiên nền cơ mặt tự nhiên đầu phiên & dấu hiệu mí mắt/chân mày không chủ ý để loại nhiễu diễn xuất.$blinkNoteVi';
      summaryEn =
          'Multiple expression shifts detected across 5s. Prioritized spontaneous early baseline and involuntary ocular/brow biomarkers.$blinkNoteEn';
    } else if (morphologyGuarded) {
      badgeVi = 'Mặt thả lỏng ổn định (đã lọc nhiễu cơ địa/nếp nhăn)';
      badgeEn = 'Steady Resting Face (Wrinkle/Morphology Bias Filtered)';
      summaryVi =
          'Gương mặt ổn định xuyên suốt 5s không có dấu hiệu mệt mỏi mí mắt hay căng cơ chủ động — đã lọc nhiễu nếp nhăn/cơ mặt nghiêm.$blinkNoteVi';
      summaryEn =
          'Steady relaxed face across 5s with no active eye fatigue or muscle tension — resting wrinkle/stern bias filtered.$blinkNoteEn';
    } else {
      summaryVi =
          'Biểu cảm "${spec.shortVi}" duy trì ổn định xuyên suốt 5 giây (${rawSamples.length} khung hình · độ chân thực $authenticityScore%${duchennePct >= 0 ? ' · Duchenne AU6 $duchennePct%' : ''}).$blinkNoteVi';
      summaryEn =
          '"${spec.shortEn}" expression remained steady across the full 5s scan (${rawSamples.length} frames · authenticity $authenticityScore%${duchennePct >= 0 ? ' · Duchenne AU6 $duchennePct%' : ''}).$blinkNoteEn';
    }

    return FaceAiScanResult(
      emotionKey: spec.emotionKey,
      labelVi: authenticityStatus == 'masked_shift'
          ? '${spec.shortVi} (ẩn sau đổi biểu cảm)'
          : (authenticityStatus == 'forced_smile' && topKey == 'calm_neutral'
              ? 'Cười xã giao · Trung tính thận trọng'
              : spec.labelVi),
      labelEn: authenticityStatus == 'masked_shift'
          ? '${spec.shortEn} (Underlying / Masked)'
          : (authenticityStatus == 'forced_smile' && topKey == 'calm_neutral'
              ? 'Social Smile · Cautious Neutral'
              : spec.labelEn),
      score: spec.score,
      emoji: spec.emoji,
      confidence: conf,
      summaryVi: summaryVi,
      summaryEn: summaryEn,
      engine: engine,
      authenticityScore: authenticityScore,
      authenticityStatus: authenticityStatus,
      authenticityBadgeVi: badgeVi,
      authenticityBadgeEn: badgeEn,
      timelinePhases: phases,
      shiftDetected: shiftDetected,
      forcedSmileDetected: forcedSmileDetected,
      scanDurationSec: 5,
      sampleCount: rawSamples.length,
      perclosPct: perclosPct,
      duchennePct: duchennePct,
      normalBlinkCount: blinkStats.normalBlinkCount,
      slowBlinkCount: blinkStats.slowBlinkCount,
      isCalibrated: isCalibrated,
      morphologyGuarded: morphologyGuarded,
    );
  }
}
