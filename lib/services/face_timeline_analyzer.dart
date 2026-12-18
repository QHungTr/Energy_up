import 'dart:math' as math;

import '../models/face_ai_result.dart';

/// A single timestamped frame observation captured during a 5-second Face AI scan.
class FaceFrameObservation {
  final int tMs; // 0..5000 ms elapsed from scan start
  final Map<String, double> probs; // normalized probabilities over kClasses
  final double ear; // Eye Aspect Ratio (~0.26–0.34 alert; <0.225 tired/droopy)
  final bool perclosHit; // heavy/droopy eyelid frame
  final double au12Smile; // mouth corner smile intensity (0..1)
  final double au6Cheek; // orbicularis oculi / Duchenne cheek raise (0..1)
  final double au4BrowDown; // brow furrow tension (0..1)
  final double au1BrowInner; // inner brow worry/sadness raise (0..1)
  final double au23MouthPress; // lip tension press (0..1)
  final double au20MouthStretch; // horizontal grimace stretch (0..1)
  final double smileAsymmetry; // left/right smile asymmetry (0..1)
  final double upperFatigue; // 0..1 involuntary ocular/yawn/slump fatigue cue
  final double upperDistress; // 0..1 involuntary brow/eye distress cue
  final double modelAgreement; // 0..1 cross-CNN agreement

  const FaceFrameObservation({
    required this.tMs,
    required this.probs,
    this.ear = 0.28,
    this.perclosHit = false,
    this.au12Smile = 0.0,
    this.au6Cheek = 0.0,
    this.au4BrowDown = 0.0,
    this.au1BrowInner = 0.0,
    this.au23MouthPress = 0.0,
    this.au20MouthStretch = 0.0,
    this.smileAsymmetry = 0.0,
    this.upperFatigue = 0.0,
    this.upperDistress = 0.0,
    this.modelAgreement = 0.85,
  });

  bool get smileSignalPresent =>
      au12Smile >= 0.22 ||
      (probs['joy'] ?? 0) + (probs['warm_smile'] ?? 0) >= 0.36;

  /// Duchenne genuineness index (0..1) when smiling; -1 when not smiling.
  double get duchenneScore {
    if (!smileSignalPresent) return -1;
    final eyeWarmth = au6Cheek * 0.78 + (ear > 0.23 ? 0.04 : 0.0);
    final expected = math.max(0.16, au12Smile * 0.58);
    final rawRatio = eyeWarmth / expected;
    final tensionLeak = au4BrowDown * 0.95 +
        au1BrowInner * 0.55 +
        au23MouthPress * 0.55 +
        au20MouthStretch * 0.50 +
        (perclosHit ? 0.28 : 0.0);
    final asymPenalty = math.max(0.0, smileAsymmetry - 0.18) * 0.65;
    return (rawRatio - tensionLeak - asymPenalty).clamp(0.0, 1.0);
  }

  /// True when mouth pulls into a smile without genuine Duchenne cheek/eye warmth
  /// or while upper-face fatigue/tension leaks through.
  bool get isForcedSmile {
    if (!smileSignalPresent) return false;
    final d = duchenneScore;
    return d < 0.42 ||
        (au12Smile >= 0.26 && au6Cheek < 0.11) ||
        (upperFatigue >= 0.40 && au6Cheek < 0.24) ||
        (upperDistress >= 0.34 && au12Smile >= 0.22);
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
  final double perclos;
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
    required this.perclos,
    required this.forcedRatio,
    required this.meanSmile,
  });
}

/// Strict 5-Second Full-Timeline Facial Expression & Authenticity Evaluator.
///
/// Mirrors the exact temporal anti-masking, Duchenne AU6+AU12 verification,
/// PERCLOS ocular fatigue tracking, and volatility audit logic in `web/face_ai_beta.html`.
class FaceTimelineAnalyzer {
  static const List<String> kClasses = [
    'joy',
    'warm_smile',
    'surprise_clarity',
    'calm_neutral',
    'anger',
    'stressed',
    'anxiety',
    'sadness',
    'fatigue',
  ];

  static const Set<String> kLowClasses = {
    'anger',
    'stressed',
    'anxiety',
    'sadness',
    'fatigue',
  };

  static const Set<String> kPosClasses = {
    'joy',
    'warm_smile',
    'surprise_clarity',
  };

  static const Map<String, _ClassSpec> _meta = {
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
    'warm_smile': _ClassSpec(
      emotionKey: 'Content',
      score: 360,
      valence: 0.62,
      emoji: '😊',
      shortVi: 'Thư thái',
      shortEn: 'Warmth',
      labelVi: 'Mỉm cười tự nhiên · Hài lòng',
      labelEn: 'Natural Warm Smile · Content',
    ),
    'surprise_clarity': _ClassSpec(
      emotionKey: 'Clarity',
      score: 400,
      valence: 0.45,
      emoji: '✨',
      shortVi: 'Tỉnh táo',
      shortEn: 'Alert',
      labelVi: 'Tỉnh táo · Sáng suốt',
      labelEn: 'Alert & Clear · Clarity',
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
    'anger': _ClassSpec(
      emotionKey: 'Frustration',
      score: 155,
      valence: -0.68,
      emoji: '😤',
      shortVi: 'Bực bội',
      shortEn: 'Frustrated',
      labelVi: 'Cau mày căng thẳng · Bực bội',
      labelEn: 'Furrowed Brow · Frustration',
    ),
    'stressed': _ClassSpec(
      emotionKey: 'Stressed',
      score: 105,
      valence: -0.62,
      emoji: '😣',
      shortVi: 'Căng thẳng',
      shortEn: 'Stressed',
      labelVi: 'Cơ mặt gồng căng · Căng thẳng',
      labelEn: 'Facial Tension · Stressed',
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
    'fatigue': _ClassSpec(
      emotionKey: 'Fatigue',
      score: 60,
      valence: -0.78,
      emoji: '😮‍💨',
      shortVi: 'Mệt mỏi',
      shortEn: 'Fatigued',
      labelVi: 'Ánh mắt mệt mỏi · Uể oải',
      labelEn: 'Droopy / Tired Gaze · Fatigue',
    ),
  };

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
    final perclos = samples.where((s) => s.perclosHit).length / n;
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
      perclos: perclos,
      forcedRatio: forcedRatio,
      meanSmile: meanSmile,
    );
  }

  /// Evaluates a full 5-second sequence of [FaceFrameObservation] samples
  /// from `0ms` to `5000ms` with strict authenticity, Duchenne smile, PERCLOS,
  /// and anti-masking shift detection.
  static FaceAiScanResult evaluate5sTimeline(
    List<FaceFrameObservation> samples, {
    String engine = 'faceapi_cnn+xception_fer+affectnet_mobilenet+mediapipe_facs_3d',
  }) {
    if (samples.isEmpty) {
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
      );
    }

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

    // 5 x 1-second buckets to count expression switching & swing
    final secDominants = <String>[];
    final secEnergies = <double>[];
    for (var sec = 0; sec < 5; sec++) {
      final bucket = samples
          .where((s) =>
              s.tMs >= sec * 1000 &&
              s.tMs < (sec + 1) * 1000 + (sec == 4 ? 500 : 0))
          .toList();
      if (bucket.isNotEmpty) {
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
    final perclos = samples.where((s) => s.perclosHit).length / total;
    final avgEar = samples.fold<double>(0, (a, s) => a + s.ear) / total;
    final smilingSamples =
        samples.where((s) => s.duchenneScore >= 0).toList();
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

    final energyJump = p3.score - p1.score;
    final fastEnergyJump = p3.score - p0.score;
    final valenceJump = p3.valence - p1.valence;
    final smileJump = p3.meanSmile - p1.meanSmile;

    // 1. Late Positive Masking ("ban đầu mệt / buồn / căng -> cuối phiên cố cười")
    // Requires an actual temporal upward shift from Early -> Late (steady forced smiles go to forced_smile!)
    final earlyWasLow = kLowClasses.contains(p1.topKey) ||
        p1.lowProb >= 0.36 ||
        p1.score < 210 ||
        (p1.upperFatigue >= 0.33 && !kPosClasses.contains(p1.topKey)) ||
        (p1.perclos >= 0.30 && !kPosClasses.contains(p1.topKey)) ||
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

    // 2. Mask Collapse (opening smile/neutral collapses into low-energy by end)
    final maskCollapsedToLow = (p1.posProb >= 0.34 || p1.score >= 250) &&
        (kLowClasses.contains(p3.topKey) || p3.lowProb >= 0.40) &&
        (energyJump <= -95 || p3.lowProb - p1.lowProb >= 0.24);

    // 3. Persistent Forced / Non-Duchenne Smile throughout scan
    final persistentForcedSmile =
        smilingSamples.length >= math.max(2, (total * 0.22).floor()) &&
            forcedSmileRatio >= 0.52 &&
            meanDuchenne >= 0 &&
            meanDuchenne < 0.44;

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

    if (latePositiveMasking || maskCollapsedToLow) {
      authenticityStatus = 'masked_shift';
      shiftDetected = true;

      final candidatePool = latePositiveMasking ? [...s1, ...s2] : [...s3, ...s2];
      final baseLowSamples = candidatePool
          .where((s) =>
              _frameLowProb(s.probs) >= 0.30 ||
              s.upperFatigue >= 0.30 ||
              s.perclosHit)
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
      if (perclos >= 0.22 || avgEar < 0.232 || peakUpperFatigue >= 0.36) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.28 + perclos * 0.45;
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
      finalProbs['warm_smile'] = finalProbs['warm_smile']! * 0.26;
      if (perclos >= 0.18 || avgEar < 0.235 || peakUpperFatigue >= 0.32) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.38;
      } else if (peakUpperDistress >= 0.26 || lowFrameShare >= 0.25) {
        finalProbs['stressed'] = finalProbs['stressed']! + 0.38;
      } else {
        finalProbs['calm_neutral'] = finalProbs['calm_neutral']! + 0.36;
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
      if (perclos >= 0.24 || avgEar < 0.23) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.24;
      }
      authenticityScore =
          (74 - classSwitches * 10 - valenceStdDev * 52).round().clamp(28, 60);
    } else {
      authenticityStatus = 'authentic';
      for (final k in kClasses) {
        finalProbs[k] =
            p1.probs[k]! * 0.35 + p2.probs[k]! * 0.38 + p3.probs[k]! * 0.27;
      }
      if (perclos >= 0.30 && meanDuchenne < 0.45) {
        finalProbs['fatigue'] = finalProbs['fatigue']! + 0.30;
        finalProbs['joy'] = finalProbs['joy']! * 0.35;
      }
      final stabilityBonus =
          ((1.0 - math.min(0.4, valenceStdDev)) * 18).round();
      final duchenneBonus = meanDuchenne >= 0.52 ? 5 : 0;
      authenticityScore =
          (72 + stabilityBonus + duchenneBonus + (avgAgreement * 6).round())
              .clamp(76, 98);
    }

    // Normalize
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

    // Hard safety guard: masked_shift must never return High Energy
    if (authenticityStatus == 'masked_shift' &&
        !kLowClasses.contains(ranked.first.key)) {
      final bestLow =
          ranked.firstWhere((r) => kLowClasses.contains(r.key));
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

    String badgeVi = 'Biểu cảm nhất quán & chân thực (5s)';
    String badgeEn = 'Consistent & Genuine Expression (5s)';
    String summaryVi;
    String summaryEn;

    if (authenticityStatus == 'masked_shift') {
      if (latePositiveMasking) {
        badgeVi = 'Phát hiện đổi biểu cảm cuối · Che giấu năng lượng thấp';
        badgeEn = 'Late Expression Shift · Masking Low Energy';
        summaryVi =
            'Cảnh báo đánh giá khắt khe 5s: Đầu phiên (${p1.timeRange}) ghi nhận "${p1.emotionVi}" nhưng cuối phiên (${p3.timeRange}) bạn đổi sang "${p3.emotionVi}". Hệ thống giữ trạng thái gốc thực tế (${spec.shortVi} · ${spec.score}) thay vì chấm năng lượng cao ảo.';
        summaryEn =
            'Strict 5s audit: Early baseline (${p1.timeRange}) showed "${p1.emotionEn}" before shifting to "${p3.emotionEn}" at the end. Kept authentic underlying state (${spec.shortEn} · ${spec.score}) instead of an inflated high score.';
      } else {
        badgeVi = 'Biểu cảm đầu phiên suy giảm · Lộ trạng thái thật cuối 5s';
        badgeEn = 'Initial Expression Faded · True State Revealed';
        summaryVi =
            'Cảnh báo 5s: Nét mặt mở đầu không duy trì được và tụt về trạng thái "${spec.shortVi}" ở nửa sau (PERCLOS mí mệt $perclosPct%). Hệ thống chấm theo trạng thái thật lộ ra.';
        summaryEn =
            'Strict 5s audit: Opening expression faded into "${spec.shortEn}" in the second half (eye fatigue PERCLOS $perclosPct%). Scored by the true unmasked state.';
      }
    } else if (authenticityStatus == 'forced_smile') {
      badgeVi = 'Nụ cười chưa tự nhiên (thiếu cơ mắt Duchenne AU6)';
      badgeEn = 'Non-Duchenne / Forced Smile (Low AU6 Eye Warmth)';
      summaryVi =
          'Phát hiện khóe miệng kéo cười nhưng cơ gò má/đuôi mắt Duchenne (AU6) thấp (${math.max(0, duchennePct)}%) hoặc vùng mắt/mày vẫn căng mệt (PERCLOS $perclosPct%). Không chấm mức hưng phấn cao.';
      summaryEn =
          'Detected mouth-only smile with low Duchenne cheek/eye warmth AU6 (${math.max(0, duchennePct)}%) or underlying eye/brow fatigue (PERCLOS $perclosPct%). Prevented inflated high-energy rating.';
    } else if (authenticityStatus == 'volatile_shift') {
      badgeVi = 'Biểu cảm thay đổi liên tục ($classSwitches+ lần trong 5s)';
      badgeEn = 'Volatile Expression ($classSwitches+ shifts in 5s)';
      summaryVi =
          'Bạn thay đổi biểu cảm nhiều lần trong 5 giây. Hệ thống ưu tiên nền cơ mặt tự nhiên đầu phiên & dấu hiệu mí mắt/chân mày không chủ ý để loại nhiễu diễn xuất.';
      summaryEn =
          'Multiple expression shifts detected across 5s. Prioritized spontaneous early baseline and involuntary ocular/brow biomarkers to filter out deliberate posing.';
    } else {
      summaryVi =
          'Biểu cảm "${spec.shortVi}" duy trì ổn định xuyên suốt 5 giây ($total khung hình · độ chân thực $authenticityScore%${duchennePct >= 0 ? ' · Duchenne AU6 $duchennePct%' : ''}).';
      summaryEn =
          '"${spec.shortEn}" expression remained steady across the full 5s scan ($total frames · authenticity $authenticityScore%${duchennePct >= 0 ? ' · Duchenne AU6 $duchennePct%' : ''}).';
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
      sampleCount: total,
      perclosPct: perclosPct,
      duchennePct: duchennePct,
    );
  }
}
