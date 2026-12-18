import 'package:flutter_test/flutter_test.dart';

import 'package:angel/services/face_timeline_analyzer.dart';

/// Helper to build a 5-second stream of ~36 raw sensor frames (~140ms per frame)
/// simulating real-world 4-AI camera telemetry including optional blink episodes.
List<FaceRawFrame> _buildRaw5sStream({
  required FaceRawFrame Function(int tMs, int idx) frameBuilder,
  int frameCount = 36,
  int stepMs = 140,
}) {
  return List.generate(
    frameCount,
    (i) => frameBuilder(i * stepMs, i),
  );
}

void main() {
  group('Face AI v6 — Resting Stern/Wrinkled Morphology & Hooded-Eyelid Calibration', () {
    test('1. Uncalibrated resting stern/serious face ("cơ địa mặt cọc cằn") reads Neutral, NOT Anger/Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          // Two natural quick blinks at ~1.1s (2 frames = 240ms) and ~3.8s (2 frames = 240ms)
          final isBlink = (i == 8 || i == 9) || (i == 27 || i == 28);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.46, 'angry': 0.28, 'sad': 0.14, 'fearful': 0.08, 'happy': 0.04},
            ear: isBlink ? 0.11 : 0.245,
            au4BrowDown: 0.17, // resting stern brow shadow below 0.18 deadzone
            au15Frown: 0.12, // naturally slightly flat/downturned lip corners
            au43EyeBlink: isBlink ? 0.82 : 0.14,
            eyeLookDown: 0.26, // normal laptop webcam viewing angle
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Neutral');
      expect(res.isHigh, isTrue);
      expect(res.normalBlinkCount, 2);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
      expect(res.authenticityStatus, 'authentic');
    });

    test('2. Uncalibrated wrinkled / mature resting face ("mặt hơi nhăn") reads Neutral, NOT Fear/Anxiety or Sadness', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final isBlink = (i == 12 || i == 13);
          return FaceRawFrame(
            tMs: tMs,
            // Classic CNN wrinkle-texture bias: fearful=0.36 & sad=0.22 on a totally calm face!
            cnn: const {'neutral': 0.36, 'fearful': 0.36, 'sad': 0.20, 'angry': 0.06, 'happy': 0.02},
            ear: isBlink ? 0.10 : 0.235,
            au1BrowInner: 0.15, // forehead lines at rest (below 0.17 deadzone)
            au5EyeWide: 0.05,   // eyes NOT wide in fear!
            au20MouthStretch: 0.04, // mouth NOT stretched in fear!
            au15Frown: 0.13,    // marionette lines at rest (below 0.15 deadzone)
            au43EyeBlink: isBlink ? 0.80 : 0.16,
            eyeLookDown: 0.25,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Neutral');
      expect(res.isHigh, isTrue);
      expect(res.normalBlinkCount, 1);
      expect(res.perclosPct, 0);
    });

    test('3. Uncalibrated Asian / hooded narrow eyelids wide awake (EAR=0.20) with 2 blinks reads Neutral, NOT Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final isBlink = (i == 6 || i == 7) || (i == 24 || i == 25);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.62, 'sad': 0.14, 'fearful': 0.10, 'happy': 0.08, 'angry': 0.06},
            ear: isBlink ? 0.095 : 0.202, // naturally narrow/hooded eyelids!
            au43EyeBlink: isBlink ? 0.84 : 0.18, // hooded lid baseline float
            eyeLookDown: 0.28, // looking at phone/laptop screen below webcam
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Neutral');
      expect(res.isHigh, isTrue);
      expect(res.normalBlinkCount, 2);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
    });

    test('4. Calibrated severe stern + wrinkled + hooded-eyelid user at rest reads Neutral with high authenticity', () {
      // Simulate user's 2-second resting face calibration capture (with 1 blink inside calibration!)
      final calibFrames = List.generate(18, (i) {
        final blink = i == 7 || i == 8;
        return FaceRawFrame(
          tMs: i * 120,
          cnn: const {'neutral': 0.30, 'fearful': 0.34, 'sad': 0.22, 'angry': 0.14},
          ear: blink ? 0.10 : 0.198,
          au4BrowDown: 0.28,
          au1BrowInner: 0.24,
          au15Frown: 0.20,
          au43EyeBlink: blink ? 0.85 : 0.22,
          eyeLookDown: 0.28,
        );
      });
      final baseline = FaceTimelineAnalyzer.calibrateRestingBaseline(calibFrames);
      expect(baseline.baseEar, closeTo(0.198, 0.01));
      expect(baseline.baseFacs['au4BrowDown'], closeTo(0.28, 0.02));
      expect(baseline.baseCnn['fearful'], closeTo(0.34, 0.02));

      // Now run a 5s scan on this exact resting face -> must be Neutral (250), NOT Fear or Fatigue!
      final restScan = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final blink = (i == 10 || i == 11) || (i == 29 || i == 30);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.30, 'fearful': 0.35, 'sad': 0.21, 'angry': 0.14},
            ear: blink ? 0.095 : 0.198,
            au4BrowDown: 0.29,
            au1BrowInner: 0.24,
            au15Frown: 0.20,
            au43EyeBlink: blink ? 0.85 : 0.22,
            eyeLookDown: 0.28,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(restScan, baseline: baseline);
      expect(res.emotionKey, 'Neutral');
      expect(res.isCalibrated, isTrue);
      expect(res.isHigh, isTrue);
      expect(res.normalBlinkCount, 2);
      expect(res.perclosPct, 0);
      expect(res.authenticityScore, greaterThanOrEqualTo(85));
    });

    test('5. Same calibrated stern/hooded user when ACTUALLY fatigued (relative EAR drop + slow 560ms blink) reads Fatigue', () {
      const baseline = PersonalFaceBaseline(
        baseEar: 0.20,
        baseFacs: {'au4BrowDown': 0.28, 'au1BrowInner': 0.24, 'au43EyeBlink': 0.22, 'eyeLookDown': 0.28},
        baseCnn: {'neutral': 0.32, 'fearful': 0.32, 'sad': 0.20, 'angry': 0.14},
      );

      final tiredScan = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          // Two heavy slow blinks (4 frames = ~560ms each) + relative droop to 0.155 (77.5% of 0.20)
          final slowClosure = (i >= 6 && i <= 9) || (i >= 22 && i <= 25);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.22, 'sad': 0.48, 'fearful': 0.18, 'angry': 0.10},
            ear: slowClosure ? 0.10 : 0.155,
            au4BrowDown: 0.29,
            au1BrowInner: 0.25,
            au43EyeBlink: slowClosure ? 0.85 : 0.56,
            eyeLookDown: 0.36,
            headPitchDeg: 22.0, // head slumping forward
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(tiredScan, baseline: baseline);
      expect(res.emotionKey, 'Fatigue');
      expect(res.isHigh, isFalse);
      expect(res.slowBlinkCount, greaterThanOrEqualTo(2));
      expect(res.perclosPct, greaterThanOrEqualTo(18));
    });

    test('6. Same calibrated stern/wrinkled user when ACTUALLY fearful/anxious reads Anxiety', () {
      const baseline = PersonalFaceBaseline(
        baseEar: 0.20,
        baseFacs: {'au4BrowDown': 0.26, 'au1BrowInner': 0.20, 'au5EyeWide': 0.05, 'au20MouthStretch': 0.04},
        baseCnn: {'neutral': 0.35, 'fearful': 0.30, 'sad': 0.20, 'angry': 0.15},
      );

      final anxiousScan = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'fearful': 0.74, 'surprised': 0.10, 'neutral': 0.10, 'sad': 0.06},
          ear: 0.215, // eyes widen slightly in fear
          au1BrowInner: 0.58, // active jump ABOVE 0.20 baseline!
          au5EyeWide: 0.48,   // active wide-eyed fear!
          au20MouthStretch: 0.42, // tense horizontal lip pull!
          au4BrowDown: 0.28,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(anxiousScan, baseline: baseline);
      expect(res.emotionKey, 'Anxiety');
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });

    test('7. Same calibrated stern/hooded user genuinely smiling reads Joy (540)', () {
      const baseline = PersonalFaceBaseline(
        baseEar: 0.20,
        baseFacs: {'au4BrowDown': 0.26, 'au1BrowInner': 0.20, 'au43EyeBlink': 0.20},
        baseCnn: {'neutral': 0.35, 'fearful': 0.30, 'sad': 0.20, 'angry': 0.15},
      );

      final happyScan = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final blink = (i == 15 || i == 16);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.84, 'neutral': 0.10, 'fearful': 0.03, 'sad': 0.03},
            ear: blink ? 0.10 : 0.198,
            au12Smile: 0.64,
            au6Cheek: 0.46,
            au7EyeSquint: 0.32,
            au4BrowDown: 0.12,
            au43EyeBlink: blink ? 0.80 : 0.15,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(happyScan, baseline: baseline);
      expect(res.emotionKey, 'Joy');
      expect(res.score, 540);
      expect(res.isHigh, isTrue);
      expect(res.authenticityStatus, 'authentic');
      expect(res.normalBlinkCount, 1);
      expect(res.perclosPct, 0);
    });
  });

  group('Face AI v6 — Blink Dynamics Discrimination (Normal vs Rapid vs Slow vs Microsleep)', () {
    test('8. Genuine Joy with 2 normal reflexive blinks (even in Phase 1 at t=0.4s!) stays Joy with 0% PERCLOS', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final isBlink = (i == 3 || i == 4) || (i == 25 || i == 26); // 280ms normal blinks
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.82, 'neutral': 0.12, 'sad': 0.03, 'fearful': 0.03},
            ear: isBlink ? 0.11 : 0.285,
            au12Smile: 0.62,
            au6Cheek: 0.44,
            au43EyeBlink: isBlink ? 0.85 : 0.06,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Joy');
      expect(res.score, 540);
      expect(res.shiftDetected, isFalse);
      expect(res.authenticityStatus, 'authentic');
      expect(res.normalBlinkCount, 2);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
    });

    test('9. Calm Neutral face with 3 normal blinks (180–280ms each) stays Neutral with 0% PERCLOS', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final isBlink = (i == 4 || i == 5) || (i == 16 || i == 17) || (i == 30 || i == 31);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.76, 'sad': 0.10, 'happy': 0.08, 'angry': 0.06},
            ear: isBlink ? 0.10 : 0.275,
            au43EyeBlink: isBlink ? 0.84 : 0.05,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Neutral');
      expect(res.isHigh, isTrue);
      expect(res.normalBlinkCount, 3);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
    });

    test('10. Rapid nervous blinking (6 quick blinks in 5s) + brow/lip tension reads Stressed/Anxiety, NOT Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          // 6 short blinks (1 frame = 140ms each) spaced evenly
          final isBlink = i == 3 || i == 9 || i == 15 || i == 21 || i == 27 || i == 33;
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'fearful': 0.34, 'angry': 0.26, 'neutral': 0.28, 'sad': 0.12},
            ear: isBlink ? 0.11 : 0.27,
            au4BrowDown: 0.44,
            au23MouthPress: 0.42,
            au20MouthStretch: 0.34,
            au43EyeBlink: isBlink ? 0.82 : 0.06,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.normalBlinkCount, 6);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, isNot('Fatigue'));
    });

    test('11. Slow heavy drowsy blinks (2 slow closures >= 560ms each) accurately reads Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          // Two slow closures lasting 4 frames (~560ms) each
          final slowClose = (i >= 5 && i <= 8) || (i >= 21 && i <= 24);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.34, 'sad': 0.42, 'fearful': 0.12, 'angry': 0.12},
            ear: slowClose ? 0.11 : 0.255,
            au43EyeBlink: slowClose ? 0.88 : 0.36,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Fatigue');
      expect(res.isHigh, isFalse);
      expect(res.slowBlinkCount, 2);
      expect(res.perclosPct, greaterThanOrEqualTo(12));
    });

    test('12. Microsleep (1.1s prolonged eye closure) + yawning MAR=0.56 accurately reads Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final microsleep = i >= 12 && i <= 20; // 9 frames = ~1.26s closed!
          final yawn = i >= 26 && i <= 31;
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'neutral': 0.45, 'sad': 0.35, 'surprised': 0.12, 'happy': 0.08},
            ear: microsleep ? 0.09 : 0.25,
            mar: yawn ? 0.56 : 0.09,
            au26JawOpen: yawn ? 0.65 : 0.04,
            au43EyeBlink: microsleep ? 0.92 : 0.28,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Fatigue');
      expect(res.isHigh, isFalse);
      expect(res.perclosPct, greaterThanOrEqualTo(20));
    });
  });

  group('Face AI v6 — Strict 5s Anti-Masking, Forced Smile & Full Emotion Spectrum', () {
    test('13. Classic anti-masking: Tired 0–3.2s -> Forced smile 3.3–5.0s reads Fatigue (masked_shift)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          if (tMs < 3300) {
            final slowClose = i >= 4 && i <= 7;
            return FaceRawFrame(
              tMs: tMs,
              cnn: const {'sad': 0.46, 'neutral': 0.36, 'fearful': 0.12, 'happy': 0.06},
              ear: slowClose ? 0.10 : 0.20,
              au43EyeBlink: slowClose ? 0.88 : 0.50,
              headPitchDeg: 22.0,
            );
          }
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.72, 'neutral': 0.16, 'sad': 0.12},
            ear: 0.265,
            au12Smile: 0.58,
            au6Cheek: 0.06, // mouth-only forced smile!
            au43EyeBlink: 0.24,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, 'Fatigue');
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.shiftDetected, isTrue);
      expect(res.authenticityScore, lessThan(60));
    });

    test('14. Actor anti-masking: Tired 0–1.6s -> Polished Duchenne smile 1.7–5.0s STILL caught as masked_shift (Low)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          if (tMs < 1700) {
            final slowClose = i >= 2 && i <= 5;
            return FaceRawFrame(
              tMs: tMs,
              cnn: const {'sad': 0.54, 'neutral': 0.30, 'fearful': 0.10, 'happy': 0.06},
              ear: slowClose ? 0.10 : 0.19,
              au43EyeBlink: slowClose ? 0.90 : 0.54,
              au15Frown: 0.36,
              headPitchDeg: 24.0,
            );
          }
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.86, 'neutral': 0.10, 'sad': 0.04},
            ear: 0.275,
            au12Smile: 0.64,
            au6Cheek: 0.45,
            au43EyeBlink: 0.08,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.shiftDetected, isTrue);
    });

    test('15. Fast switch anti-masking: Sad/Exhausted first 0.9s -> Smiles 1.0–5.0s caught as masked_shift', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          if (tMs < 1000) {
            return FaceRawFrame(
              tMs: tMs,
              cnn: const {'sad': 0.74, 'neutral': 0.16, 'fearful': 0.10},
              ear: 0.21,
              au1BrowInner: 0.48,
              au15Frown: 0.52,
              au43EyeBlink: 0.44,
            );
          }
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.82, 'neutral': 0.14, 'sad': 0.04},
            ear: 0.28,
            au12Smile: 0.60,
            au6Cheek: 0.42,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.shiftDetected, isTrue);
    });

    test('16. Mask collapse: Posed smile 0–1.8s -> drops into Sadness/Fatigue 2.0–5.0s reads Low (masked_shift)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          if (tMs < 1800) {
            return FaceRawFrame(
              tMs: tMs,
              cnn: const {'happy': 0.72, 'neutral': 0.20, 'sad': 0.08},
              ear: 0.27,
              au12Smile: 0.50,
              au6Cheek: 0.28,
            );
          }
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'sad': 0.72, 'neutral': 0.18, 'fearful': 0.10},
            ear: 0.205,
            au1BrowInner: 0.44,
            au15Frown: 0.48,
            au43EyeBlink: 0.46,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('17. Persistent non-Duchenne forced smile while fatigued/tense throughout 5s reads forced_smile (Low)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final slowBlink = (i >= 10 && i <= 14) || (i >= 26 && i <= 29);
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.64, 'neutral': 0.20, 'angry': 0.10, 'sad': 0.06},
            ear: slowBlink ? 0.11 : 0.24,
            au12Smile: 0.56,
            au6Cheek: 0.04, // ZERO Duchenne cheek raise!
            au4BrowDown: 0.36, // brow tense
            au23MouthPress: 0.34,
            au43EyeBlink: slowBlink ? 0.85 : 0.26,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.authenticityStatus, 'forced_smile');
      expect(res.forcedSmileDetected, isTrue);
      expect(res.isHigh, isFalse);
    });

    test('18. Polite mouth-only social smile with alert relaxed eyes reads cautious Neutral (250), NOT Joy 540 or Fatigue', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'happy': 0.52, 'neutral': 0.42, 'sad': 0.03, 'angry': 0.03},
          ear: 0.28, // wide awake alert eyes
          au12Smile: 0.40,
          au6Cheek: 0.04, // polite smile without eye warmth
          au4BrowDown: 0.02, // relaxed brows
          au43EyeBlink: 0.05,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.authenticityStatus, 'forced_smile');
      expect(res.emotionKey, 'Neutral');
      expect(res.score, 250);
    });

    test('19. Volatile multi-switching across all 5 seconds flags volatile_shift with low authenticity', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final sec = tMs ~/ 1000;
          if (sec == 0) {
            return FaceRawFrame(tMs: tMs, cnn: const {'sad': 0.74, 'neutral': 0.20}, au15Frown: 0.50, au1BrowInner: 0.45);
          } else if (sec == 1) {
            return FaceRawFrame(tMs: tMs, cnn: const {'happy': 0.80, 'neutral': 0.14}, au12Smile: 0.60, au6Cheek: 0.42);
          } else if (sec == 2) {
            return FaceRawFrame(tMs: tMs, cnn: const {'angry': 0.76, 'neutral': 0.16}, au4BrowDown: 0.56, au23MouthPress: 0.48);
          } else if (sec == 3) {
            return FaceRawFrame(tMs: tMs, cnn: const {'happy': 0.80, 'neutral': 0.14}, au12Smile: 0.60, au6Cheek: 0.42);
          }
          return FaceRawFrame(tMs: tMs, cnn: const {'neutral': 0.78, 'sad': 0.12});
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.shiftDetected, isTrue);
      expect(res.authenticityScore, lessThanOrEqualTo(62));
    });

    test('20. Genuine soft warm smile across 5s (with 1 normal blink) reads Content (360) & Authentic', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final blink = i == 18 || i == 19;
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.40, 'neutral': 0.50, 'sad': 0.05, 'fearful': 0.05},
            ear: blink ? 0.11 : 0.275,
            au12Smile: 0.34,
            au6Cheek: 0.24, // genuine gentle eye warmth!
            au43EyeBlink: blink ? 0.82 : 0.05,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Content');
      expect(res.score, 360);
      expect(res.isHigh, isTrue);
      expect(res.authenticityStatus, 'authentic');
      expect(res.normalBlinkCount, 1);
    });

    test('21. Genuine active Anger/Frustration across 5s reads Frustration (155)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'angry': 0.72, 'disgusted': 0.12, 'neutral': 0.12, 'sad': 0.04},
          ear: 0.26,
          au4BrowDown: 0.58,
          au23MouthPress: 0.50,
          au9NoseSneer: 0.42,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Frustration');
      expect(res.score, 155);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });

    test('22. Genuine deep Sadness/Grief across 5s reads Grief (75)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'sad': 0.76, 'neutral': 0.14, 'fearful': 0.06, 'angry': 0.04},
          ear: 0.255,
          au1BrowInner: 0.52,
          au15Frown: 0.56,
          au17Chin: 0.42,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Grief');
      expect(res.score, 75);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });
  });

  group('Face AI v7 — 6-AI Multi-Model Genuine vs. Forced Smile Verification', () {
    test('23. Natural Asian/Vietnamese bright smile with low MediaPipe AU6 (0.09) + AU7 (0.15) + HSEmotion Valence reads Joy (540), NOT forced smile', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          final blink = i == 14 || i == 15;
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.88, 'neutral': 0.08, 'surprised': 0.02, 'sad': 0.02},
            aiValence: 0.64,
            aiContempt: 0.02,
            ear: blink ? 0.11 : 0.23,
            au12Smile: 0.64,
            au6Cheek: 0.09, // MediaPipe often under-reports cheekSquint on flatter cheeks!
            au7EyeSquint: 0.15,
            au4BrowDown: 0.04,
            au43EyeBlink: blink ? 0.82 : 0.10,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Joy');
      expect(res.score, 540);
      expect(res.isHigh, isTrue);
      expect(res.authenticityStatus, 'authentic');
      expect(res.forcedSmileDetected, isFalse);
      expect(res.duchennePct, greaterThanOrEqualTo(65));
    });

    test('24. Glasses wearer natural smile (very low MediaPipe AU6=0.04/AU7=0.05) confirmed by 5-AI happy + HSEmotion Valence reads genuine Joy/Content', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'happy': 0.84, 'neutral': 0.12, 'sad': 0.02, 'angry': 0.02},
          aiValence: 0.56,
          aiContempt: 0.01,
          ear: 0.25,
          au12Smile: 0.52,
          au6Cheek: 0.04, // Glasses frame occludes MediaPipe cheekSquint
          au7EyeSquint: 0.05,
          au4BrowDown: 0.03,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isTrue);
      expect(res.emotionKey, anyOf('Joy', 'Content'));
      expect(res.authenticityStatus, 'authentic');
      expect(res.forcedSmileDetected, isFalse);
    });

    test('25. Gentle natural smile (au12=0.34, au6=0.08, au7=0.11, relaxed brows) reads genuine Content (360), NOT forced smile', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'happy': 0.56, 'neutral': 0.38, 'sad': 0.03, 'fearful': 0.03},
          aiValence: 0.38,
          aiContempt: 0.02,
          ear: 0.26,
          au12Smile: 0.34,
          au6Cheek: 0.08,
          au7EyeSquint: 0.11,
          au4BrowDown: 0.04,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Content');
      expect(res.score, 360);
      expect(res.authenticityStatus, 'authentic');
      expect(res.forcedSmileDetected, isFalse);
    });

    test('26. Awkward asymmetric smirk with HSEmotion Contempt (0.34) & negative Valence still caught as forced_smile', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'happy': 0.44, 'neutral': 0.34, 'angry': 0.12, 'disgusted': 0.10},
          aiValence: -0.08,
          aiContempt: 0.34,
          ear: 0.26,
          au12Smile: 0.44,
          smileAsymmetry: 0.46,
          au6Cheek: 0.04,
          au7EyeSquint: 0.03,
          au4BrowDown: 0.24,
        ),
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.authenticityStatus, 'forced_smile');
      expect(res.forcedSmileDetected, isTrue);
      expect(res.emotionKey, isNot('Joy'));
    });

    test('27. Late masking with genuine bright smile at 3.5–5.0s after tired 0–2.5s STILL caught as masked_shift (Low)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) {
          if (tMs < 2500) {
            final slowClose = i >= 3 && i <= 6;
            return FaceRawFrame(
              tMs: tMs,
              cnn: const {'sad': 0.52, 'neutral': 0.32, 'fearful': 0.10, 'happy': 0.06},
              aiValence: -0.45,
              ear: slowClose ? 0.10 : 0.195,
              au43EyeBlink: slowClose ? 0.88 : 0.52,
              headPitchDeg: 22.0,
            );
          }
          return FaceRawFrame(
            tMs: tMs,
            cnn: const {'happy': 0.90, 'neutral': 0.07, 'sad': 0.03},
            aiValence: 0.72,
            ear: 0.27,
            au12Smile: 0.65,
            au6Cheek: 0.16,
            au7EyeSquint: 0.20,
          );
        },
      );

      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.shiftDetected, isTrue);
    });
  });

  group('Face AI v8 — Complete 20 Human Expressions Library (8 AI + 52 FACS + Valence/Arousal)', () {
    test('28. Open laughing joy (AU6+AU12+AU26 + high Arousal) reads Excited (520)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'happy': 0.92, 'surprised': 0.05, 'neutral': 0.03},
          aiValence: 0.80,
          aiArousal: 0.58,
          ear: 0.24,
          mar: 0.34,
          au12Smile: 0.78,
          au6Cheek: 0.38,
          au7EyeSquint: 0.32,
          au26JawOpen: 0.42,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Excited');
      expect(res.score, 520);
      expect(res.authenticityStatus, 'authentic');
    });

    test('29. Deeply serene relaxed face (positive Valence + calm low Arousal, zero tension) reads Peace (600)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.74, 'happy': 0.20, 'sad': 0.03, 'angry': 0.03},
          aiValence: 0.46,
          aiArousal: -0.10,
          ear: 0.27,
          au12Smile: 0.14,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Peace');
      expect(res.score, 600);
      expect(res.authenticityStatus, 'authentic');
    });

    test('30. Delighted Awe / Happily Surprised (AU1+AU2+AU5+AU26 + smile/positive Valence) reads Inspired (450)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'surprised': 0.68, 'happy': 0.24, 'neutral': 0.08},
          aiValence: 0.48,
          aiArousal: 0.45,
          ear: 0.30,
          au1BrowInner: 0.42,
          au2BrowOuter: 0.50,
          au5EyeWide: 0.48,
          au12Smile: 0.26,
          au6Cheek: 0.12,
          au26JawOpen: 0.36,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Inspired');
      expect(res.score, 450);
    });

    test('31. Focused attentive expression (locked gaze, steady eyes, mild brow concentration + positive Arousal) reads Focused (410)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.78, 'happy': 0.08, 'angry': 0.08, 'sad': 0.06},
          aiValence: 0.08,
          aiArousal: 0.28,
          ear: 0.28,
          au4BrowDown: 0.31, // mild active concentration above 0.18 deadzone (adj=0.13)
          gazeAversion: 0.06,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Focused');
      expect(res.score, 410);
    });

    test('32. Confident poised demeanor (chin lifted, calm half-smile) reads Confident (280)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.46, 'happy': 0.44, 'sad': 0.05, 'angry': 0.05},
          aiValence: 0.38,
          ear: 0.27,
          headPitchDeg: -2.0, // chin gently lifted relative to 8 deg laptop baseline
          au12Smile: 0.32,
          au6Cheek: 0.12,
          au7EyeSquint: 0.12,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Confident');
      expect(res.score, 280);
    });

    test('33. Disgust / Aversion (AU9 noseSneer + AU10 upperLip + disgusted CNN) reads Disgust (Frustration 155, 🤢)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'disgusted': 0.74, 'angry': 0.12, 'neutral': 0.10, 'sad': 0.04},
          aiValence: -0.60,
          ear: 0.25,
          au9NoseSneer: 0.62,
          au10UpperLip: 0.56,
          au15Frown: 0.28,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emoji, '🤢');
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });

    test('34. Contempt / Skeptical unilateral smirk (FER+/HSEmotion Contempt + unilateral dimple) reads Skeptical (Pride 175, 😒)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.44, 'angry': 0.18, 'disgusted': 0.14, 'happy': 0.14, 'sad': 0.10},
          aiValence: -0.35,
          aiContempt: 0.54,
          ear: 0.26,
          au12Smile: 0.18,
          au14Dimple: 0.44,
          dimpleAsymmetry: 0.42,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Pride');
      expect(res.emoji, '😒');
      expect(res.isHigh, isFalse);
    });

    test('35. Confused / Puzzled (asymmetric brow + lip pucker + head tilt) reads Confused (115, 😕)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.48, 'fearful': 0.18, 'surprised': 0.16, 'sad': 0.10, 'angry': 0.08},
          aiValence: -0.22,
          ear: 0.27,
          headRollDeg: 12.0,
          au4BrowDown: 0.28,
          browAsymmetry: 0.44,
          au18Pucker: 0.46,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Confused');
      expect(res.score, 115);
      expect(res.isHigh, isFalse);
    });

    test('36. Wide-eyed startled Fear (AU1+AU2+AU5+AU26 + strong fearful CNN) reads Fear (100, 😨)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'fearful': 0.78, 'surprised': 0.14, 'neutral': 0.08},
          aiValence: -0.72,
          aiArousal: 0.65,
          ear: 0.31,
          au1BrowInner: 0.56,
          au2BrowOuter: 0.52,
          au5EyeWide: 0.68,
          au26JawOpen: 0.48,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Fear');
      expect(res.score, 100);
      expect(res.isHigh, isFalse);
    });

    test('37. Bored / Apathetic (low Arousal + negative Valence without sleepy eye droop) reads Bored (65, 😑)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'neutral': 0.58, 'sad': 0.26, 'angry': 0.08, 'fearful': 0.08},
          aiValence: -0.44,
          aiArousal: -0.52,
          ear: 0.26, // wide awake, NOT sleepy!
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Bored');
      expect(res.score, 65);
      expect(res.isHigh, isFalse);
    });

    test('38. Ashamed / Downcast (head pitched down + averted eye gaze + downcast lip) reads Shame (20, 😔)', () {
      final frames = _buildRaw5sStream(
        frameBuilder: (tMs, i) => FaceRawFrame(
          tMs: tMs,
          cnn: const {'sad': 0.46, 'neutral': 0.34, 'fearful': 0.14, 'angry': 0.06},
          aiValence: -0.50,
          ear: 0.255,
          headPitchDeg: 24.0,
          gazeAversion: 0.62,
          au15Frown: 0.36,
        ),
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(frames);
      expect(res.emotionKey, 'Shame');
      expect(res.score, 20);
      expect(res.isHigh, isFalse);
    });
  });
}
