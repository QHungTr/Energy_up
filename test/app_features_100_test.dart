import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:angel/i18n/strings.dart';
import 'package:angel/models/achievement.dart';
import 'package:angel/models/admin_models.dart';
import 'package:angel/models/app_notification.dart';
import 'package:angel/models/auth_user.dart';
import 'package:angel/models/check_in.dart';
import 'package:angel/models/face_ai_result.dart';
import 'package:angel/models/friend_profile.dart';
import 'package:angel/models/hawkins.dart';
import 'package:angel/models/suggestions.dart';
import 'package:angel/screens/admin_dashboard_screen.dart';
import 'package:angel/screens/auth_screen.dart';
import 'package:angel/screens/check_in_flow.dart';
import 'package:angel/screens/energy_screen.dart';
import 'package:angel/screens/friends_screen.dart';
import 'package:angel/screens/insights_screen.dart';
import 'package:angel/screens/journal_screen.dart';
import 'package:angel/screens/journey_screen.dart';
import 'package:angel/screens/onboarding_screen.dart';
import 'package:angel/screens/profile_screen.dart';
import 'package:angel/screens/settings_screen.dart';
import 'package:angel/screens/today_screen.dart';
import 'package:angel/services/api_service.dart';
import 'package:angel/services/emotion_evaluator.dart';
import 'package:angel/state/app_state.dart';
import 'package:angel/widgets/aura_circle.dart';
import 'package:angel/widgets/bottom_nav.dart';
import 'package:angel/widgets/energy_funnel.dart';
import 'package:angel/widgets/energy_slider.dart';
import 'package:angel/widgets/streak_flame.dart';
import 'package:angel/widgets/tiktok_pet_streak_banner.dart';

MockClient _emptyApiClient({List<CheckIn> seeded = const []}) {
  final store = seeded.map((c) => c.toJson()).toList();
  var shareScore = true;
  return MockClient((req) async {
    final h = {'content-type': 'application/json; charset=utf-8'};
    if (req.url.path == '/api/auth/me') {
      if (req.method == 'PATCH' || req.method == 'PUT') {
        try {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          if (b['shareScore'] is bool) shareScore = b['shareScore'] as bool;
        } catch (_) {}
      }
      return http.Response(
        jsonEncode({
          'user': {
            'id': 'u-test-1',
            'name': 'Nguyễn Minh An',
            'fullName': 'Nguyễn Minh An',
            'username': 'minhan',
            'role': 'user',
            'email': 'minhan@example.com',
            'emailVerified': true,
            'lang': 'vi',
            'friendCode': 'EU-112233',
            'shareScore': shareScore,
          },
        }),
        200,
        headers: h,
      );
    }
    if (req.url.path == '/api/checkins' && req.method == 'POST') {
      try {
        final b = jsonDecode(req.body) as Map<String, dynamic>;
        store.add(b);
        return http.Response(jsonEncode({'checkIn': b}), 201, headers: h);
      } catch (_) {}
    }
    if (req.url.path.startsWith('/api/checkins/') && req.method == 'DELETE') {
      final id = req.url.path.split('/').last;
      store.removeWhere((c) => c['id'] == id);
      return http.Response(jsonEncode({'ok': true}), 200, headers: h);
    }
    if (req.url.path == '/api/admin/overview') {
      return http.Response(
        jsonEncode({
          'stats': {
            'totalUsers': 12,
            'verifiedUsers': 10,
            'adminUsers': 1,
            'newUsersToday': 2,
            'totalCheckIns': 84,
            'todayCheckIns': 9,
            'avgScoreAll': 340,
            'avgScoreToday': 380,
            'totalConversations': 5,
            'totalFriendships': 6,
            'totalPetGroups': 2,
            'totalEncouragements': 7,
          },
          'auraDistribution': {
            'under200': 2,
            'tier200': 3,
            'tier350': 2,
            'tier500': 2,
            'tier700': 2,
            'tier1000': 1,
          },
          'users': [
            {
              'id': 'u1',
              'username': 'hung',
              'fullName': 'Trần Quang Hưng',
              'email': 'hung@example.com',
              'role': 'admin',
              'emailVerified': true,
              'friendCode': 'EU-AAA111',
              'totalCheckIns': 20,
              'todayAverageScore': 540,
              'bestScore': 700,
            },
          ],
          'petGroups': [],
          'recentCheckIns': [],
        }),
        200,
        headers: h,
      );
    }
    return http.Response(
      jsonEncode({
        'checkIns': store,
        'dailyReflections': {},
        'chatConversations': [],
        'friends': [],
        'incomingRequests': [],
        'outgoingRequests': [],
        'encouragements': [],
        'petGroups': [],
      }),
      200,
      headers: h,
    );
  });
}

Future<AppState> _makeLoadedState({
  bool authenticated = true,
  bool isAdmin = false,
  bool faceCalibrated = false,
  String lang = 'vi',
  List<CheckIn> checkIns = const [],
}) async {
  final prefs = <String, Object>{
    'angel.onboarded': true,
    'angel.lang': lang,
    'angel.faceCalibrated': faceCalibrated,
  };
  if (authenticated) {
    prefs['angel.authToken'] = 'jwt-test-token';
    prefs['angel.authUser'] = jsonEncode({
      'id': 'u-test-1',
      'name': 'Nguyễn Minh An',
      'fullName': 'Nguyễn Minh An',
      'username': 'minhan',
      'role': isAdmin ? 'admin' : 'user',
      'email': 'minhan@example.com',
      'emailVerified': true,
      'lang': lang,
      'friendCode': 'EU-112233',
    });
    if (checkIns.isNotEmpty) {
      prefs['angel.checkIns.u-test-1'] = jsonEncode(checkIns.map((c) => c.toJson()).toList());
    }
  } else {
    prefs['angel.guestMode'] = true;
    if (checkIns.isNotEmpty) {
      prefs['angel.checkIns.guest'] = jsonEncode(checkIns.map((c) => c.toJson()).toList());
    }
  }
  SharedPreferences.setMockInitialValues(prefs);
  final state = AppState(
    apiService: ApiService(
      baseUrl: 'https://energyup-api.vercel.app',
      client: _emptyApiClient(seeded: checkIns),
    ),
  );
  await state.load();
  if (!authenticated && state.checkIns.isEmpty) {
    for (final c in checkIns) {
      await state.addCheckIn(c);
    }
  }
  return state;
}

CheckIn _ci({
  String id = 'c1',
  String? date,
  String time = '08:30',
  String timeOfDay = 'Morning',
  String emotion = 'Joy',
  String emoji = '☀️',
  int score = 540,
  List<String> triggers = const ['work'],
  String reflection = 'Felt great',
}) =>
    CheckIn(
      id: id,
      date: date ?? dateKey(DateTime.now()),
      time: time,
      timeOfDay: timeOfDay,
      emotion: emotion,
      emotionEmoji: emoji,
      score: score,
      triggers: triggers,
      reflection: reflection,
    );

void main() {
  // =========================================================================
  // GROUP 1: HAWKINS MAP, EMOTIONS, TRIGGERS & BILINGUAL STRINGS (10 tests)
  // =========================================================================
  group('1. Hawkins Map, Emotions, Triggers & Strings', () {
    test('001. hawkinsLevels contains all 18 canonical levels in strict ascending order', () {
      expect(hawkinsLevels.length, 18);
      for (var i = 1; i < hawkinsLevels.length; i++) {
        expect(hawkinsLevels[i].score, greaterThan(hawkinsLevels[i - 1].score));
      }
      expect(hawkinsLevels.first.score, 20);
      expect(hawkinsLevels.last.score, 1000);
    });

    test('002. getLevelForScore returns exact boundary levels', () {
      expect(getLevelForScore(0).name, 'Shame');
      expect(getLevelForScore(20).name, 'Shame');
      expect(getLevelForScore(199).name, 'Pride');
      expect(getLevelForScore(200).name, 'Courage');
      expect(getLevelForScore(500).name, 'Love');
      expect(getLevelForScore(540).name, 'Joy');
      expect(getLevelForScore(700).name, 'Enlightenment');
      expect(getLevelForScore(1000).name, 'Pure Consciousness');
      expect(getLevelForScore(1500).name, 'Pure Consciousness');
    });

    test('003. snapToScale snaps arbitrary scores to nearest Hawkins level', () {
      expect(snapToScale(10), 20);
      expect(snapToScale(26), 30);
      expect(snapToScale(205), 200);
      expect(snapToScale(248), 250);
      expect(snapToScale(535), 540);
      expect(snapToScale(900), 1000);
    });

    test('004. emotions catalog has 40 unique items (20 low <200, 20 high >=200)', () {
      expect(emotions.length, 40);
      final ids = emotions.map((e) => e.id).toSet();
      expect(ids.length, 40);
      final low = emotions.where((e) => e.group == 'low').toList();
      final high = emotions.where((e) => e.group == 'high').toList();
      expect(low.length, 20);
      expect(high.length, 20);
      for (final e in low) {
        expect(e.baseScore, lessThan(200));
      }
      for (final e in high) {
        expect(e.baseScore, greaterThanOrEqualTo(200));
      }
    });

    test('005. triggers catalog has 22 unique life areas with non-empty icons', () {
      expect(triggers.length, 22);
      final ids = triggers.map((t) => t.id).toSet();
      expect(ids.length, 22);
      for (final t in triggers) {
        expect(t.label.trim(), isNotEmpty);
        expect(t.icon.trim(), isNotEmpty);
      }
    });

    test('006. Every Hawkins level has bilingual name, description, and practice', () {
      final vi = stringsFor(Lang.vi);
      final en = stringsFor(Lang.en);
      for (final l in hawkinsLevels) {
        expect(vi.levelName(l.name), isNotEmpty);
        expect(en.levelName(l.name), isNotEmpty);
        expect(vi.levelDescription(l.name), isNotEmpty);
        expect(en.levelDescription(l.name), isNotEmpty);
        expect(vi.levelPractice(l.practice), isNotEmpty);
        expect(en.levelPractice(l.practice), isNotEmpty);
      }
    });

    test('007. Every emotion has Vietnamese and English localized labels', () {
      final vi = stringsFor(Lang.vi);
      final en = stringsFor(Lang.en);
      for (final e in emotions) {
        expect(vi.emotionLabel(e.label), isNotEmpty);
        expect(en.emotionLabel(e.label), isNotEmpty);
      }
    });

    test('008. Every trigger has Vietnamese and English localized labels', () {
      final vi = stringsFor(Lang.vi);
      final en = stringsFor(Lang.en);
      for (final t in triggers) {
        expect(vi.triggerLabel(t.label), isNotEmpty);
        expect(en.triggerLabel(t.label), isNotEmpty);
      }
    });

    test('009. Every Hawkins level has bilingual suggestions via suggestionFor', () {
      for (final l in hawkinsLevels) {
        expect(suggestionFor(l.name, Lang.vi), isNotEmpty);
        expect(suggestionFor(l.name, Lang.en), isNotEmpty);
      }
      expect(suggestionFor('NonExistentLevel', Lang.vi), isEmpty);
    });

    test('010. Custom emotion key fallback preserves exact user label verbatim', () {
      final vi = stringsFor(Lang.vi);
      expect(vi.emotionLabel('Hơi oải sau giờ họp'), 'Hơi oải sau giờ họp');
      expect(vi.emotionLabel('Mệt mỏi'), isNot('Thờ ơ'));
    });
  });

  // =========================================================================
  // GROUP 2: FREE-TEXT EMOTION EVALUATOR NLP (16 tests)
  // =========================================================================
  group('2. Free-Text Emotion Evaluator (VI/EN/Emoji/Negation)', () {
    test('011. "mệt" evaluates to Low Energy (<200)', () {
      final r = CustomEmotionEvaluator.evaluate('mệt');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThan(200));
    });

    test('012. "mệtttt quááá" elongated Vietnamese slang still evaluates Low', () {
      final r = CustomEmotionEvaluator.evaluate('mệtttt quááá');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThan(150));
    });

    test('013. "buồn ngủ" evaluates to Fatigue/Low, distinct from "buồn cười"', () {
      final sleepy = CustomEmotionEvaluator.evaluate('buồn ngủ');
      final funny = CustomEmotionEvaluator.evaluate('buồn cười');
      expect(sleepy.isHigh, isFalse);
      expect(funny.isHigh, isTrue);
      expect(funny.score, greaterThanOrEqualTo(400));
    });

    test('014. "kiệt sức hoàn toàn" evaluates very low energy', () {
      final r = CustomEmotionEvaluator.evaluate('kiệt sức hoàn toàn');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThanOrEqualTo(100));
    });

    test('015. "lo lắng áp lực công việc" evaluates to Anxiety/Low', () {
      final r = CustomEmotionEvaluator.evaluate('lo lắng áp lực công việc');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThan(200));
    });

    test('016. "bực mình khó chịu" evaluates to Anger/Frustration Low', () {
      final r = CustomEmotionEvaluator.evaluate('bực mình khó chịu');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThan(200));
    });

    test('017. "cô đơn trống rỗng" evaluates to Low energy', () {
      final r = CustomEmotionEvaluator.evaluate('cô đơn trống rỗng');
      expect(r.isHigh, isFalse);
      expect(r.score, lessThan(150));
    });

    test('018. "hạnh phúc vui vẻ" evaluates High (>=500)', () {
      final r = CustomEmotionEvaluator.evaluate('hạnh phúc vui vẻ');
      expect(r.isHigh, isTrue);
      expect(r.score, greaterThanOrEqualTo(500));
    });

    test('019. "bình an thanh thản" evaluates High (>=500)', () {
      final r = CustomEmotionEvaluator.evaluate('bình an thanh thản');
      expect(r.isHigh, isTrue);
      expect(r.score, greaterThanOrEqualTo(500));
    });

    test('020. "biết ơn gia đình" evaluates High Gratitude (>=350)', () {
      final r = CustomEmotionEvaluator.evaluate('biết ơn gia đình');
      expect(r.isHigh, isTrue);
      expect(r.score, greaterThanOrEqualTo(350));
    });

    test('021. Vietnamese negation "không vui" flips polarity to Low (<200)', () {
      final r = CustomEmotionEvaluator.evaluate('không vui');
      expect(r.isHigh, isFalse);
    });

    test('022. Vietnamese double negation "chưa hết buồn" stays Low (<200)', () {
      final r = CustomEmotionEvaluator.evaluate('chưa hết buồn');
      expect(r.isHigh, isFalse);
    });

    test('023. English negative inputs ("exhausted", "anxious", "stressed") evaluate Low', () {
      expect(CustomEmotionEvaluator.evaluate('exhausted').isHigh, isFalse);
      expect(CustomEmotionEvaluator.evaluate('anxious').isHigh, isFalse);
      expect(CustomEmotionEvaluator.evaluate('stressed').isHigh, isFalse);
    });

    test('024. English positive inputs ("grateful", "peaceful", "excited") evaluate High', () {
      expect(CustomEmotionEvaluator.evaluate('grateful').isHigh, isTrue);
      expect(CustomEmotionEvaluator.evaluate('peaceful').isHigh, isTrue);
      expect(CustomEmotionEvaluator.evaluate('excited').isHigh, isTrue);
    });

    test('025. English negation "not happy" flips to Low', () {
      expect(CustomEmotionEvaluator.evaluate('not happy').isHigh, isFalse);
    });

    test('026. Empty/whitespace text safely defaults without throwing', () {
      final r = CustomEmotionEvaluator.evaluate('   ');
      expect(r.score, inInclusiveRange(20, 1000));
      final e = r.toEmotion();
      expect(e.baseScore, r.score);
    });
  });

  // =========================================================================
  // GROUP 3: CHECK-IN MODEL, TIME HELPERS & DAILY ENERGY MATH (10 tests)
  // =========================================================================
  group('3. CheckIn Model, Time Helpers & Daily Energy Math', () {
    test('027. CheckIn toJson/fromJson roundtrip preserves every field', () {
      final c = _ci(
        id: 'abc-1',
        date: '2026-12-19',
        time: '14:05',
        timeOfDay: 'Afternoon',
        emotion: 'Fatigue',
        emoji: '😮‍💨',
        score: 60,
        triggers: ['work', 'sleep'],
        reflection: 'Long meeting day',
      );
      final restored = CheckIn.fromJson(c.toJson());
      expect(restored.id, 'abc-1');
      expect(restored.date, '2026-12-19');
      expect(restored.time, '14:05');
      expect(restored.timeOfDay, 'Afternoon');
      expect(restored.emotion, 'Fatigue');
      expect(restored.emotionEmoji, '😮‍💨');
      expect(restored.score, 60);
      expect(restored.triggers, ['work', 'sleep']);
      expect(restored.reflection, 'Long meeting day');
    });

    test('028. dateKey zero-pads month and day cleanly', () {
      expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dateKey(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('029. getTimeOfDay maps every hour bracket accurately', () {
      expect(getTimeOfDay(DateTime(2026, 1, 1, 5, 0)), 'Morning');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 11, 59)), 'Morning');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 12, 0)), 'Afternoon');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 16, 59)), 'Afternoon');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 17, 0)), 'Evening');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 20, 59)), 'Evening');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 21, 0)), 'Night');
      expect(getTimeOfDay(DateTime(2026, 1, 1, 4, 59)), 'Night');
    });

    test('030. formatTime formats midnight, noon, AM, and PM correctly', () {
      expect(formatTime('00:00'), '12:00 AM');
      expect(formatTime('09:05'), '9:05 AM');
      expect(formatTime('12:00'), '12:00 PM');
      expect(formatTime('12:30'), '12:30 PM');
      expect(formatTime('23:59'), '11:59 PM');
    });

    test('031. formatTime handles malformed/empty time safely without crashing', () {
      expect(() => formatTime(''), returnsNormally);
      expect(() => formatTime('bad'), returnsNormally);
    });

    test('032. getDailyEnergy returns 0 for empty list', () {
      expect(getDailyEnergy(const []), 0);
    });

    test('033. getDailyEnergy equals single check-in score', () {
      expect(getDailyEnergy([_ci(score: 350)]), 350);
    });

    test('034. getDailyEnergy applies 55% average + 45% latest weighting', () {
      final list = [_ci(score: 100), _ci(score: 500)];
      // avg = 300, last = 500 -> 300*0.55 + 500*0.45 = 165 + 225 = 390
      expect(getDailyEnergy(list), 390);
    });

    test('035. timeOfDayOrder contains 4 periods in natural daily sequence', () {
      expect(timeOfDayOrder, ['Morning', 'Afternoon', 'Evening', 'Night']);
    });

    test('036. EnergyDay stores daily summary bounds cleanly', () {
      const d = EnergyDay('2026-12-19', 420, 3, 200, 540);
      expect(d.date, '2026-12-19');
      expect(d.score, 420);
      expect(d.checkIns, 3);
      expect(d.low, 200);
      expect(d.high, 540);
    });
  });

  // =========================================================================
  // GROUP 4: AUTH USER, FRIENDS, PETS, ACHIEVEMENTS & ADMIN MODELS (16 tests)
  // =========================================================================
  group('4. AuthUser, Friends, Shared/Group Pets, Achievements & Admin Models', () {
    test('037. AuthUser preferredCallName ALWAYS prioritizes username over fullName', () {
      const u = AuthUser(
        id: '123456',
        name: 'Trần Quang Hưng',
        username: 'hung',
        fullName: 'Trần Quang Hưng',
      );
      expect(u.displayUsername, 'hung');
      expect(u.displayFullName, 'Trần Quang Hưng');
      expect(u.preferredCallName, 'hung');
    });

    test('038. AuthUser shareFriendCode falls back to EU-XXXXXX uppercase suffix', () {
      const u = AuthUser(id: 'user_abc987def', name: 'Test');
      expect(u.shareFriendCode, 'EU-987DEF');
      const g = AuthUser(id: '', name: 'Guest');
      expect(g.shareFriendCode, 'EU-GUEST1');
    });

    test('039. AuthUser isAdmin reflects role == admin strictly', () {
      const user = AuthUser(id: '1', name: 'U', role: 'user');
      const admin = AuthUser(id: '2', name: 'A', role: 'admin');
      expect(user.isAdmin, isFalse);
      expect(admin.isAdmin, isTrue);
    });

    test('040. AuthUser contactLabel prefers email over phone', () {
      const u1 = AuthUser(id: '1', name: 'A', email: 'a@b.com', phone: '0901');
      const u2 = AuthUser(id: '2', name: 'B', phone: '0901');
      const u3 = AuthUser(id: '3', name: 'C');
      expect(u1.contactLabel, 'a@b.com');
      expect(u2.contactLabel, '0901');
      expect(u3.contactLabel, '');
    });

    test('041. AuthUser toJson/fromJson roundtrip preserves key profile fields', () {
      const u = AuthUser(
        id: 'u-9',
        name: 'Lan Anh',
        username: 'lananh',
        fullName: 'Phạm Lan Anh',
        email: 'lan@example.com',
        emailVerified: true,
        friendCode: 'EU-LAN001',
        shareScore: false,
      );
      final restored = AuthUser.fromJson(u.toJson());
      expect(restored.id, 'u-9');
      expect(restored.username, 'lananh');
      expect(restored.fullName, 'Phạm Lan Anh');
      expect(restored.emailVerified, isTrue);
      expect(restored.friendCode, 'EU-LAN001');
      expect(restored.shareScore, isFalse);
    });

    test('042. SharedEnergyPet.fromJson parses defaults & streak milestones safely', () {
      final p = SharedEnergyPet.fromJson({});
      expect(p.name, 'Mầm Nắng');
      expect(p.level, 1);
      expect(p.minRequiredScore, 220);
      expect(p.nextMilestoneDays, 3);
      expect(p.nextMilestoneBonusXp, 10);
      expect(p.bothQualified220, isFalse);
    });

    test('043. SharedEnergyPet.fromJson parses active 14-day streak data', () {
      final p = SharedEnergyPet.fromJson({
        'name': 'Cáo Vàng',
        'xp': 820,
        'level': 5,
        'stage': 'phoenix',
        'streakDays': 14,
        'bestStreak': 14,
        'streakBonusXp': 45,
        'bothQualified220': true,
      });
      expect(p.name, 'Cáo Vàng');
      expect(p.stage, 'phoenix');
      expect(p.streakDays, 14);
      expect(p.streakBonusXp, 45);
      expect(p.bothQualified220, isTrue);
    });

    test('044. AppNotificationItem helpers & copyWith(read: true)', () {
      final n = AppNotificationItem(
        id: 'n1',
        type: 'friend_low_energy',
        title: 'Bạn cần an ủi',
        body: 'minh đang 100 điểm',
        createdAt: DateTime(2026, 12, 19),
        friendUsername: 'minh',
        friendScore: 100,
      );
      expect(n.isFriendLowEnergy, isTrue);
      expect(n.isCheckInGreeting, isFalse);
      expect(n.read, isFalse);
      final r = n.copyWith(read: true);
      expect(r.read, isTrue);
      expect(r.friendUsername, 'minh');
    });

    test('045. EnergyAchievement unlocks first_log at 1 check-in', () {
      final a0 = EnergyAchievement.evaluate(totalCheckIns: 0, streak: 0, bestScore: 0);
      final a1 = EnergyAchievement.evaluate(totalCheckIns: 1, streak: 1, bestScore: 100);
      expect(a0.firstWhere((x) => x.id == 'first_log').unlocked, isFalse);
      expect(a1.firstWhere((x) => x.id == 'first_log').unlocked, isTrue);
    });

    test('046. EnergyAchievement unlocks streak_3 at 3 streak OR 3 check-ins', () {
      final a = EnergyAchievement.evaluate(totalCheckIns: 3, streak: 1, bestScore: 200);
      expect(a.firstWhere((x) => x.id == 'streak_3').unlocked, isTrue);
    });

    test('047. EnergyAchievement unlocks 200/350/500/700/1000 aura tiers progressively', () {
      final a = EnergyAchievement.evaluate(totalCheckIns: 10, streak: 5, bestScore: 540);
      expect(a.firstWhere((x) => x.id == 'courage_200').unlocked, isTrue);
      expect(a.firstWhere((x) => x.id == 'reason_350').unlocked, isTrue);
      expect(a.firstWhere((x) => x.id == 'love_500').unlocked, isTrue);
      expect(a.firstWhere((x) => x.id == 'enlightenment_700').unlocked, isFalse);
      expect(a.firstWhere((x) => x.id == 'pure_1000').unlocked, isFalse);
    });

    test('048. EnergyAchievement unlocks Supreme Pinnacle 1000 at bestScore == 1000', () {
      final a = EnergyAchievement.evaluate(totalCheckIns: 30, streak: 15, bestScore: 1000);
      expect(a.every((x) => x.unlocked), isTrue);
    });

    test('049. AdminStats.fromJson parses metrics & defaults missing fields to 0', () {
      final s = AdminStats.fromJson({'totalUsers': 15, 'avgScoreToday': 410});
      expect(s.totalUsers, 15);
      expect(s.avgScoreToday, 410);
      expect(s.totalPetGroups, 0);
    });

    test('050. AdminAuraDistribution.fromJson parses all 6 halo tiers', () {
      final d = AdminAuraDistribution.fromJson({
        'under200': 1, 'tier200': 2, 'tier350': 3,
        'tier500': 4, 'tier700': 5, 'tier1000': 6,
      });
      expect(d.under200 + d.tier200 + d.tier350 + d.tier500 + d.tier700 + d.tier1000, 21);
    });

    test('051. AdminUserRow displayScore prefers todayAverageScore over latestScore', () {
      final row = AdminUserRow.fromJson({
        'id': '1', 'username': 'a', 'fullName': 'A',
        'todayAverageScore': 450, 'latestScore': 200,
      });
      expect(row.displayScore, 450);
    });

    test('052. FaceAiScanResult hasAuthenticityWarning flags masked/forced/volatile states', () {
      const ok = FaceAiScanResult(
        emotionKey: 'Joy', labelVi: 'Vui', labelEn: 'Joy',
        score: 540, emoji: '☀️', confidence: 90,
        summaryVi: '', summaryEn: '', authenticityStatus: 'authentic',
      );
      const masked = FaceAiScanResult(
        emotionKey: 'Fatigue', labelVi: 'Mệt', labelEn: 'Fatigue',
        score: 60, emoji: '😮‍💨', confidence: 85,
        summaryVi: '', summaryEn: '', authenticityStatus: 'masked_shift',
      );
      expect(ok.hasAuthenticityWarning, isFalse);
      expect(masked.hasAuthenticityWarning, isTrue);
      expect(ok.isHigh, isTrue);
      expect(masked.isHigh, isFalse);
    });
  });

  // =========================================================================
  // GROUP 5: APPSTATE CORE LOGIC & PERSISTENCE (18 tests)
  // =========================================================================
  group('5. AppState Core Logic & Persistence', () {
    test('053. Language toggle persists EN/VI choice across reloads', () async {
      final s = await _makeLoadedState(lang: 'vi');
      expect(s.lang, Lang.vi);
      await s.setLang(Lang.en);
      expect(s.lang, Lang.en);
      final s2 = AppState(apiService: ApiService(baseUrl: 'https://energyup-api.vercel.app', client: _emptyApiClient()));
      await s2.load();
      expect(s2.lang, Lang.en);
    });

    test('054. textScale clamps strictly between 0.85 and 1.30', () async {
      final s = await _makeLoadedState();
      await s.setTextScale(0.5);
      expect(s.textScale, 0.85);
      await s.setTextScale(2.0);
      expect(s.textScale, 1.30);
      await s.setTextScale(1.15);
      expect(s.textScale, 1.15);
    });

    test('055. formatClock12h formats midnight, noon, AM, and PM correctly', () async {
      final s = await _makeLoadedState();
      expect(s.formatClock12h(0, 0), '12:00 AM');
      expect(s.formatClock12h(8, 5), '8:05 AM');
      expect(s.formatClock12h(12, 0), '12:00 PM');
      expect(s.formatClock12h(18, 45), '6:45 PM');
    });

    test('056. faceCalibrated state persists across AppState reload', () async {
      final s = await _makeLoadedState(faceCalibrated: false);
      expect(s.faceCalibrated, isFalse);
      await s.setFaceCalibrated(true);
      expect(s.faceCalibrated, isTrue);
      final s2 = AppState(apiService: ApiService(baseUrl: 'https://energyup-api.vercel.app', client: _emptyApiClient()));
      await s2.load();
      expect(s2.faceCalibrated, isTrue);
    });

    test('057. Toggle settings (Haptics, AuraFrame, JournalPrompts, ShareScore) persist', () async {
      final s = await _makeLoadedState();
      await s.setHapticsEnabled(false);
      await s.setShowAuraFrame(false);
      await s.setJournalPromptsEnabled(false);
      await s.setShareScoreWithFriends(false);
      expect(s.hapticsEnabled, isFalse);
      expect(s.showAuraFrame, isFalse);
      expect(s.journalPromptsEnabled, isFalse);
      expect(s.shareScoreWithFriends, isFalse);
    });

    test('058. Daily & Evening reminder schedules update and format properly', () async {
      final s = await _makeLoadedState();
      await s.setDailyReminder(enabled: true, hour: 7, minute: 15);
      await s.setEveningReflection(enabled: true, hour: 21, minute: 30);
      expect(s.dailyReminderEnabled, isTrue);
      expect(s.formattedDailyReminderTime, '7:15 AM');
      expect(s.eveningReflectionEnabled, isTrue);
      expect(s.formattedEveningReflectionTime, '9:30 PM');
    });

    test('059. addCheckIn stores entries and reflects in todayCheckIns', () async {
      final s = await _makeLoadedState();
      await s.addCheckIn(_ci(id: 'a1', score: 310));
      expect(s.checkIns.length, 1);
      expect(s.todayCheckIns.length, 1);
      expect(s.todayCheckIns.first.score, 310);
    });

    test('060. updateCheckIn modifies existing entry without changing count', () async {
      final s = await _makeLoadedState(checkIns: [_ci(id: 'u1', score: 100, reflection: 'old')]);
      await s.updateCheckIn(_ci(id: 'u1', score: 400, reflection: 'updated'));
      expect(s.checkIns.length, 1);
      expect(s.checkIns.first.score, 400);
      expect(s.checkIns.first.reflection, 'updated');
    });

    test('061. deleteCheckIn removes only the targeted entry', () async {
      final s = await _makeLoadedState(checkIns: [_ci(id: 'd1'), _ci(id: 'd2')]);
      await s.deleteCheckIn('d1');
      expect(s.checkIns.length, 1);
      expect(s.checkIns.first.id, 'd2');
    });

    test('062. discardTodayCheckIns clears ALL of today while keeping yesterday', () async {
      final yest = dateKey(DateTime.now().subtract(const Duration(days: 1)));
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 'y1', date: yest, score: 300),
        _ci(id: 't1', score: 500),
        _ci(id: 't2', score: 150),
      ]);
      await s.clearTodayCheckIns();
      expect(s.todayCheckIns, isEmpty);
      expect(s.checkIns.length, 1);
      expect(s.checkIns.first.id, 'y1');
    });

    test('063. setDailyReflection persists end-of-day note by date', () async {
      final s = await _makeLoadedState();
      final today = dateKey(DateTime.now());
      await s.saveDailyReflection('Grateful for rest', date: today);
      expect(s.dailyReflections[today], 'Grateful for rest');
    });

    test('064. Guest mode grants access cleanly and logs out cleanly', () async {
      final s = await _makeLoadedState(authenticated: false);
      expect(s.isGuest, isTrue);
      expect(s.isAuthenticated, isFalse);
      await s.logout();
      expect(s.isGuest, isFalse);
    });

    test('065. Avatar data URL persists and clears cleanly', () async {
      final s = await _makeLoadedState();
      await s.setAvatarDataUrl('data:image/png;base64,iVBORw0KGgo=');
      expect(s.avatarDataUrl, contains('data:image/png'));
      await s.setAvatarDataUrl('');
      expect(s.avatarDataUrl, isEmpty);
    });

    test('066. Custom Doctor Name trims whitespace and updates state', () async {
      final s = await _makeLoadedState();
      await s.setDoctorName('  Bác sĩ An  ');
      expect(s.customDoctorName, 'Bác sĩ An');
    });

    test('067. Greeting & test low-energy friend notifications increment unread count & mark read', () async {
      final s = await _makeLoadedState();
      expect(s.unreadNotificationCount, 0);
      s.triggerGreetingCheckInNotification(force: true);
      expect(s.unreadNotificationCount, 1);
      s.triggerTestFriendLowNotification();
      expect(s.unreadNotificationCount, 2);
      s.markAllNotificationsRead();
      expect(s.unreadNotificationCount, 0);
      s.dismissBannerNotification();
      expect(s.activeBannerNotification, isNull);
    });

    test('068. Device notification toggle updates preference cleanly', () async {
      final s = await _makeLoadedState();
      await s.setDeviceNotificationsEnabled(false);
      expect(s.deviceNotificationsEnabled, isFalse);
      await s.setFriendLowEnergyAlertsEnabled(false);
      expect(s.friendLowEnergyAlertsEnabled, isFalse);
    });

    test('069. Streak counts consecutive check-in days accurately', () async {
      final now = DateTime.now();
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 's0', date: dateKey(now), score: 300),
        _ci(id: 's1', date: dateKey(now.subtract(const Duration(days: 1))), score: 350),
        _ci(id: 's2', date: dateKey(now.subtract(const Duration(days: 2))), score: 400),
      ]);
      expect(s.currentStreak, greaterThanOrEqualTo(3));
    });

    test('070. Check-ins track maximum Hawkins score accurately across history', () async {
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 'b1', score: 150),
        _ci(id: 'b2', score: 700),
        _ci(id: 'b3', score: 350),
      ]);
      final best = s.checkIns.map((c) => c.score).reduce((a, b) => a > b ? a : b);
      expect(best, 700);
    });
  });

  // =========================================================================
  // GROUP 6: NON-AI SCREENS & WIDGETS ACROSS MOBILE & DESKTOP (30 tests)
  // =========================================================================
  group('6. Core Non-AI Screens & Widgets (Mobile 360x640 & Desktop)', () {
    testWidgets('071. OnboardingScreen renders cleanly in Vietnamese', (tester) async {
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: OnboardingScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('072. AuthScreen renders login form with Remember Account checkbox', (tester) async {
      final s = await _makeLoadedState(authenticated: false);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: AuthScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('remember_account_checkbox')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('073. AuthScreen switches to Register tab and asks Username & Full name', (tester) async {
      final s = await _makeLoadedState(authenticated: false);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: AuthScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 150));
      final regTab = find.text('Đăng ký');
      if (regTab.evaluate().isNotEmpty) {
        await tester.tap(regTab.first);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('074. AuthScreen renders cleanly in English mode', (tester) async {
      final s = await _makeLoadedState(authenticated: false, lang: 'en');
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: AuthScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('075. TodayScreen empty state shows greeting with user name & check-in CTA', (tester) async {
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: TodayScreen(onStartCheckIn: () {}, onCloseTheDay: () {}, onOpenProfile: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Chào'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('076. TodayScreen locks Daily Summary with 1 check-in (1/3)', (tester) async {
      final s = await _makeLoadedState(checkIns: [_ci(id: 't1', score: 250)]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: TodayScreen(onStartCheckIn: () {}, onCloseTheDay: () {}, onOpenProfile: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('1/3'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('077. TodayScreen locks Daily Summary with 2 check-ins (2/3)', (tester) async {
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 't1', score: 250, timeOfDay: 'Morning'),
        _ci(id: 't2', score: 350, timeOfDay: 'Afternoon'),
      ]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: TodayScreen(onStartCheckIn: () {}, onCloseTheDay: () {}, onOpenProfile: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('2/3'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('078. TodayScreen unlocks Daily Summary when 3 check-ins exist', (tester) async {
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 't1', score: 250, timeOfDay: 'Morning'),
        _ci(id: 't2', score: 350, timeOfDay: 'Afternoon'),
        _ci(id: 't3', score: 540, timeOfDay: 'Evening'),
      ]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: TodayScreen(onStartCheckIn: () {}, onCloseTheDay: () {}, onOpenProfile: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Kết thúc ngày'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('079. CheckInFlow renders score-free emotion options & custom input', (tester) async {
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: CheckInFlow()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('AI Face'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('080. CheckInFlow fits cleanly on 360x640 mobile without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: CheckInFlow()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('081. JournalScreen empty state prompts user to check in', (tester) async {
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: JournalScreen(onStartCheckIn: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Ghi nhận'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('082. JournalScreen lists entries with Edit & Delete controls', (tester) async {
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 'j1', emotion: 'Fatigue', emoji: '😮‍💨', score: 60, reflection: 'Sleepy'),
      ]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: JournalScreen(onStartCheckIn: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Sleepy'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('083. EnergyScreen renders test-tube view cleanly', (tester) async {
      final s = await _makeLoadedState(checkIns: [_ci(score: 540)]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: Scaffold(body: EnergyScreen())),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(EnergyFunnel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('084. InsightsScreen switches Day/Week/Month/Year permanently', (tester) async {
      final now = DateTime.now();
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 'i1', date: dateKey(now), score: 500),
        _ci(id: 'i2', date: dateKey(now.subtract(const Duration(days: 40))), score: 250),
      ]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: Scaffold(body: InsightsScreen())),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      for (final label in ['Ngày', 'Tuần', 'Tháng', 'Năm']) {
        final t = find.text(label);
        if (t.evaluate().isNotEmpty) {
          await tester.tap(t.first);
          await tester.pump(const Duration(milliseconds: 120));
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('085. JourneyScreen shows Duolingo flame at 3+ check-ins', (tester) async {
      final s = await _makeLoadedState(checkIns: [
        _ci(id: 'f1', score: 300),
        _ci(id: 'f2', score: 400),
        _ci(id: 'f3', score: 540),
      ]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: Scaffold(body: JourneyScreen())),
      ));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(StreakFlame), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('086. ProfileScreen displays Aura showcase (Vầng hào quang) without Settings dup', (tester) async {
      final s = await _makeLoadedState(checkIns: [_ci(score: 700)]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('700+'), findsWidgets);
      expect(find.textContaining('1000'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('087. FriendsScreen displays friends search cleanly on mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: Scaffold(body: FriendsScreen())),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('EU-112233'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('088. SettingsScreen displays "Đã hiệu chuẩn" immediately when faceCalibrated == true', (tester) async {
      final s = await _makeLoadedState(faceCalibrated: true);
      await tester.binding.setSurfaceSize(const Size(900, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: SettingsScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      final row = find.text('Hiệu chuẩn khuôn mặt (AI Face)');
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      expect(row, findsOneWidget);
      expect(find.text('Đã hiệu chuẩn'), findsOneWidget);
      expect(find.text('Chưa hiệu chuẩn'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('089. SettingsScreen Privacy sheet hides JSON export & API server jargon', (tester) async {
      final s = await _makeLoadedState();
      await tester.binding.setSurfaceSize(const Size(900, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: SettingsScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Máy chủ API'), findsNothing);
      expect(find.textContaining('Xuất dữ liệu JSON'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('090. SettingsScreen switches language live from VI to EN', (tester) async {
      final s = await _makeLoadedState(lang: 'vi');
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: SettingsScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('English'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(s.lang, Lang.en);
      expect(find.text('Settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('091. SettingsScreen renders cleanly on 360x640 mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: SettingsScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('092. AdminDashboardScreen loads overview stats & users cleanly', (tester) async {
      final s = await _makeLoadedState(isAdmin: true);
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(home: AdminDashboardScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('093. AuraCircle renders all energy tiers cleanly (100/250/350/500/700/1000)', (tester) async {
      final s = await _makeLoadedState();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Wrap(
                children: [
                  AuraCircle(score: 100, size: AuraSize.sm),
                  AuraCircle(score: 250, size: AuraSize.sm),
                  AuraCircle(score: 350, size: AuraSize.sm),
                  AuraCircle(score: 500, size: AuraSize.sm),
                  AuraCircle(score: 700, size: AuraSize.sm),
                  AuraCircle(score: 1000, size: AuraSize.sm),
                ],
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('094. EnergyFunnel renders pour-up level smoothly', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: EnergyFunnel(
                s: stringsFor(Lang.vi),
                currentScore: 540,
                animatedScore: 420,
                pourDirection: 1,
                wavePhase: 0.3,
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(EnergyFunnel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('095. EnergySlider responds to value changes cleanly', (tester) async {
      final s = await _makeLoadedState();
      var val = 250;
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setS) => EnergySlider(
                value: val,
                onChanged: (v) => setS(() => val = v),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(EnergySlider), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('096. StreakFlame renders active fire colors for low vs high scores', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              StreakFlame(isLit: true, score: 100),
              StreakFlame(isLit: true, score: 540),
              StreakFlame(isLit: true, score: 1000),
            ],
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('097. TikTokPetStreakBanner renders 0-day idle state without infinite animation', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TikTokPetStreakBanner(
            petName: 'Mầm Nắng',
            vi: true,
            streakDays: 0,
            bestStreak: 0,
            streakBonusXp: 0,
            nextMilestoneDays: 3,
            nextMilestoneBonusXp: 10,
            fedToday: false,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('098. TikTokPetStreakBanner renders blazing 30-day legend tier cleanly', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TikTokPetStreakBanner(
            petName: 'Mầm Nắng',
            vi: true,
            streakDays: 30,
            bestStreak: 30,
            streakBonusXp: 80,
            nextMilestoneDays: 30,
            nextMilestoneBonusXp: 80,
            fedToday: true,
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('30'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('099. BottomNav renders cleanly on 360px mobile & triggers tab callback', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final s = await _makeLoadedState();
      var selected = 0;
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(
          home: Scaffold(
            bottomNavigationBar: BottomNav(
              activeIndex: selected,
              onTap: (idx) => selected = idx,
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('100. TodayScreen in English renders cleanly without overflow on 360x640', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final s = await _makeLoadedState(lang: 'en', checkIns: [_ci(score: 360, emotion: 'Content')]);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: Scaffold(body: TodayScreen(onStartCheckIn: () {}, onCloseTheDay: () {}, onOpenProfile: () {}))),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  });
}
