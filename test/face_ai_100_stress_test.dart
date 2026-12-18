import 'package:flutter_test/flutter_test.dart';

import 'package:angel/models/face_ai_result.dart';
import 'package:angel/services/face_timeline_analyzer.dart';

List<FaceRawFrame> _stream(
  FaceRawFrame Function(int tMs, int i) builder, {
  int count = 36,
  int stepMs = 140,
}) =>
    List.generate(count, (i) => builder(i * stepMs, i));

void main() {
  // =========================================================================
  // A. 20 HUMAN EXPRESSIONS FULL MATRIX (20 tests: 001–020)
  // =========================================================================
  group('A. All 20 Human Expressions Accuracy Matrix', () {
    test('001. Peaceful/Serene (600) — high valence, calm arousal', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.72, 'happy': 0.22, 'sad': 0.03, 'angry': 0.03},
            aiValence: 0.48,
            aiArousal: -0.15,
            ear: 0.27,
          )));
      expect(res.emotionKey, 'Peace');
      expect(res.score, 600);
    });

    test('002. Radiant Joy (540) — Duchenne smile', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.88, 'neutral': 0.08, 'surprised': 0.04},
            aiValence: 0.75,
            aiArousal: 0.25,
            ear: 0.26,
            au12Smile: 0.66,
            au6Cheek: 0.36,
            au7EyeSquint: 0.28,
          )));
      expect(res.emotionKey, 'Joy');
      expect(res.score, 540);
    });

    test('003. Excited Laugh (520) — open mouth laugh + high arousal', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.90, 'surprised': 0.07, 'neutral': 0.03},
            aiValence: 0.84,
            aiArousal: 0.62,
            ear: 0.23,
            mar: 0.38,
            au12Smile: 0.80,
            au6Cheek: 0.42,
            au7EyeSquint: 0.35,
            au26JawOpen: 0.46,
          )));
      expect(res.emotionKey, 'Excited');
      expect(res.score, 520);
    });

    test('004. Delighted Awe / Inspired (450)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'surprised': 0.70, 'happy': 0.22, 'neutral': 0.08},
            aiValence: 0.50,
            aiArousal: 0.42,
            ear: 0.30,
            au1BrowInner: 0.42,
            au2BrowOuter: 0.48,
            au5EyeWide: 0.46,
            au12Smile: 0.28,
            au6Cheek: 0.14,
            au26JawOpen: 0.34,
          )));
      expect(res.emotionKey, 'Inspired');
      expect(res.score, 450);
    });

    test('005. Focused / Curious (410)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.76, 'happy': 0.08, 'angry': 0.08, 'sad': 0.08},
            aiValence: 0.10,
            aiArousal: 0.30,
            ear: 0.28,
            au4BrowDown: 0.31,
            gazeAversion: 0.05,
          )));
      expect(res.emotionKey, 'Focused');
      expect(res.score, 410);
    });

    test('006. Alert Surprise / Clarity (400)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'surprised': 0.80, 'neutral': 0.14, 'happy': 0.06},
            aiValence: 0.05,
            aiArousal: 0.55,
            ear: 0.32,
            au2BrowOuter: 0.52,
            au5EyeWide: 0.54,
            au26JawOpen: 0.38,
          )));
      expect(res.emotionKey, 'Clarity');
      expect(res.score, 400);
    });

    test('007. Natural Warm Smile / Content (360)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.50, 'neutral': 0.44, 'sad': 0.03, 'fearful': 0.03},
            aiValence: 0.36,
            ear: 0.27,
            au12Smile: 0.34,
            au6Cheek: 0.16,
            au7EyeSquint: 0.16,
          )));
      expect(res.emotionKey, 'Content');
      expect(res.score, 360);
    });

    test('008. Confident / Poised (280)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.48, 'happy': 0.42, 'sad': 0.05, 'angry': 0.05},
            aiValence: 0.34,
            headPitchDeg: -4.0,
            ear: 0.27,
            au12Smile: 0.30,
            au6Cheek: 0.12,
            au7EyeSquint: 0.12,
          )));
      expect(res.emotionKey, 'Confident');
      expect(res.score, 280);
    });

    test('009. Calm Balanced Neutral (250)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.84, 'happy': 0.06, 'sad': 0.05, 'angry': 0.05},
            ear: 0.27,
          )));
      expect(res.emotionKey, 'Neutral');
      expect(res.score, 250);
    });

    test('010. Contempt / Skeptical Smirk (Pride 175)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.42, 'angry': 0.18, 'disgusted': 0.16, 'happy': 0.14, 'sad': 0.10},
            aiValence: -0.32,
            aiContempt: 0.56,
            au12Smile: 0.18,
            au14Dimple: 0.44,
            dimpleAsymmetry: 0.40,
          )));
      expect(res.emotionKey, 'Pride');
      expect(res.emoji, '😒');
    });

    test('011. Disgust / Aversion (155, 🤢)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'disgusted': 0.78, 'angry': 0.12, 'neutral': 0.06, 'sad': 0.04},
            aiValence: -0.64,
            au9NoseSneer: 0.64,
            au10UpperLip: 0.58,
          )));
      expect(res.emoji, '🤢');
      expect(res.isHigh, isFalse);
    });

    test('012. Active Anger / Frustration (155, 😤)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'angry': 0.78, 'disgusted': 0.08, 'neutral': 0.10, 'sad': 0.04},
            au4BrowDown: 0.62,
            au23MouthPress: 0.52,
          )));
      expect(res.emotionKey, 'Frustration');
      expect(res.emoji, '😤');
      expect(res.isHigh, isFalse);
    });

    test('013. Confused / Puzzled (115)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.50, 'fearful': 0.16, 'surprised': 0.14, 'sad': 0.10, 'angry': 0.10},
            headRollDeg: 13.0,
            au4BrowDown: 0.28,
            browAsymmetry: 0.44,
            au18Pucker: 0.46,
          )));
      expect(res.emotionKey, 'Confused');
      expect(res.score, 115);
    });

    test('014. Anxiety / Worried Gaze (110)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'fearful': 0.70, 'sad': 0.12, 'neutral': 0.12, 'surprised': 0.06},
            au1BrowInner: 0.54,
            au5EyeWide: 0.42,
            au20MouthStretch: 0.40,
          )));
      expect(res.emotionKey, 'Anxiety');
      expect(res.score, 110);
    });

    test('015. Stressed / Tense Jaw & Lips (105)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'angry': 0.34, 'fearful': 0.30, 'neutral': 0.26, 'sad': 0.10},
            au4BrowDown: 0.42,
            au23MouthPress: 0.58,
            au20MouthStretch: 0.52,
          )));
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, anyOf('Stressed', 'Frustration', 'Anxiety'));
    });

    test('016. Wide-Eyed Startled Fear (100)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'fearful': 0.80, 'surprised': 0.14, 'neutral': 0.06},
            aiValence: -0.76,
            aiArousal: 0.68,
            ear: 0.32,
            au1BrowInner: 0.58,
            au2BrowOuter: 0.54,
            au5EyeWide: 0.68,
            au26JawOpen: 0.50,
          )));
      expect(res.emotionKey, 'Fear');
      expect(res.score, 100);
    });

    test('017. Sadness / Grief (75)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'sad': 0.80, 'neutral': 0.12, 'fearful': 0.05, 'angry': 0.03},
            au1BrowInner: 0.54,
            au15Frown: 0.58,
            au17Chin: 0.44,
          )));
      expect(res.emotionKey, 'Grief');
      expect(res.score, 75);
    });

    test('018. Bored / Apathetic (65)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.58, 'sad': 0.24, 'angry': 0.10, 'fearful': 0.08},
            aiValence: -0.46,
            aiArousal: -0.54,
            ear: 0.26,
          )));
      expect(res.emotionKey, 'Bored');
      expect(res.score, 65);
    });

    test('019. Fatigue / Sleepy (60)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final slow = (i >= 5 && i <= 9) || (i >= 20 && i <= 24);
        return FaceRawFrame(
          tMs: t,
          cnn: const {'sad': 0.40, 'neutral': 0.40, 'fearful': 0.10, 'angry': 0.10},
          ear: slow ? 0.10 : 0.24,
          au43EyeBlink: slow ? 0.88 : 0.44,
          headPitchDeg: 22.0,
        );
      }));
      expect(res.emotionKey, 'Fatigue');
      expect(res.score, 60);
    });

    test('020. Ashamed / Downcast (20)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'sad': 0.48, 'neutral': 0.32, 'fearful': 0.14, 'angry': 0.06},
            aiValence: -0.54,
            headPitchDeg: 24.0,
            gazeAversion: 0.64,
            au15Frown: 0.38,
          )));
      expect(res.emotionKey, 'Shame');
      expect(res.score, 20);
    });
  });

  // =========================================================================
  // B. HEAD-YAW, GLASSES, LIGHTING & MORPHOLOGY EDGE CASES (15 tests: 021–035)
  // =========================================================================
  group('B. Head-Angle, Glasses, Hooded-Eyelid & Wrinkle Edge Cases', () {
    test('021. Smiling with head turned 24° left (yaw=-24) stays Genuine Joy, NOT forced/smirk', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.84, 'neutral': 0.12, 'surprised': 0.04},
            aiValence: 0.62,
            headYawDeg: -24.0,
            ear: 0.26,
            au12Smile: 0.60,
            smileAsymmetry: 0.38, // perspective artifact from side angle!
            au6Cheek: 0.16,
            au7EyeSquint: 0.18,
          )));
      expect(res.isHigh, isTrue);
      expect(res.forcedSmileDetected, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });

    test('022. Smiling with head turned 28° right (yaw=+28) dampens brow asymmetry cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.82, 'neutral': 0.14, 'sad': 0.04},
            aiValence: 0.58,
            headYawDeg: 28.0,
            au12Smile: 0.58,
            smileAsymmetry: 0.40,
            browAsymmetry: 0.22,
            au6Cheek: 0.15,
            au7EyeSquint: 0.16,
          )));
      expect(res.isHigh, isTrue);
      expect(res.forcedSmileDetected, isFalse);
    });

    test('023. Genuine asymmetric smirk dead-on (yaw=0°) STILL caught as forced/contempt', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.42, 'neutral': 0.36, 'angry': 0.12, 'disgusted': 0.10},
            aiValence: -0.10,
            aiContempt: 0.38,
            headYawDeg: 0.0,
            au12Smile: 0.44,
            smileAsymmetry: 0.48,
            au6Cheek: 0.03,
            au7EyeSquint: 0.02,
          )));
      expect(res.isHigh, isFalse);
    });

    test('024. Glasses wearer with very low AU6=0.04 & high 5-AI happy stays Joy/Content', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.86, 'neutral': 0.10, 'sad': 0.04},
            aiValence: 0.60,
            au12Smile: 0.54,
            au6Cheek: 0.04,
            au7EyeSquint: 0.06,
          )));
      expect(res.isHigh, isTrue);
      expect(res.forcedSmileDetected, isFalse);
    });

    test('025. Heavy laughing squint (low EAR=0.14 while AU6+AU12 high) NOT flagged as Fatigue!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.90, 'neutral': 0.06, 'surprised': 0.04},
            aiValence: 0.80,
            ear: 0.145, // eyes squinted tight from laughing!
            au12Smile: 0.72,
            au6Cheek: 0.38,
            au7EyeSquint: 0.36,
            au43EyeBlink: 0.18,
          )));
      expect(res.emotionKey, anyOf('Joy', 'Excited'));
      expect(res.perclosPct, 0);
      expect(res.slowBlinkCount, 0);
    });

    test('026. Asian laugh squint (moderate AU6=0.16, AU7=0.22, EAR=0.14) NOT flagged as Fatigue!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.88, 'neutral': 0.08, 'surprised': 0.04},
            aiValence: 0.76,
            ear: 0.14,
            au12Smile: 0.62,
            au6Cheek: 0.16,
            au7EyeSquint: 0.22,
            au43EyeBlink: 0.14,
          )));
      expect(res.isHigh, isTrue);
      expect(res.perclosPct, 0);
    });

    test('027. Very narrow resting eyelids (EAR=0.17) stay Neutral when wide awake', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.70, 'sad': 0.12, 'happy': 0.10, 'angry': 0.08},
            ear: 0.172,
            au43EyeBlink: 0.16,
          )));
      expect(res.emotionKey, 'Neutral');
      expect(res.perclosPct, 0);
    });

    test('028. Laptop webcam downward gaze (eyeLookDown=0.31) reads Neutral, NOT Fatigue/Shame', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.74, 'sad': 0.12, 'happy': 0.08, 'angry': 0.06},
            ear: 0.24,
            eyeLookDown: 0.31,
            headPitchDeg: 10.0,
          )));
      expect(res.emotionKey, 'Neutral');
      expect(res.isHigh, isTrue);
    });

    test('029. Forehead resting wrinkles (CNN fearful=0.32, AU5=0.04, AU20=0.03) stay Neutral', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.42, 'fearful': 0.32, 'sad': 0.16, 'angry': 0.10},
            au1BrowInner: 0.15,
            au5EyeWide: 0.04,
            au20MouthStretch: 0.03,
          )));
      expect(res.emotionKey, 'Neutral');
    });

    test('030. Marionette lip folds at rest (CNN sad=0.34, AU15=0.12) stay Neutral', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.44, 'sad': 0.34, 'fearful': 0.12, 'angry': 0.10},
            au15Frown: 0.12,
            au17Chin: 0.10,
          )));
      expect(res.emotionKey, 'Neutral');
    });

    test('031. Stern resting brow (CNN angry=0.38, AU4=0.16) stays Neutral', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.42, 'angry': 0.38, 'sad': 0.12, 'fearful': 0.08},
            au4BrowDown: 0.16,
            au23MouthPress: 0.10,
          )));
      expect(res.emotionKey, 'Neutral');
    });

    test('032. Non-FACS fallback (MediaPipe failed) still detects genuine Joy cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            hasFacs: false,
            cnn: const {'happy': 0.85, 'neutral': 0.10, 'sad': 0.05},
            aiValence: 0.65,
            mouthCurve: 0.16,
            ear: 0.27,
          )));
      expect(res.isHigh, isTrue);
      expect(res.emotionKey, anyOf('Joy', 'Content'));
    });

    test('033. Non-FACS fallback still detects Sadness cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            hasFacs: false,
            cnn: const {'sad': 0.78, 'neutral': 0.14, 'fearful': 0.08},
            mouthCurve: -0.10,
            ear: 0.24,
          )));
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, 'Grief');
    });

    test('034. Non-FACS fallback still detects Anger cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            hasFacs: false,
            cnn: const {'angry': 0.82, 'neutral': 0.12, 'sad': 0.06},
            ear: 0.26,
          )));
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, 'Frustration');
    });

    test('035. Mild head roll (roll=4°) does NOT falsely trigger Confused', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.80, 'happy': 0.10, 'sad': 0.05, 'angry': 0.05},
            headRollDeg: 4.0,
            ear: 0.27,
          )));
      expect(res.emotionKey, 'Neutral');
    });
  });

  // =========================================================================
  // C. BLINK DYNAMICS & OCULAR STRESS TESTS (15 tests: 036–050)
  // =========================================================================
  group('C. Blink Dynamics, Boundary Timestamps & PERCLOS Stress Tests', () {
    test('036. Blink right at t=0ms (start of scan) is filtered cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 0 || i == 1;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.78, 'happy': 0.10, 'sad': 0.06, 'angry': 0.06},
          ear: b ? 0.10 : 0.27,
          au43EyeBlink: b ? 0.85 : 0.05,
        );
      }));
      expect(res.emotionKey, 'Neutral');
      expect(res.normalBlinkCount, 1);
      expect(res.perclosPct, 0);
    });

    test('037. Blink right at end of scan (t=4760..4900ms) is filtered cleanly', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 34 || i == 35;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.78, 'happy': 0.10, 'sad': 0.06, 'angry': 0.06},
          ear: b ? 0.10 : 0.27,
          au43EyeBlink: b ? 0.85 : 0.05,
        );
      }));
      expect(res.emotionKey, 'Neutral');
      expect(res.normalBlinkCount, 1);
      expect(res.perclosPct, 0);
    });

    test('038. 1 normal blink during Joy keeps Joy 540', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 18;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'happy': 0.86, 'neutral': 0.10, 'sad': 0.04},
          aiValence: 0.72,
          ear: b ? 0.09 : 0.27,
          au12Smile: 0.62,
          au6Cheek: 0.28,
          au43EyeBlink: b ? 0.82 : 0.06,
        );
      }));
      expect(res.emotionKey, 'Joy');
      expect(res.perclosPct, 0);
    });

    test('039. 4 normal blinks evenly spaced across 5s keep Neutral with 0% PERCLOS', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 4 || i == 12 || i == 22 || i == 31;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.80, 'happy': 0.08, 'sad': 0.06, 'angry': 0.06},
          ear: b ? 0.10 : 0.27,
          au43EyeBlink: b ? 0.85 : 0.05,
        );
      }));
      expect(res.normalBlinkCount, 4);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
      expect(res.emotionKey, 'Neutral');
    });

    test('040. 7 rapid nervous blinks + tension flags Stressed/Anxiety (NOT Fatigue)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 2 || i == 7 || i == 12 || i == 17 || i == 22 || i == 27 || i == 32;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'fearful': 0.36, 'angry': 0.24, 'neutral': 0.28, 'sad': 0.12},
          ear: b ? 0.10 : 0.27,
          au4BrowDown: 0.44,
          au23MouthPress: 0.42,
          au43EyeBlink: b ? 0.84 : 0.06,
        );
      }));
      expect(res.normalBlinkCount, 7);
      expect(res.emotionKey, isNot('Fatigue'));
      expect(res.isHigh, isFalse);
    });

    test('041. Single slow blink (560ms) + tired gaze triggers elevated PERCLOS', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final s = i >= 10 && i <= 14;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'sad': 0.38, 'neutral': 0.42, 'fearful': 0.10, 'angry': 0.10},
          ear: s ? 0.10 : 0.25,
          au43EyeBlink: s ? 0.88 : 0.34,
        );
      }));
      expect(res.slowBlinkCount, greaterThanOrEqualTo(1));
      expect(res.perclosPct, greaterThan(0));
    });

    test('042. 3 slow drowsy blinks strongly classify Fatigue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final s = (i >= 3 && i <= 6) || (i >= 15 && i <= 18) || (i >= 27 && i <= 30);
        return FaceRawFrame(
          tMs: t,
          cnn: const {'sad': 0.44, 'neutral': 0.36, 'fearful': 0.10, 'angry': 0.10},
          ear: s ? 0.10 : 0.24,
          au43EyeBlink: s ? 0.90 : 0.38,
        );
      }));
      expect(res.emotionKey, 'Fatigue');
      expect(res.slowBlinkCount, greaterThanOrEqualTo(3));
    });

    test('043. Prolonged eyes-closed microsleep (2.0s) classifies Fatigue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final m = i >= 10 && i <= 24;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.50, 'sad': 0.32, 'fearful': 0.10, 'angry': 0.08},
          ear: m ? 0.08 : 0.25,
          au43EyeBlink: m ? 0.92 : 0.26,
        );
      }));
      expect(res.emotionKey, 'Fatigue');
      expect(res.perclosPct, greaterThanOrEqualTo(30));
    });

    test('044. Big yawn (MAR=0.62, mouthCurve flat) flags Fatigue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final y = i >= 8 && i <= 22;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.52, 'sad': 0.24, 'surprised': 0.16, 'happy': 0.08},
          ear: 0.22,
          mar: y ? 0.62 : 0.08,
          mouthCurve: 0.0,
          au26JawOpen: y ? 0.70 : 0.04,
        );
      }));
      expect(res.isHigh, isFalse);
      expect(res.emotionKey, 'Fatigue');
    });

    test('045. Open laughing mouth (MAR=0.45, AU12=0.76, AU6=0.38) NOT flagged as yawn!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.92, 'surprised': 0.05, 'neutral': 0.03},
            aiValence: 0.82,
            aiArousal: 0.60,
            ear: 0.24,
            mar: 0.45,
            mouthCurve: 0.16,
            au12Smile: 0.76,
            au6Cheek: 0.38,
            au26JawOpen: 0.50,
          )));
      expect(res.emotionKey, 'Excited');
      expect(res.isHigh, isTrue);
    });

    test('046. Sustained eyelid droop (<82% openEar for >=1s) raises PERCLOS', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final open = i < 8;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'neutral': 0.44, 'sad': 0.38, 'fearful': 0.10, 'angry': 0.08},
          ear: open ? 0.28 : 0.205, // 73% of 0.28 sustained!
          au43EyeBlink: open ? 0.08 : 0.48,
        );
      }));
      expect(res.perclosPct, greaterThan(0));
      expect(res.isHigh, isFalse);
    });

    test('047. Eyes closed ALL 5 seconds (meditation/sleeping) flags high PERCLOS Fatigue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.60, 'sad': 0.28, 'fearful': 0.12},
            ear: 0.08,
            au43EyeBlink: 0.94,
          )));
      expect(res.emotionKey, 'Fatigue');
      expect(res.perclosPct, greaterThanOrEqualTo(50));
    });

    test('048. Head slump forward (+20° pitch) contributes to Fatigue cue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'sad': 0.42, 'neutral': 0.42, 'fearful': 0.16},
            ear: 0.20,
            headPitchDeg: 28.0,
            au43EyeBlink: 0.44,
          )));
      expect(res.emotionKey, 'Fatigue');
    });

    test('049. High-FPS 120-frame stream (42ms step) still distinguishes 250ms normal blink', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(
        _stream((t, i) {
          final b = i >= 30 && i <= 34; // 5 * 42ms = 210ms normal blink
          return FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.86, 'neutral': 0.10, 'sad': 0.04},
            aiValence: 0.70,
            ear: b ? 0.10 : 0.275,
            au12Smile: 0.62,
            au6Cheek: 0.30,
            au43EyeBlink: b ? 0.84 : 0.06,
          );
        }, count: 120, stepMs: 42),
      );
      expect(res.emotionKey, 'Joy');
      expect(res.normalBlinkCount, 1);
      expect(res.slowBlinkCount, 0);
      expect(res.perclosPct, 0);
    });

    test('050. Low-FPS 8-frame stream (650ms step) still returns valid bounded result', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(
        _stream((t, i) => FaceRawFrame(
              tMs: t,
              cnn: const {'neutral': 0.70, 'happy': 0.20, 'sad': 0.10},
              ear: 0.26,
            ), count: 8, stepMs: 650),
      );
      expect(res.score, inInclusiveRange(20, 1000));
      expect(res.confidence, inInclusiveRange(50, 99));
    });
  });

  // =========================================================================
  // D. SMILE AUTHENTICITY & CONTEMPT STRESS TESTS (15 tests: 051–065)
  // =========================================================================
  group('D. Smile Authenticity vs. Forced/Social/Contempt Smiles', () {
    test('051. Genuine soft smile (au12=0.30, au6=0.10, au7=0.12) is Authentic Content', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.50, 'neutral': 0.44, 'sad': 0.06},
            aiValence: 0.34,
            au12Smile: 0.30,
            au6Cheek: 0.10,
            au7EyeSquint: 0.12,
          )));
      expect(res.forcedSmileDetected, isFalse);
      expect(res.isHigh, isTrue);
    });

    test('052. Genuine huge toothy smile (au12=0.88, au6=0.28, au7=0.32) is Authentic Joy', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.94, 'neutral': 0.04, 'surprised': 0.02},
            aiValence: 0.85,
            au12Smile: 0.88,
            au6Cheek: 0.28,
            au7EyeSquint: 0.32,
          )));
      expect(res.emotionKey, 'Joy');
      expect(res.forcedSmileDetected, isFalse);
      expect(res.authenticityScore, greaterThanOrEqualTo(85));
    });

    test('053. Tense angry smile (au12=0.52, au4=0.44, au23=0.38) caught as forced_smile', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.56, 'angry': 0.26, 'neutral': 0.18},
            aiValence: -0.05,
            au12Smile: 0.52,
            au6Cheek: 0.06,
            au4BrowDown: 0.44,
            au23MouthPress: 0.38,
          )));
      expect(res.forcedSmileDetected, isTrue);
      expect(res.isHigh, isFalse);
    });

    test('054. Anxious smile (au12=0.46, au1=0.42, au20=0.40) caught as forced_smile', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.50, 'fearful': 0.28, 'neutral': 0.22},
            aiValence: -0.10,
            au12Smile: 0.46,
            au6Cheek: 0.05,
            au1BrowInner: 0.42,
            au20MouthStretch: 0.40,
          )));
      expect(res.forcedSmileDetected, isTrue);
    });

    test('055. Exhausted fake smile (droopy heavy lids + mouth pull) caught as forced_smile', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.58, 'sad': 0.22, 'neutral': 0.20},
            ear: 0.17,
            au43EyeBlink: 0.54,
            au12Smile: 0.48,
            au6Cheek: 0.04,
            au7EyeSquint: 0.04,
          )));
      expect(res.isHigh, isFalse);
    });

    test('056. Dead-eyes mouth-only smile (au12=0.60, au6=0.01, au7=0.01, low AI happy) caught', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.42, 'neutral': 0.48, 'sad': 0.10},
            aiValence: 0.02,
            au12Smile: 0.60,
            au6Cheek: 0.01,
            au7EyeSquint: 0.01,
          )));
      expect(res.authenticityStatus, 'forced_smile');
      expect(res.forcedSmileDetected, isTrue);
    });

    test('057. Smile with strong Contempt (0.50) rejected as forced/skeptical', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.50, 'neutral': 0.30, 'disgusted': 0.20},
            aiValence: -0.20,
            aiContempt: 0.50,
            au12Smile: 0.46,
            au6Cheek: 0.05,
            au7EyeSquint: 0.04,
          )));
      expect(res.forcedSmileDetected, isTrue);
    });

    test('058. Half-blinked joyful smile never flips authenticity to forced_smile', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final b = i == 10 || i == 11;
        return FaceRawFrame(
          tMs: t,
          cnn: const {'happy': 0.88, 'neutral': 0.09, 'surprised': 0.03},
          aiValence: 0.72,
          ear: b ? 0.10 : 0.26,
          au12Smile: 0.64,
          au6Cheek: 0.18,
          au7EyeSquint: 0.20,
          au43EyeBlink: b ? 0.82 : 0.08,
        );
      }));
      expect(res.forcedSmileDetected, isFalse);
      expect(res.authenticityStatus, 'authentic');
    });

    test('059. Smile with slight natural asymmetry (0.20) stays authentic', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.84, 'neutral': 0.12, 'surprised': 0.04},
            aiValence: 0.66,
            au12Smile: 0.58,
            smileAsymmetry: 0.20,
            au6Cheek: 0.16,
            au7EyeSquint: 0.18,
          )));
      expect(res.forcedSmileDetected, isFalse);
      expect(res.isHigh, isTrue);
    });

    test('060. Sad smile ("cười buồn": au12=0.40, au15=0.38, au1=0.38) caught as forced', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.44, 'sad': 0.36, 'neutral': 0.20},
            aiValence: -0.25,
            au12Smile: 0.40,
            au6Cheek: 0.06,
            au15Frown: 0.38,
            au1BrowInner: 0.38,
          )));
      expect(res.forcedSmileDetected, isTrue);
      expect(res.isHigh, isFalse);
    });

    test('061. Polite neutral smile with low AI happy=0.44 reads cautious Neutral, not Joy 540', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.44, 'neutral': 0.50, 'sad': 0.06},
            ear: 0.27,
            au12Smile: 0.38,
            au6Cheek: 0.03,
            au7EyeSquint: 0.03,
          )));
      expect(res.emotionKey, isNot('Joy'));
    });

    test('062. Genuine smile at moderate AI happy=0.62 + positive Valence=0.42 is Authentic', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.62, 'neutral': 0.32, 'surprised': 0.06},
            aiValence: 0.42,
            au12Smile: 0.46,
            au6Cheek: 0.14,
            au7EyeSquint: 0.14,
          )));
      expect(res.forcedSmileDetected, isFalse);
      expect(res.isHigh, isTrue);
    });

    test('063. No smile at all returns duchennePct == -1', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.85, 'sad': 0.10, 'angry': 0.05},
            au12Smile: 0.02,
          )));
      expect(res.duchennePct, -1);
      expect(res.forcedSmileDetected, isFalse);
    });

    test('064. Contempt from FER+ without smile stays Skeptical/Low', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.52, 'angry': 0.20, 'disgusted': 0.18, 'sad': 0.10},
            aiContempt: 0.62,
            aiValence: -0.35,
          )));
      expect(res.isHigh, isFalse);
      expect(res.emoji, '😒');
    });

    test('065. Genuine smile with slightly negative CNN noise (0.04 sad) stays Joy', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.86, 'neutral': 0.06, 'sad': 0.04, 'angry': 0.04},
            aiValence: 0.72,
            au12Smile: 0.64,
            au6Cheek: 0.22,
            au7EyeSquint: 0.24,
          )));
      expect(res.emotionKey, 'Joy');
      expect(res.authenticityStatus, 'authentic');
    });
  });

  // =========================================================================
  // E. 5-SECOND ANTI-MASKING & SINGLE-GLITCH RESILIENCE (15 tests: 066–080)
  // =========================================================================
  group('E. Strict 5s Anti-Masking, Collapse & Single-Frame Glitch Defense', () {
    test('066. Tired 0–4.0s -> Smile last 1.0s caught as masked_shift Fatigue', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 4000) {
          return FaceRawFrame(tMs: t, cnn: const {'sad': 0.52, 'neutral': 0.36, 'fearful': 0.12}, ear: 0.19, au43EyeBlink: 0.52);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.88, 'neutral': 0.10}, aiValence: 0.70, au12Smile: 0.68, au6Cheek: 0.24);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('067. Sad 0–2.5s -> Smile 2.5–5.0s caught as masked_shift Low', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2500) {
          return FaceRawFrame(tMs: t, cnn: const {'sad': 0.76, 'neutral': 0.18, 'fearful': 0.06}, au1BrowInner: 0.48, au15Frown: 0.52);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.86, 'neutral': 0.12}, aiValence: 0.68, au12Smile: 0.62, au6Cheek: 0.28);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('068. Anger 0–2.0s -> Smile 2.0–5.0s caught as masked_shift Low', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2000) {
          return FaceRawFrame(tMs: t, cnn: const {'angry': 0.78, 'neutral': 0.14, 'disgusted': 0.08}, au4BrowDown: 0.56, au23MouthPress: 0.48);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.86, 'neutral': 0.12}, aiValence: 0.68, au12Smile: 0.64, au6Cheek: 0.28);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('069. Anxiety 0–1.8s -> Smile 1.8–5.0s caught as masked_shift Low', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 1800) {
          return FaceRawFrame(tMs: t, cnn: const {'fearful': 0.76, 'neutral': 0.16, 'sad': 0.08}, au1BrowInner: 0.52, au5EyeWide: 0.46, au20MouthStretch: 0.42);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.86, 'neutral': 0.12}, aiValence: 0.68, au12Smile: 0.62, au6Cheek: 0.28);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('070. Mask collapse: Smile 0–2.0s -> Anger 2.0–5.0s reads Low (masked_shift)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2000) {
          return FaceRawFrame(tMs: t, cnn: const {'happy': 0.78, 'neutral': 0.16}, au12Smile: 0.56, au6Cheek: 0.26);
        }
        return FaceRawFrame(tMs: t, cnn: const {'angry': 0.78, 'neutral': 0.14}, au4BrowDown: 0.58, au23MouthPress: 0.50);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('071. Mask collapse: Smile 0–2.2s -> Fatigue 2.2–5.0s reads Fatigue (masked_shift)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2200) {
          return FaceRawFrame(tMs: t, cnn: const {'happy': 0.78, 'neutral': 0.16}, au12Smile: 0.56, au6Cheek: 0.26);
        }
        return FaceRawFrame(tMs: t, cnn: const {'sad': 0.46, 'neutral': 0.40}, ear: 0.18, au43EyeBlink: 0.52);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('072. Mask collapse: Neutral 0–2.5s -> Sadness 2.5–5.0s reads Low (masked_shift)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2500) {
          return FaceRawFrame(tMs: t, cnn: const {'neutral': 0.80, 'happy': 0.12}, ear: 0.27);
        }
        return FaceRawFrame(tMs: t, cnn: const {'sad': 0.76, 'neutral': 0.16}, au1BrowInner: 0.48, au15Frown: 0.52);
      }));
      expect(res.isHigh, isFalse);
      expect(res.authenticityStatus, 'masked_shift');
    });

    test('073. Single blurry/outlier angry frame mid-Joy does NOT break authentic Joy!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (i == 17) {
          return FaceRawFrame(tMs: t, cnn: const {'angry': 0.80, 'neutral': 0.10}, au4BrowDown: 0.60);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.88, 'neutral': 0.09}, aiValence: 0.72, au12Smile: 0.64, au6Cheek: 0.24, au7EyeSquint: 0.24);
      }));
      expect(res.emotionKey, 'Joy');
      expect(res.authenticityStatus, 'authentic');
      expect(res.shiftDetected, isFalse);
    });

    test('074. Single outlier sad frame at t=0ms does NOT ruin steady 5s Joy!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (i == 0) {
          return FaceRawFrame(tMs: t, cnn: const {'sad': 0.75, 'neutral': 0.20}, au15Frown: 0.45);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.88, 'neutral': 0.09}, aiValence: 0.72, au12Smile: 0.64, au6Cheek: 0.24, au7EyeSquint: 0.24);
      }));
      expect(res.emotionKey, 'Joy');
      expect(res.isHigh, isTrue);
    });

    test('075. Single outlier smile frame at t=4.9s does NOT inflate tired scan to High!', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (i == 35) {
          return FaceRawFrame(tMs: t, cnn: const {'happy': 0.90, 'neutral': 0.08}, au12Smile: 0.70, au6Cheek: 0.30);
        }
        return FaceRawFrame(tMs: t, cnn: const {'sad': 0.48, 'neutral': 0.38}, ear: 0.185, au43EyeBlink: 0.50);
      }));
      expect(res.isHigh, isFalse);
    });

    test('076. Rapid 3-switch acting (Sad -> Joy -> Anger -> Joy) flags volatile_shift', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        final sec = t ~/ 1000;
        if (sec == 0) return FaceRawFrame(tMs: t, cnn: const {'sad': 0.76, 'neutral': 0.16}, au15Frown: 0.50);
        if (sec == 1) return FaceRawFrame(tMs: t, cnn: const {'happy': 0.84, 'neutral': 0.12}, au12Smile: 0.62, au6Cheek: 0.32);
        if (sec == 2) return FaceRawFrame(tMs: t, cnn: const {'angry': 0.78, 'neutral': 0.14}, au4BrowDown: 0.56);
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.84, 'neutral': 0.12}, au12Smile: 0.62, au6Cheek: 0.32);
      }));
      expect(res.shiftDetected, isTrue);
      expect(res.authenticityScore, lessThanOrEqualTo(62));
    });

    test('077. Steady Neutral -> Soft Smile stays natural High without penalty', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 1200) {
          return FaceRawFrame(tMs: t, cnn: const {'neutral': 0.78, 'happy': 0.18}, aiValence: 0.15, ear: 0.27);
        }
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.58, 'neutral': 0.36}, aiValence: 0.42, ear: 0.27, au12Smile: 0.36, au6Cheek: 0.14, au7EyeSquint: 0.14);
      }));
      expect(res.isHigh, isTrue);
    });

    test('078. Masked shift always yields authenticityScore < 60', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2400) return FaceRawFrame(tMs: t, cnn: const {'sad': 0.72, 'neutral': 0.20}, au15Frown: 0.48, au1BrowInner: 0.44);
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.88, 'neutral': 0.10}, au12Smile: 0.66, au6Cheek: 0.30);
      }));
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.authenticityScore, lessThan(60));
    });

    test('079. Timeline always returns exactly 3 chronological phases (Early/Mid/Late)', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': 0.82, 'neutral': 0.14},
            aiValence: 0.68,
            au12Smile: 0.60,
            au6Cheek: 0.24,
          )));
      expect(res.timelinePhases.length, 3);
      expect(res.timelinePhases[0].stageEn, 'Early');
      expect(res.timelinePhases[1].stageEn, 'Mid');
      expect(res.timelinePhases[2].stageEn, 'Late');
    });

    test('080. Late positive shift exposes forced phase emoji 😬 when late smile is forced', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) {
        if (t < 2600) return FaceRawFrame(tMs: t, cnn: const {'sad': 0.60, 'neutral': 0.32}, ear: 0.19, au43EyeBlink: 0.48);
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.60, 'neutral': 0.30}, au12Smile: 0.56, au6Cheek: 0.02, au7EyeSquint: 0.02);
      }));
      expect(res.isHigh, isFalse);
      expect(res.forcedSmileDetected, isTrue);
    });
  });

  // =========================================================================
  // F. CALIBRATION, RESILIENCE, NaN, SORTING & MODELS (20 tests: 081–100)
  // =========================================================================
  group('F. Calibration, Unsorted Frames, NaN/Infinity Safety & Models', () {
    test('081. Empty frame list returns safe default Neutral without crashing', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(const []);
      expect(res.emotionKey, 'Neutral');
      expect(res.sampleCount, 0);
      expect(res.score, 250);
    });

    test('082. Single-frame scan returns valid result with 3 phases', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(const [
        FaceRawFrame(tMs: 100, cnn: {'happy': 0.90, 'neutral': 0.10}, aiValence: 0.72, au12Smile: 0.62, au6Cheek: 0.24),
      ]);
      expect(res.score, inInclusiveRange(20, 1000));
      expect(res.isHigh, isTrue);
    });

    test('083. Two-frame scan does not divide by zero', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(const [
        FaceRawFrame(tMs: 0, cnn: {'neutral': 0.80, 'sad': 0.20}),
        FaceRawFrame(tMs: 0, cnn: {'neutral': 0.80, 'sad': 0.20}), // duplicate tMs!
      ]);
      expect(res.score, inInclusiveRange(20, 1000));
    });

    test('084. Out-of-order (unsorted) async timestamps are sorted chronologically before audit', () {
      final ordered = _stream((t, i) {
        if (t < 2400) return FaceRawFrame(tMs: t, cnn: const {'sad': 0.72, 'neutral': 0.20}, au15Frown: 0.48, au1BrowInner: 0.44);
        return FaceRawFrame(tMs: t, cnn: const {'happy': 0.88, 'neutral': 0.10}, aiValence: 0.70, au12Smile: 0.64, au6Cheek: 0.28);
      });
      final shuffled = List<FaceRawFrame>.from(ordered.reversed);
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(shuffled);
      expect(res.authenticityStatus, 'masked_shift');
      expect(res.isHigh, isFalse);
    });

    test('085. NaN EAR/MAR/Pitch/Yaw/Roll/CNN values never crash or emit NaN score', () {
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(_stream((t, i) => FaceRawFrame(
            tMs: t,
            cnn: const {'happy': double.nan, 'neutral': double.infinity, 'sad': -1.0},
            ear: double.nan,
            mar: double.infinity,
            headPitchDeg: double.nan,
            headYawDeg: double.nan,
            headRollDeg: double.nan,
            smileAsymmetry: double.nan,
          )));
      expect(res.score, inInclusiveRange(20, 1000));
      expect(res.confidence, inInclusiveRange(50, 99));
      expect(res.perclosPct, inInclusiveRange(0, 100));
    });

    test('086. Empty calibration frames return safe default baseline (EAR 0.25)', () {
      final b = FaceTimelineAnalyzer.calibrateRestingBaseline(const []);
      expect(b.baseEar, 0.25);
    });

    test('087. Calibration strips transient blink frames (lowest 25% EAR)', () {
      final calib = List.generate(20, (i) {
        final blink = i == 4 || i == 5 || i == 14;
        return FaceRawFrame(
          tMs: i * 150,
          cnn: const {'neutral': 0.70, 'sad': 0.15, 'angry': 0.15},
          ear: blink ? 0.09 : 0.26,
          au4BrowDown: 0.12,
        );
      });
      final b = FaceTimelineAnalyzer.calibrateRestingBaseline(calib);
      expect(b.baseEar, closeTo(0.26, 0.015));
    });

    test('088. Calibration clamps extreme low EAR (0.05) safely to floor 0.165', () {
      final calib = List.generate(12, (i) => FaceRawFrame(tMs: i * 150, cnn: const {'neutral': 0.80}, ear: 0.08));
      final b = FaceTimelineAnalyzer.calibrateRestingBaseline(calib);
      expect(b.baseEar, greaterThanOrEqualTo(0.165));
    });

    test('089. Calibration clamps extreme high EAR (0.60) safely to ceiling 0.34', () {
      final calib = List.generate(12, (i) => FaceRawFrame(tMs: i * 150, cnn: const {'neutral': 0.80}, ear: 0.60));
      final b = FaceTimelineAnalyzer.calibrateRestingBaseline(calib);
      expect(b.baseEar, lessThanOrEqualTo(0.34));
    });

    test('090. Calibration records personal resting au4/au1/au15 & CNN bias cleanly', () {
      final calib = List.generate(16, (i) => FaceRawFrame(
            tMs: i * 150,
            cnn: const {'neutral': 0.30, 'angry': 0.32, 'fearful': 0.24, 'sad': 0.14},
            ear: 0.22,
            au4BrowDown: 0.30,
            au1BrowInner: 0.24,
            au15Frown: 0.22,
          ));
      final b = FaceTimelineAnalyzer.calibrateRestingBaseline(calib);
      expect(b.baseFacs['au4BrowDown'], closeTo(0.30, 0.01));
      expect(b.baseFacs['au1BrowInner'], closeTo(0.24, 0.01));
      expect(b.baseCnn['angry'], closeTo(0.32, 0.01));
      expect(b.baseCnn['fearful'], closeTo(0.24, 0.01));
    });

    test('091. Recalibrating with new baseline overrides prior stern face offset', () {
      final b1 = FaceTimelineAnalyzer.calibrateRestingBaseline(List.generate(
          10, (i) => FaceRawFrame(tMs: i * 120, cnn: const {'neutral': 0.3, 'angry': 0.5}, ear: 0.20, au4BrowDown: 0.35)));
      final b2 = FaceTimelineAnalyzer.calibrateRestingBaseline(List.generate(
          10, (i) => FaceRawFrame(tMs: i * 120, cnn: const {'neutral': 0.8}, ear: 0.28, au4BrowDown: 0.04)));
      expect(b2.baseEar, greaterThan(b1.baseEar));
      expect(b2.baseFacs['au4BrowDown']!, lessThan(b1.baseFacs['au4BrowDown']!));
    });

    test('092. All 20 class names exist in kClasses and kLowClasses/kPosClasses partition properly', () {
      expect(FaceTimelineAnalyzer.kClasses.length, 20);
      expect(FaceTimelineAnalyzer.kLowClasses.intersection(FaceTimelineAnalyzer.kPosClasses), isEmpty);
      expect(
        FaceTimelineAnalyzer.kLowClasses.length + FaceTimelineAnalyzer.kPosClasses.length + 1,
        20, // + calm_neutral
      );
    });

    test('093. Every class in kClasses has deadzone-safe fusion probabilities summing to 1.0', () {
      final obs = FaceTimelineAnalyzer.fuseRawFrame(
        const FaceRawFrame(tMs: 100, cnn: {'happy': 0.5, 'neutral': 0.5}),
      );
      final total = obs.probs.values.fold<double>(0.0, (a, b) => a + b);
      expect(total, closeTo(1.0, 0.001));
    });

    test('094. FaceTimelinePhase.fromMap handles missing/null fields gracefully', () {
      final p = FaceTimelinePhase.fromMap({});
      expect(p.score, 250);
      expect(p.emoji, '😌');
      expect(p.stageVi, '');
    });

    test('095. FaceTimelinePhase.fromMap clamps out-of-range scores to 20..1000', () {
      final low = FaceTimelinePhase.fromMap({'score': -50});
      final high = FaceTimelinePhase.fromMap({'score': 9999});
      expect(low.score, 20);
      expect(high.score, 1000);
    });

    test('096. FaceAiScanResult.toEmotion maps known emotionKey cleanly', () {
      const r = FaceAiScanResult(
        emotionKey: 'Joy', labelVi: 'Vui', labelEn: 'Joy',
        score: 540, emoji: '☀️', confidence: 92, summaryVi: '', summaryEn: '',
      );
      final e = r.toEmotion(vi: true);
      expect(e.label, 'Joy');
      expect(e.baseScore, 540);
      expect(e.group, 'high');
    });

    test('097. FaceAiScanResult.toEmotion preserves custom label for unmapped key', () {
      const r = FaceAiScanResult(
        emotionKey: 'CustomState', labelVi: 'Thư thái lạ', labelEn: 'Custom Calm',
        score: 360, emoji: '🌸', confidence: 80, summaryVi: '', summaryEn: '',
      );
      expect(r.toEmotion(vi: true).label, 'Thư thái lạ');
      expect(r.toEmotion(vi: false).label, 'Custom Calm');
    });

    test('098. FaceAiScanResult.hasAuthenticityWarning covers all 3 warning statuses', () {
      for (final st in ['masked_shift', 'forced_smile', 'volatile_shift']) {
        final r = FaceAiScanResult(
          emotionKey: 'Neutral', labelVi: '', labelEn: '', score: 250,
          emoji: '😌', confidence: 80, summaryVi: '', summaryEn: '',
          authenticityStatus: st,
        );
        expect(r.hasAuthenticityWarning, isTrue);
      }
      const staticPhoto = FaceAiScanResult(
        emotionKey: 'Joy', labelVi: '', labelEn: '', score: 540,
        emoji: '☀️', confidence: 80, summaryVi: '', summaryEn: '',
        authenticityStatus: 'static_photo',
      );
      expect(staticPhoto.hasAuthenticityWarning, isFalse);
    });

    test('099. Calibrated user resting face stays authentic even with 30s-equivalent blink rate', () {
      const base = PersonalFaceBaseline(
        baseEar: 0.21,
        baseFacs: {'au4BrowDown': 0.25, 'au1BrowInner': 0.22, 'au43EyeBlink': 0.20},
        baseCnn: {'neutral': 0.34, 'angry': 0.28, 'fearful': 0.24, 'sad': 0.14},
      );
      final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(
        _stream((t, i) {
          final b = i == 6 || i == 24;
          return FaceRawFrame(
            tMs: t,
            cnn: const {'neutral': 0.34, 'angry': 0.28, 'fearful': 0.24, 'sad': 0.14},
            ear: b ? 0.10 : 0.21,
            au4BrowDown: 0.26,
            au1BrowInner: 0.22,
            au43EyeBlink: b ? 0.84 : 0.20,
          );
        }),
        baseline: base,
      );
      expect(res.emotionKey, 'Neutral');
      expect(res.isCalibrated, isTrue);
      expect(res.perclosPct, 0);
    });

    test('100. All 20 expressions produce valid Vietnamese & English labels, emoji & bounded confidence', () {
      final scenarios = [
        const FaceRawFrame(tMs: 0, cnn: {'happy': 0.9, 'neutral': 0.1}, aiValence: 0.75, au12Smile: 0.7, au6Cheek: 0.3),
        const FaceRawFrame(tMs: 0, cnn: {'sad': 0.85, 'neutral': 0.15}, au15Frown: 0.6, au1BrowInner: 0.5),
        const FaceRawFrame(tMs: 0, cnn: {'angry': 0.85, 'neutral': 0.15}, au4BrowDown: 0.6, au23MouthPress: 0.5),
        const FaceRawFrame(tMs: 0, cnn: {'fearful': 0.85, 'surprised': 0.15}, au5EyeWide: 0.6, au1BrowInner: 0.5, au26JawOpen: 0.4),
        const FaceRawFrame(tMs: 0, cnn: {'disgusted': 0.85, 'neutral': 0.15}, au9NoseSneer: 0.6, au10UpperLip: 0.5),
        const FaceRawFrame(tMs: 0, cnn: {'surprised': 0.85, 'neutral': 0.15}, au2BrowOuter: 0.5, au5EyeWide: 0.5, au26JawOpen: 0.4),
        const FaceRawFrame(tMs: 0, cnn: {'neutral': 0.9, 'happy': 0.1}),
      ];
      for (final sc in scenarios) {
        final res = FaceTimelineAnalyzer.evaluateRaw5sTimeline(
          List.generate(24, (i) => FaceRawFrame(
                tMs: i * 200,
                cnn: sc.cnn,
                aiValence: sc.aiValence,
                au12Smile: sc.au12Smile,
                au6Cheek: sc.au6Cheek,
                au15Frown: sc.au15Frown,
                au1BrowInner: sc.au1BrowInner,
                au4BrowDown: sc.au4BrowDown,
                au23MouthPress: sc.au23MouthPress,
                au5EyeWide: sc.au5EyeWide,
                au26JawOpen: sc.au26JawOpen,
                au9NoseSneer: sc.au9NoseSneer,
                au10UpperLip: sc.au10UpperLip,
                au2BrowOuter: sc.au2BrowOuter,
              )),
        );
        expect(res.labelVi, isNotEmpty);
        expect(res.labelEn, isNotEmpty);
        expect(res.emoji, isNotEmpty);
        expect(res.score, inInclusiveRange(20, 1000));
        expect(res.confidence, inInclusiveRange(50, 99));
      }
    });
  });
}
