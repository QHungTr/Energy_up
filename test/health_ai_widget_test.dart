import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:angel/i18n/strings.dart';
import 'package:angel/models/chat_conversation.dart';
import 'package:angel/models/check_in.dart';
import 'package:angel/models/friend_profile.dart';
import 'package:angel/models/hawkins.dart';
import 'package:angel/screens/admin_dashboard_screen.dart';
import 'package:angel/screens/auth_screen.dart';
import 'package:angel/screens/check_in_flow.dart';
import 'package:angel/screens/energy_screen.dart';
import 'package:angel/screens/friends_screen.dart';
import 'package:angel/screens/health_ai_screen.dart';
import 'package:angel/screens/home_shell.dart';
import 'package:angel/screens/insights_screen.dart';
import 'package:angel/screens/journal_screen.dart';
import 'package:angel/screens/journey_screen.dart';
import 'package:angel/screens/onboarding_screen.dart';
import 'package:angel/screens/profile_screen.dart';
import 'package:angel/screens/settings_screen.dart';
import 'package:angel/screens/today_screen.dart';
import 'package:angel/services/api_service.dart';
import 'package:angel/services/emotion_analyzer.dart';
import 'package:angel/services/emotion_evaluator.dart';
import 'package:angel/services/face_timeline_analyzer.dart';
import 'package:angel/services/rag_service.dart';
import 'package:angel/services/voice_service.dart';
import 'package:angel/state/app_state.dart';
import 'package:angel/widgets/face_ai_camera_dialog.dart';
import 'package:angel/widgets/avatar_crop_dialog.dart';
import 'package:angel/widgets/halo_profile_hover_card.dart';
import 'package:angel/widgets/avatar_hover_menu.dart';
import 'package:angel/widgets/bottom_nav.dart';
import 'package:angel/widgets/chibi_3d_view.dart';
import 'package:angel/widgets/chibi_messenger_bubble.dart';
import 'package:angel/widgets/lang_toggle.dart';
import 'package:angel/widgets/shared_energy_pet_card.dart';
import 'package:angel/widgets/streak_flame.dart';
import 'package:angel/widgets/user_avatar.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('RagService parses bilingual grounded answer and objective symptom assessment', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/rag/ask') {
        final req = jsonDecode(request.body) as Map<String, dynamic>;
        expect(req['lang'], 'en');
        expect(req['doctor_name'], 'Dr. Maya');
        expect(req['concise'], true);
        return http.Response(
          jsonEncode({
            'status': 'answered',
            'lang': 'en',
            'answer': 'Hypertension threshold is >= 140/90 mmHg [1].',
            'voice_summary': 'Hypertension threshold is 140 over 90.',
            'emote': 'wave',
            'sources': [
              {
                'index': 1,
                'source_id': 'WHO-HTN-01',
                'title': 'Hypertension Fact Sheet',
                'publisher': 'WHO',
                'year': 2025,
                'topic': 'hypertension',
                'section': 'Definition',
                'page': 'Web',
                'url': 'https://www.who.int/news-room/fact-sheets/detail/hypertension',
                'excerpt': '>= 140/90 mmHg.',
                'score': 0.31,
              },
            ],
            'safety_notice': 'Educational reference only.',
            'latency_ms': 1.5,
            'mode': 'source_grounded_rag',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/symptoms/assess') {
        return http.Response(
          jsonEncode({
            'status': 'assessed',
            'lang': 'en',
            'urgency': 'self_care',
            'urgency_label': 'Home Care & Monitor for 3–5 Days',
            'urgency_advice': 'Common self-limiting causes first.',
            'detected_symptoms': ['Headache', 'Fatigue / Tiredness'],
            'red_flags': [],
            'objective_note': 'Common causes rank above rare diseases.',
            'disclaimer': 'Not a diagnosis.',
            'assessments': [
              {
                'id': 'tension_headache_fatigue',
                'name': 'Tension Headache / Sleep & Stress-Related Fatigue',
                'base_rate': 'Very common',
                'likelihood_band': 'high',
                'likelihood_label': 'Strong match · Common primary-care cause',
                'matched_symptoms': ['Headache', 'Fatigue / Tiredness'],
                'summary': 'Most common everyday cause.',
                'self_care': 'Rest and hydrate.',
                'when_to_see_doctor': 'If worsening over weeks.',
              }
            ],
            'voice_summary': 'Home care recommended. Top possibility is tension headache.',
            'latency_ms': 0.8,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 404);
    });

    final rag = RagService(baseUrl: 'http://localhost:8000', client: mockClient);
    final res = await rag.ask(
      'Hypertension threshold?',
      lang: 'en',
      doctorName: 'Dr. Maya',
      concise: true,
    );
    expect(res.status, 'answered');
    expect(res.lang, 'en');
    expect(res.voiceSummary, 'Hypertension threshold is 140 over 90.');
    expect(res.emote, 'wave');
    expect(res.sources.first.sourceId, 'WHO-HTN-01');

    final sym = await rag.assessSymptoms(
      symptomIds: ['headache', 'fatigue'],
      lang: 'en',
    );
    expect(sym.urgency, 'self_care');
    expect(sym.assessments.first.id, 'tension_headache_fatigue');
    expect(sym.voiceSummary, isNotEmpty);
  });

  test('VoiceService strips citation brackets cleanly for speech', () {
    expect(
      VoiceService.cleanForSpeech('Thông tin [1] chỉ số >= 140/90 — WHO [2]'),
      'Thông tin chỉ số từ 140/90 , WHO',
    );
  });

  testWidgets(
      'HealthAiScreen shows Your Doctor voice-first mode, custom naming, chat reveal, and EN/VI toggle',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    var tapped = -1;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: const HealthAiScreen(),
            bottomNavigationBar: BottomNav(
              activeIndex: 5,
              onTap: (i) => tapped = i,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Default label is "Bác sĩ của bạn" (no "Chibi" or "ảo"), voice-first before chat box
    expect(find.text('Trợ lý Sức khỏe'), findsOneWidget);
    expect(find.text('Bác sĩ của bạn'), findsAtLeastNWidgets(2));
    expect(find.text('Triệu chứng'), findsOneWidget);
    expect(find.text('Hỏi đáp'), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // Chat box hidden until doctor finishes speaking or user opens it

    // Rename doctor to "Bác sĩ Linh"
    await tester.tap(find.text('Đổi tên'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Đặt tên bác sĩ của bạn'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Bác sĩ Linh');
    await tester.tap(find.text('Lưu tên'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bác sĩ Linh'), findsOneWidget);
    expect(state.customDoctorName, 'Bác sĩ Linh');

    // Open chat box directly via chat icon
    await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TextField), findsOneWidget);

    // Switch to English via AppState
    await state.setLang(Lang.en);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Health Assistant'), findsOneWidget);
    expect(find.text('Your Doctor'), findsOneWidget);
    expect(find.text('Symptoms'), findsOneWidget);
    expect(find.text('Health Q&A'), findsOneWidget);

    await tester.tap(find.text(enStrings.navProfile));
    expect(tapped, 5);
  });

  test('AppState Guest Mode grants immediate app access and clears cleanly on logout', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.load();
    expect(state.canAccessApp, isFalse);
    expect(state.isGuest, isFalse);

    await state.continueAsGuest();
    expect(state.isGuest, isTrue);
    expect(state.canAccessApp, isTrue);
    expect(state.isAuthenticated, isFalse);

    await state.logout();
    expect(state.isGuest, isFalse);
    expect(state.canAccessApp, isFalse);
  });

  testWidgets('All core screens and HealthAi modes fit cleanly on small mobile (360x640) without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // 1. Onboarding at 360x640
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    // 2. AuthScreen at 360x640
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    // 3. HomeShell (all 7 tabs including HealthAi & EnergyFunnel) at 360x640
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Tap across bottom-nav tabs at 360px wide
    for (final label in [
      viStrings.navJournal,
      viStrings.navEnergy,
      viStrings.navHealthAi,
      viStrings.navFriends,
      viStrings.navProfile,
      viStrings.navSettings,
    ]) {
      await tester.tap(
        find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
      );
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.takeException(), isNull);
    }

    // Verify unified Nhật ký hành trình shows "Nhật ký năng lượng" directly (no top sub-tabs) and glowing day opens popup
    await tester.tap(
      find.descendant(of: find.byType(BottomNav), matching: find.text(viStrings.navJournal)),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Nhật ký năng lượng'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify unified Năng lượng renders Test Tube + inline Xu hướng directly (no top sub-tabs)
    await tester.tap(
      find.descendant(of: find.byType(BottomNav), matching: find.text(viStrings.navEnergy)),
    );
    await tester.pump(const Duration(milliseconds: 220));
    final energyScroll = find
        .descendant(of: find.byType(EnergyScreen), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('Xu hướng Năng lượng'),
      260,
      scrollable: energyScroll,
    );
    expect(find.text('Xu hướng Năng lượng'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tap Symptoms and Health Q&A sub-tabs inside HealthAiScreen at 360px wide
    await tester.tap(find.text(viStrings.navHealthAi));
    await tester.pump(const Duration(milliseconds: 280));
    await tester.tap(find.text('Triệu chứng'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Hỏi đáp'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Bác sĩ của bạn').last);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    // Also test HealthAiScreen with keyboard open / ultra-short height (360x340)
    tester.view.physicalSize = const Size(360, 340);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Desktop PC layout (1280x800) shows framed sidebar & split studio cleanly without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Minh'), findsNothing);
    expect(find.byType(DesktopNavSidebar), findsOneWidget);
    expect(find.byType(BottomNav), findsNothing);

    // Switch through merged Journal & Journey, Energy & Insights, and HealthAi tabs
    for (final label in [
      viStrings.navJournal,
      viStrings.navEnergy,
      viStrings.navFriends,
      viStrings.navProfile,
      viStrings.navSettings,
      viStrings.navHealthAi,
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(DesktopNavSidebar),
          matching: find.text(label),
        ),
      );
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.takeException(), isNull);
    }

    expect(find.text('Trò chuyện cùng Bác sĩ của bạn'), findsOneWidget);

    // Append a 2-turn conversation and open History sheet cleanly on desktop
    final c = await state.appendAiChatTurn(
      mode: 'chibi3d',
      doctorName: 'Bác sĩ của bạn',
      lang: 'vi',
      userMessage: 'Đau đầu nhẹ buổi chiều nên làm gì?',
      assistantMessage: 'Bạn hãy uống nước ấm và nghỉ mắt 10 phút nhé.',
    );
    await tester.pump();
    expect(find.text('Lịch sử (1)').first, findsOneWidget);
    await tester.tap(find.text('Lịch sử (1)').first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lịch sử trò chuyện AI'), findsOneWidget);
    expect(find.text(c.title), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tap the saved conversation to reopen it in desktop studio
    await tester.tap(find.text(c.title));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Đau đầu nhẹ buổi chiều nên làm gì?'), findsAtLeastNWidgets(2));
    expect(find.text('Bạn hãy uống nước ấm và nghỉ mắt 10 phút nhé.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AppState persists AI conversations clearly per thread and syncs with MongoDB API', () async {
    final postedConvs = <Map<String, dynamic>>[];
    final deletedIds = <String>[];
    String? syncedConvId;

    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-test-token',
            'user': {
              'id': 'user_1',
              'name': 'Hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/sync') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final sentChats = (body['chatConversations'] as List?) ?? const [];
        if (sentChats.isNotEmpty) {
          syncedConvId = (sentChats.first as Map<String, dynamic>)['id'] as String?;
        }
        return http.Response(
          jsonEncode({
            'checkIns': [],
            'dailyReflections': {},
            'chatConversations': [
              {
                'id': 'conv_cloud_1',
                'mode': 'assistant',
                'title': 'Tư vấn giấc ngủ ngon',
                'doctorName': 'Bác sĩ của bạn',
                'lang': 'vi',
                'messages': [
                  {
                    'id': 'u1',
                    'role': 'user',
                    'content': 'Làm sao để ngủ sâu hơn?',
                    'timestamp': '2026-12-13T08:00:00.000Z',
                  },
                  {
                    'id': 'a1',
                    'role': 'assistant',
                    'content': 'Bạn hãy tắt màn hình trước khi ngủ 30 phút nhé.',
                    'timestamp': '2026-12-13T08:00:05.000Z',
                  },
                ],
                'createdAt': '2026-12-13T08:00:00.000Z',
                'updatedAt': '2026-12-13T08:00:05.000Z',
              },
              ...sentChats,
            ],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.method == 'POST' && req.url.path == '/api/chat-conversations') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        postedConvs.add(body);
        return http.Response(
          jsonEncode({'conversation': body}),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.method == 'DELETE' &&
          req.url.path.startsWith('/api/chat-conversations/')) {
        deletedIds.add(req.url.path.split('/').last);
        return http.Response(jsonEncode({'ok': true}), 200, headers: jsonHeaders);
      }
      return http.Response('{}', 404, headers: jsonHeaders);
    });

    SharedPreferences.setMockInitialValues({});
    final api = ApiService(baseUrl: 'https://example.com', client: mockClient);
    final state = AppState(apiService: api);
    await state.load();

    // Sign in and verify cloud conversation restores cleanly
    await state.login(email: 'hung@example.com', password: 'password123');
    expect(state.chatConversations.length, 1);
    expect(state.chatConversations.first.title, 'Tư vấn giấc ngủ ngon');
    expect(state.chatConversations.first.messages.length, 2);

    // Start new conversation and append two turns
    final conv = await state.appendAiChatTurn(
      mode: 'chibi3d',
      doctorName: 'Bác sĩ Linh',
      lang: 'vi',
      userMessage: 'Mỏi cổ vai gáy nên tập gì?',
      assistantMessage: 'Xoay nhẹ cổ vai 5 phút mỗi giờ làm việc nhé.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(postedConvs.length, 1);
    expect(postedConvs.first['title'], 'Mỏi cổ vai gáy nên tập gì?');
    expect((postedConvs.first['messages'] as List).length, 2);

    final updated = await state.appendAiChatTurn(
      conversationId: conv.id,
      mode: 'chibi3d',
      doctorName: 'Bác sĩ Linh',
      lang: 'vi',
      userMessage: 'Có cần chườm ấm không?',
      assistantMessage: 'Chườm ấm 15 phút giúp giãn cơ rất tốt.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(updated.messages.length, 4);
    expect(state.chatConversations.length, 2);
    expect(postedConvs.length, 2);
    expect((postedConvs.last['messages'] as List).length, 4);

    // Sync verifies chatConversations are sent & merged cleanly
    await state.syncWithCloud();
    expect(syncedConvId, isNotNull);
    expect(ChatConversation.deriveTitle('   Xin chào bác sĩ   hôm nay   '), 'Xin chào bác sĩ hôm nay');

    // Delete conversation removes locally and on MongoDB backend
    await state.deleteChatConversation(conv.id);
    expect(state.chatConversations.any((c) => c.id == conv.id), isFalse);
    expect(deletedIds, contains(conv.id));
  });

  testWidgets(
      'CheckInFlow allows discard and re-pick, and JournalScreen shows Check-In CTA plus Edit/Delete',
      (tester) async {
    final deletedCheckIns = <String>[];
    final deletedReflections = <String>[];
    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-test',
            'user': {
              'id': 'u1',
              'name': 'hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({'checkIns': [], 'dailyReflections': {}, 'chatConversations': []}),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.method == 'POST' && req.url.path == '/api/check-ins') {
        return http.Response(jsonEncode({'checkIn': jsonDecode(req.body)}), 201,
            headers: jsonHeaders);
      }
      if (req.method == 'DELETE' && req.url.path.startsWith('/api/check-ins/')) {
        deletedCheckIns.add(req.url.path.split('/').last);
        return http.Response(jsonEncode({'ok': true}), 200, headers: jsonHeaders);
      }
      if (req.method == 'DELETE' &&
          req.url.path.startsWith('/api/daily-reflections/')) {
        deletedReflections.add(req.url.path.split('/').last);
        return http.Response(jsonEncode({'ok': true}), 200, headers: jsonHeaders);
      }
      return http.Response('{}', 200, headers: jsonHeaders);
    });

    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final api = ApiService(baseUrl: 'https://example.com', client: mockClient);
    final state = AppState(apiService: api);
    await state.load();
    await state.login(email: 'hung@example.com', password: 'password123');

    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    var ctaTapped = false;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: JournalScreen(
            onStartCheckIn: () => ctaTapped = true,
          ),
        ),
      ),
    );
    await tester.pump();

    // Empty today -> shows direct CTA link to start Energy Check-In
    expect(find.text('Hôm nay chưa có ghi nhận năng lượng'), findsOneWidget);
    expect(find.text('Đi tới ghi nhận năng lượng'), findsOneWidget);
    await tester.tap(find.text('Đi tới ghi nhận năng lượng'));
    expect(ctaTapped, isTrue);

    // Add today's check-in and daily reflection
    final today = dateKey(DateTime.now());
    final ci = CheckIn(
      id: 'ci-test-1',
      date: today,
      time: '16:40',
      timeOfDay: 'Afternoon',
      emotion: 'Neutral',
      emotionEmoji: '',
      score: 250,
      triggers: const ['Work'],
      reflection: 'Nhật ký ban đầu',
    );
    await state.addCheckIn(ci);
    await state.saveDailyReflection('Tổng kết cuối ngày', date: today);
    await tester.pump(const Duration(milliseconds: 200));

    // Edit check-in journal note from JournalScreen
    expect(find.text('Nhật ký cuối ngày'), findsOneWidget);
    expect(find.text('Sửa nhật ký'), findsOneWidget);
    await tester.tap(find.text('Sửa nhật ký'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Chỉnh sửa nhật ký ghi nhận'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Nhật ký đã sửa xong');
    await tester.tap(find.text('Lưu thay đổi'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(state.todayCheckIns.first.reflection, 'Nhật ký đã sửa xong');

    // Delete daily reflection & check-in cleanly
    await state.deleteDailyReflection(date: today);
    await state.deleteCheckIn('ci-test-1');
    await tester.pump(const Duration(milliseconds: 50));
    expect(state.todayCheckIns, isEmpty);
    expect(deletedCheckIns, contains('ci-test-1'));
    expect(deletedReflections, contains(today));

    // CheckInFlow without initialTimeOfDay requires choosing Morning/Afternoon/Evening/Night
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: CheckInFlow()),
      ),
    );
    await tester.pump();
    expect(find.text('Bỏ ghi nhận'), findsOneWidget);
    expect(find.text('Chọn buổi ghi nhận hôm nay *'), findsOneWidget);
    await tester.tap(find.text(viStrings.emotionLabel('Shame')));
    await tester.pump();
    // Should NOT allow continuing without picking a moment
    expect(find.text('Chọn Sáng / Chiều / Tối / Trước khi ngủ'), findsOneWidget);
    expect(
      find.text(viStrings.emotionContinueWith(viStrings.emotionLabel('Shame'))),
      findsNothing,
    );

    // Pick Buổi sáng -> unlocks continue button
    await tester.tap(find.text(viStrings.tod('Morning')));
    await tester.pump();
    await tester.tap(find.text(viStrings.emotionContinueWith(viStrings.emotionLabel('Shame'))));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Chọn lại'), findsOneWidget);
    expect(find.text('Bỏ ghi nhận'), findsOneWidget);
    await tester.tap(find.text('Chọn lại'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Back on Emotion step with both moment & emotion cleared
    expect(find.text('Chọn buổi & cảm xúc để tiếp tục'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('All 18 Hawkins practice details are localized in Vietnamese and English', () {
    for (final lv in hawkinsLevels) {
      final viDetail = viStrings.levelPracticeDetail(lv.name);
      final enDetail = enStrings.levelPracticeDetail(lv.name);
      expect(viDetail, isNotEmpty);
      expect(enDetail, isNotEmpty);
      expect(viDetail, isNot(equals(lv.name)));
      if (lv.score == 350) {
        expect(viDetail, contains('10 điều bạn thật sự biết ơn'));
        expect(enDetail, contains('Write 10 things'));
      }
    }
  });

  testWidgets(
      'TodayScreen requires at least 3 ticked moments before Daily Energy Summary unlocks',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    var closeDayOpened = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: TodayScreen(
              onStartCheckIn: () {},
              onCloseTheDay: () => closeDayOpened++,
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final today = dateKey(DateTime.now());
    // 1 tick -> locked (1/3)
    await state.addCheckIn(CheckIn(
      id: 'm1',
      date: today,
      time: '08:00',
      timeOfDay: 'Morning',
      emotion: 'Joy',
      emotionEmoji: '',
      score: 540,
      triggers: const [],
      reflection: '',
    ));
    await tester.pump();
    expect(find.text('1/4 đã tick · Cần ≥ 3'), findsOneWidget);
    expect(find.text('${viStrings.todayCloseTheDay} (1/3)'), findsOneWidget);

    // 2 ticks -> STILL locked (2/3)
    await state.addCheckIn(CheckIn(
      id: 'm2',
      date: today,
      time: '14:00',
      timeOfDay: 'Afternoon',
      emotion: 'Neutral',
      emotionEmoji: '',
      score: 250,
      triggers: const [],
      reflection: '',
    ));
    await tester.pump();
    expect(find.text('2/4 đã tick · Cần ≥ 3'), findsOneWidget);
    expect(find.text('${viStrings.todayCloseTheDay} (2/3)'), findsOneWidget);

    // Tapping locked Close the Day shows 3-tick requirement dialog, does NOT open CloseTheDayScreen
    await tester.tap(find.text('${viStrings.todayCloseTheDay} (2/3)'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(closeDayOpened, 0);
    expect(find.text('Cần ít nhất 3 tick để tổng kết ngày'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // 3rd distinct tick -> unlocks Daily Energy Summary & Close the Day!
    await state.addCheckIn(CheckIn(
      id: 'm3',
      date: today,
      time: '19:30',
      timeOfDay: 'Evening',
      emotion: 'Peace',
      emotionEmoji: '',
      score: 600,
      triggers: const [],
      reflection: '',
    ));
    await tester.pump();
    expect(find.text('3/4 đã tick · Cần ≥ 3'), findsOneWidget);
    expect(find.text(viStrings.todayCloseTheDay), findsOneWidget);

    await tester.tap(find.text(viStrings.todayCloseTheDay));
    await tester.pump();
    expect(closeDayOpened, 1);

    // CheckInFlow(initialTimeOfDay: 'Night') preserves chosen slot so Night card ticks
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: CheckInFlow(initialTimeOfDay: 'Night')),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(viStrings.emotionLabel('Shame')));
    await tester.pump();
    await tester.tap(find.text(viStrings.emotionContinueWith(viStrings.emotionLabel('Shame'))));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text(viStrings.triggerSkip));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text(viStrings.journalSave));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(state.todayCheckIns.any((c) => c.timeOfDay == 'Night'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'EnergyScreen animates Test Tube pour-up and drain-down FIRST before revealing daily analysis',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    final today = dateKey(DateTime.now());
    await state.addCheckIn(CheckIn(
      id: 'e1',
      date: today,
      time: '09:00',
      timeOfDay: 'Morning',
      emotion: 'Neutral',
      emotionEmoji: '',
      score: 350,
      triggers: const ['Work'],
      reflection: '',
    ));

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(
            body: EnergyScreen(isActive: true, visitSeq: 1),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // Phase 1: Test Tube is pouring first -> analysis is hidden behind measuring card
    expect(find.text('Ống nghiệm Ý thức'), findsOneWidget);
    expect(find.text('Đang đo mực nước năng lượng...'), findsOneWidget);
    expect(find.textContaining('Đang rót năng lượng lên mức'), findsOneWidget);
    expect(find.text(viStrings.energyWeeklyInsights), findsNothing);

    // Finish gentle 2.8s intro animation -> daily analysis reveals cleanly
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Mực năng lượng hiện tại: 350'), findsOneWidget);
    expect(find.text(viStrings.energyWeeklyInsights), findsOneWidget);

    // Drop score 350 -> 150 triggers draining animation first before revealing
    await state.addCheckIn(CheckIn(
      id: 'e2',
      date: today,
      time: '14:00',
      timeOfDay: 'Afternoon',
      emotion: 'Anger',
      emotionEmoji: '',
      score: 150,
      triggers: const [],
      reflection: '',
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Đang đổ bớt nước xuống mức'), findsOneWidget);
    expect(find.text('Đang đo mực nước năng lượng...'), findsOneWidget);
    expect(find.text(viStrings.energyWeeklyInsights), findsNothing);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Mực năng lượng hiện tại: 150'), findsOneWidget);
    expect(find.text(viStrings.energyWeeklyInsights), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'JourneyScreen ignites Duolingo flame starting at 3 check-ins with score-dependent color',
      (tester) async {
    expect(flamePaletteForScore(150).outerDark, const Color(0xFFD93829));
    expect(flamePaletteForScore(200).outerDark, const Color(0xFF26935E));
    expect(flamePaletteForScore(500).outerDark, const Color(0xFFC23F9D));
    expect(flamePaletteForScore(1000).outerDark, const Color(0xFFCE9216));

    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    final today = dateKey(DateTime.now());
    await state.addCheckIn(CheckIn(
      id: 'j1',
      date: today,
      time: '08:00',
      timeOfDay: 'Morning',
      emotion: 'Anger',
      emotionEmoji: '',
      score: 150,
      triggers: const [],
      reflection: '',
    ));
    await state.addCheckIn(CheckIn(
      id: 'j2',
      date: today,
      time: '12:00',
      timeOfDay: 'Afternoon',
      emotion: 'Anger',
      emotionEmoji: '',
      score: 150,
      triggers: const [],
      reflection: '',
    ));

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(
            body: JourneyScreen(isActive: true),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    // Only 2 check-ins -> flame stays dormant and shows ignition progress 2/3
    var flame = tester.widget<StreakFlame>(find.byType(StreakFlame));
    expect(flame.isLit, isFalse);
    expect(find.text(viStrings.streakWaitLabel), findsOneWidget);
    expect(find.text('2/3'), findsAtLeastNWidgets(1));
    expect(find.text(viStrings.streakMoreToIgnite(1)), findsOneWidget);

    // 3rd check-in at Peace (600) -> daily blended energy becomes 398 (~Reason) & flame ignites!
    await state.addCheckIn(CheckIn(
      id: 'j3',
      date: today,
      time: '18:00',
      timeOfDay: 'Evening',
      emotion: 'Peace',
      emotionEmoji: '',
      score: 600,
      triggers: const [],
      reflection: '',
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    flame = tester.widget<StreakFlame>(find.byType(StreakFlame));
    expect(flame.isLit, isTrue);
    expect(find.text(viStrings.streakIgnitedLabel), findsOneWidget);

    // Desktop viewport check with active flame
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(StreakFlame), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '3D Companion mines conversation history and switches to joy dance or crying empathy',
      (tester) async {
    expect(
      ConversationEmotionAnalyzer.analyzeTurn(
        userText: 'Hôm nay mình vui quá vừa đậu kỳ thi rồi!',
      ),
      CompanionEmotion.dance,
    );
    expect(
      ConversationEmotionAnalyzer.analyzeTurn(
        userText: 'Mình buồn quá muốn khóc thôi',
      ),
      CompanionEmotion.cry,
    );
    expect(
      ConversationEmotionAnalyzer.analyzeTurn(
        userText: 'Hôm nay hơi buồn chút',
        recentHistory: const [
          {'role': 'user', 'content': 'Mình thấy buồn từ hôm qua'},
        ],
      ),
      CompanionEmotion.cry,
    );

    final stripped = ConversationEmotionAnalyzer.extractEmoteTag(
      'Mình mừng cho bạn lắm! [EMOTE:dance]',
    );
    expect(stripped.text, 'Mình mừng cho bạn lắm!');
    expect(stripped.emote, 'dance');

    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    // Seed prior conversation history to verify mining
    await state.appendAiChatTurn(
      mode: 'chibi3d',
      doctorName: 'Bác sĩ của bạn',
      lang: 'vi',
      userMessage: 'Mấy hôm nay mình mất ngủ quá',
      assistantMessage: 'Thử hít thở chậm trước khi ngủ nhé.',
      emote: 'care',
      modelMode: 'test',
    );
    final insight = ConversationEmotionAnalyzer.mineMemory(
      conversations: state.chatConversations,
      todayCheckIns: state.todayCheckIns,
      vi: true,
    );
    expect(insight.recurringTopics, contains('giấc ngủ'));
    expect(insight.promptSummary, contains('giấc ngủ'));

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(body: HealthAiScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // On desktop studio, chat box & send button are already visible
    final chatField = find.byType(TextField).last;
    await tester.enterText(chatField, 'Hôm nay mình vui quá vừa đậu kỳ thi!');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 500));

    var chibi = tester.widget<Chibi3dView>(find.byType(Chibi3dView));
    expect(chibi.emotion, 'dance');
    expect(find.text('Vui vẻ · Cười nhảy'), findsOneWidget);

    // Next type heartbreaking sadness -> cry expression
    await tester.enterText(find.byType(TextField).last, 'Tự nhiên hôm nay buồn quá muốn khóc');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 500));

    chibi = tester.widget<Chibi3dView>(find.byType(Chibi3dView));
    expect(chibi.emotion, 'cry');
    expect(find.text('Đồng cảm · Rưng rưng'), findsOneWidget);

    // Advance past hold timer cleanly so no pending timers fail teardown
    await tester.pump(const Duration(seconds: 8));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '1-tap hands-free mic auto-resumes across turns & turns off after 15s silence; CompanionPersona evolves',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    expect(state.companionPersona.turnsLearned, 0);
    await state.learnFromCompanionTurn(
      userText: 'Hôm nay vui quá haha!',
      emotion: CompanionEmotion.dance,
    );
    await state.learnFromCompanionTurn(
      userText: 'Mình vui lắm luôn',
      emotion: CompanionEmotion.joy,
    );
    expect(state.companionPersona.turnsLearned, 2);
    expect(state.companionPersona.playfulness, greaterThan(0.55));
    expect(state.companionPersona.badgeLabel(vi: true), contains('Tính cách:'));

    final fakeVoice = _FakeHandsFreeVoiceService();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(body: HealthAiScreen(voiceService: fakeVoice)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // 1. Tap mic ONCE -> turns on 15s hands-free continuous listening
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump(const Duration(milliseconds: 50));
    expect(fakeVoice.startCount, 1);
    expect(find.textContaining('15s'), findsAtLeastNWidgets(1));

    // 2. Simulated transient browser 'no-speech' after 5s -> stays armed and auto-restarts mic
    await tester.pump(const Duration(seconds: 5));
    fakeVoice.emitTransientNoSpeech();
    await tester.pump(const Duration(milliseconds: 250));
    expect(fakeVoice.startCount, 2);

    // 3. User speaks -> AI replies & speaks -> after TTS finishes, mic auto-resumes WITHOUT tapping again
    fakeVoice.emitSpokenSentence('Hôm nay mình thấy vui quá!');
    await tester.pump(const Duration(milliseconds: 600));
    expect(fakeVoice.speakCount, 1);
    fakeVoice.finishSpeaking();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fakeVoice.startCount, 3);

    // 4. 15 seconds of silence -> hands-free automatically shuts off cleanly
    await tester.pump(const Duration(seconds: 16));
    expect(
      find.text('Đã tự tắt mic sau 15 giây im lặng. Bấm mic để bật lại nhé!'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);

    await tester.pump(const Duration(seconds: 8));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ProfileScreen Practice toggles, Evening Reflection, Journal Prompts, About Map, and Privacy Data actions all work',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    await state.addCheckIn(CheckIn(
      id: 'p1',
      date: dateKey(DateTime.now()),
      time: '08:30',
      timeOfDay: 'Morning',
      emotion: 'Joy',
      emotionEmoji: '',
      score: 540,
      triggers: const [],
      reflection: 'Great morning',
    ));

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // ProfileScreen displays Achievements & Energy Stats without Settings buttons
    expect(find.text('THÀNH TỰU & HUY HIỆU'), findsOneWidget);
    expect(find.text('Trái tim Rực rỡ'), findsOneWidget);
    expect(find.text('Cài đặt'), findsNothing);

    // SettingsScreen works cleanly as its own dedicated tab
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SettingsScreen), findsOneWidget);

    // 1. Daily reminder: change preset to 9:00 AM
    await tester.ensureVisible(find.text(viStrings.profileDailyReminder));
    await tester.pumpAndSettle();
    expect(find.text('8:00 AM'), findsOneWidget);
    await tester.tap(find.text(viStrings.profileDailyReminder));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9:00 AM'));
    await tester.pumpAndSettle();
    expect(state.formattedDailyReminderTime, '9:00 AM');
    Navigator.of(tester.element(find.byType(Switch).last)).pop();
    await tester.pumpAndSettle();
    expect(find.text('9:00 AM'), findsOneWidget);

    // 2. Evening reflection: turn ON -> shows 9:00 PM
    await tester.ensureVisible(find.text(viStrings.profileEveningReflection));
    await tester.pumpAndSettle();
    await tester.tap(find.text(viStrings.profileEveningReflection));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(state.eveningReflectionEnabled, isTrue);
    Navigator.of(tester.element(find.byType(Switch).last)).pop();
    await tester.pumpAndSettle();
    expect(find.text('9:00 PM'), findsOneWidget);

    // 3. Journal prompts: toggle OFF -> persists false & updates row subtitle to Tắt
    await tester.ensureVisible(find.text(viStrings.profileJournalPrompts));
    await tester.pumpAndSettle();
    await tester.tap(find.text(viStrings.profileJournalPrompts));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(state.journalPromptsEnabled, isFalse);
    Navigator.of(tester.element(find.byType(Switch).last)).pop();
    await tester.pumpAndSettle();
    expect(find.text(viStrings.profileOff), findsOneWidget);

    // 3b. Experience & AI switches in SettingsScreen work & persist
    await tester.scrollUntilVisible(
      find.text('Tự động phát giọng nói AI'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(state.autoSpeakEnabled, isFalse);

    // 4. About Map of Consciousness opens Hawkins spectrum list
    await tester.ensureVisible(find.text(viStrings.profileAboutMap));
    await tester.tap(find.text(viStrings.profileAboutMap));
    await tester.pumpAndSettle();
    expect(find.text('1000'), findsOneWidget);
    expect(find.text('600'), findsOneWidget);
    Navigator.of(tester.element(find.text('1000'))).pop();
    await tester.pumpAndSettle();

    // 5. Privacy & Data opens user-friendly privacy commitments & clears local data when confirmed (no dev JSON/API jargon)
    await tester.ensureVisible(find.text(viStrings.profilePrivacy));
    await tester.tap(find.text(viStrings.profilePrivacy));
    await tester.pumpAndSettle();
    expect(find.text('Sao chép bản sao lưu (JSON)'), findsNothing);
    expect(find.text('Máy chủ API (Vercel / Render)'), findsNothing);
    expect(find.textContaining('Nhật ký & Trợ lý AI thuộc về riêng bạn'), findsOneWidget);
    expect(find.text('Xóa dữ liệu trên thiết bị'), findsOneWidget);
    await tester.tap(find.text('Xóa dữ liệu trên thiết bị'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa dữ liệu'));
    await tester.pumpAndSettle();
    expect(state.checkIns, isEmpty);
    expect(find.text('0 mục'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TodayScreen Discard button clears ALL check-ins of today while preserving earlier days',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    final today = dateKey(DateTime.now());
    final yesterday = dateKey(DateTime.now().subtract(const Duration(days: 1)));

    await state.addCheckIn(CheckIn(
      id: 'prev-day',
      date: yesterday,
      time: '10:00',
      timeOfDay: 'Morning',
      emotion: 'Joy',
      emotionEmoji: '',
      score: 540,
      triggers: const [],
      reflection: 'Yesterday stays safe',
    ));
    await state.addCheckIn(CheckIn(
      id: 'today-1',
      date: today,
      time: '08:00',
      timeOfDay: 'Morning',
      emotion: 'Fear',
      emotionEmoji: '',
      score: 100,
      triggers: const [],
      reflection: '',
    ));
    await state.addCheckIn(CheckIn(
      id: 'today-2',
      date: today,
      time: '13:00',
      timeOfDay: 'Afternoon',
      emotion: 'Courage',
      emotionEmoji: '',
      score: 200,
      triggers: const [],
      reflection: '',
    ));
    await state.addCheckIn(CheckIn(
      id: 'today-3',
      date: today,
      time: '18:00',
      timeOfDay: 'Evening',
      emotion: 'Love',
      emotionEmoji: '',
      score: 500,
      triggers: const [],
      reflection: '',
    ));

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: TodayScreen(
              onStartCheckIn: () {},
              onCloseTheDay: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(state.todayCheckIns.length, 3);
    expect(find.text('Bỏ ghi nhận'), findsOneWidget);

    // Tap Bỏ ghi nhận -> confirm Bỏ toàn bộ -> clears ALL 3 check-ins today
    await tester.ensureVisible(find.text('Bỏ ghi nhận'));
    await tester.tap(find.text('Bỏ ghi nhận'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Bỏ toàn bộ ghi nhận trong ngày?'), findsOneWidget);
    expect(
      find.textContaining('Toàn bộ 3 lần ghi nhận hôm nay sẽ được xóa sạch'),
      findsOneWidget,
    );
    await tester.tap(find.text('Bỏ toàn bộ'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(state.todayCheckIns, isEmpty);
    expect(state.checkIns.length, 1);
    expect(state.checkIns.first.id, 'prev-day');
    expect(find.text(viStrings.todayEmptyTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ProfileScreen supports avatar upload/camera sheet, persists custom photo in AppState, and resets cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    // Tiny valid 1x1 PNG encoded cleanly as Data URL
    const samplePngDataUrl =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Tap "Tải ảnh / Chụp ảnh" -> verify both Camera and File Upload options appear
    expect(find.byType(UserAvatar), findsWidgets);
    expect(find.text('VẦNG HÀO QUANG'), findsOneWidget);
    await tester.tap(find.text('Tải ảnh / Chụp ảnh'));
    await tester.pumpAndSettle();
    expect(find.text('Chụp ảnh bằng Camera'), findsOneWidget);
    expect(find.text('Tải ảnh từ thiết bị'), findsOneWidget);
    expect(find.text('Xóa ảnh hiện tại'), findsNothing);
    Navigator.of(tester.element(find.text('Chụp ảnh bằng Camera'))).pop();
    await tester.pumpAndSettle();

    // Simulate setting a custom avatar (e.g. from upload or camera) -> renders Image.memory & persists
    await state.setAvatarDataUrl(samplePngDataUrl);
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.avatarDataUrl, samplePngDataUrl);
    expect(find.byType(Image), findsWidgets);

    // Re-open avatar options sheet -> "Xóa ảnh hiện tại" now visible and resets cleanly
    await tester.tap(find.byType(UserAvatar).first);
    await tester.pumpAndSettle();
    expect(find.text('Xóa ảnh hiện tại'), findsOneWidget);
    await tester.tap(find.text('Xóa ảnh hiện tại'));
    await tester.pumpAndSettle();
    expect(state.avatarDataUrl, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HealthAiScreen history hides internal MongoDB terminology and AvatarCropDialog crops/adjusts photo cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: HealthAiScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Lịch sử').first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lịch sử trò chuyện AI'), findsOneWidget);
    expect(find.textContaining('MongoDB'), findsNothing);
    expect(find.text('Đã đồng bộ lịch sử theo từng cuộc trò chuyện'), findsOneWidget);
    Navigator.of(tester.element(find.text('Lịch sử trò chuyện AI'))).pop();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Test interactive AvatarCropDialog with real PNG bytes
    final pngBytes = UriData.parse(
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    ).contentAsBytes();

    String? croppedResult;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                croppedResult = await AvatarCropDialog.show(
                  ctx,
                  imageBytes: pngBytes,
                  vi: true,
                );
              },
              child: const Text('Open Cropper'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Cropper'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();

    expect(find.text('Chỉnh ảnh cho vừa avatar'), findsOneWidget);
    expect(find.text('Xoay 90°'), findsOneWidget);
    expect(find.text('Dùng ảnh này'), findsOneWidget);

    await tester.tap(find.text('Xoay 90°'));
    await tester.pump();
    await tester.tap(find.byTooltip('Phóng to'));
    await tester.pump();
    await tester.tap(find.text('Dùng ảnh này'));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pumpAndSettle();
    expect(croppedResult, startsWith('data:image/png;base64,'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Headers remove top LangToggle; AvatarHoverMenu reveals Language, Profile & Logout on hover',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    var profileOpened = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: TodayScreen(
              onStartCheckIn: () {},
              onCloseTheDay: () {},
              onOpenProfile: () => profileOpened++,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    // Top-right LangToggle pill is completely removed from TodayScreen header
    expect(find.byType(LangToggle), findsNothing);
    expect(find.byType(AvatarHoverMenu), findsOneWidget);

    // Hover mouse over top-right Avatar -> popup opens with Language + Profile + Sign in/Logout
    final gesture =
        await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(AvatarHoverMenu)));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Hồ sơ'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Ngôn ngữ'), findsOneWidget);
    expect(find.text('🇬🇧 EN'), findsOneWidget);
    expect(find.text('🇻🇳 VI'), findsOneWidget);

    // Switch language directly from hover popup
    await tester.tap(find.text('🇬🇧 EN'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(state.lang, Lang.en);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Tap Profile shortcut at top of hover menu
    await tester.tap(find.text('Profile'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(profileOpened, 1);

    // SettingsScreen retains its inline Language selector without top LangToggle
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(LangToggle), findsNothing);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Tiếng Việt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Friends tab searches users, manages friend requests, and renders high-score Aura Frames',
      (tester) async {
    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    var acceptedRequest = false;
    var sentToSearchUser = false;

    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-friends-token',
            'user': {
              'id': '675c11111111111111a1b2c3',
              'name': 'Hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'friendCode': 'EU-A1B2C3',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({
            'checkIns': [],
            'dailyReflections': {},
            'chatConversations': [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends' && req.method == 'GET') {
        return http.Response(
          jsonEncode({
            'myProfile': {
              'id': '675c11111111111111a1b2c3',
              'name': 'Hung',
              'avatar': '',
              'friendCode': 'EU-A1B2C3',
              'todayAverageScore': 540,
              'latestScore': 540,
              'bestScore': 540,
              'totalCheckIns': 2,
              'streak': 2,
              'hasAuraFrame': true,
              'relationship': 'self',
            },
            'friends': [
              {
                'id': 'u-high',
                'friendshipId': 'f-high',
                'name': 'An Nhien',
                'avatar': '',
                'friendCode': 'EU-600AAA',
                'todayAverageScore': 700,
                'latestScore': 700,
                'bestScore': 720,
                'latestEmotion': 'Enlightenment',
                'totalCheckIns': 9,
                'streak': 5,
                'hasAuraFrame': true,
                'relationship': 'accepted',
              },
              if (acceptedRequest)
                {
                  'id': 'u-req',
                  'friendshipId': 'f-req-1',
                  'name': 'Bao Tram',
                  'avatar': '',
                  'friendCode': 'EU-500BBB',
                  'todayAverageScore': 500,
                  'latestScore': 500,
                  'bestScore': 500,
                  'latestEmotion': 'Love',
                  'totalCheckIns': 4,
                  'streak': 3,
                  'hasAuraFrame': true,
                  'relationship': 'accepted',
                },
            ],
            'incomingRequests': acceptedRequest
                ? []
                : [
                    {
                      'id': 'u-req',
                      'friendshipId': 'f-req-1',
                      'name': 'Bao Tram',
                      'avatar': '',
                      'friendCode': 'EU-500BBB',
                      'todayAverageScore': 500,
                      'latestScore': 500,
                      'bestScore': 500,
                      'totalCheckIns': 4,
                      'streak': 3,
                      'hasAuraFrame': true,
                      'relationship': 'pending_received',
                    },
                  ],
            'outgoingRequests': sentToSearchUser
                ? [
                    {
                      'id': 'u-search',
                      'friendshipId': 'f-out-1',
                      'name': 'Minh Khoa',
                      'avatar': '',
                      'friendCode': 'EU-350CCC',
                      'todayAverageScore': 350,
                      'latestScore': 350,
                      'hasAuraFrame': true,
                      'relationship': 'pending_sent',
                    },
                  ]
                : [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/search') {
        return http.Response(
          jsonEncode({
            'results': [
              {
                'id': 'u-search',
                'name': 'Minh Khoa',
                'avatar': '',
                'friendCode': 'EU-350CCC',
                'todayAverageScore': 350,
                'latestScore': 350,
                'hasAuraFrame': true,
                'relationship': sentToSearchUser ? 'pending_sent' : 'none',
              },
            ],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/request' && req.method == 'POST') {
        sentToSearchUser = true;
        return http.Response(
          jsonEncode({'status': 'pending', 'friendshipId': 'f-out-1'}),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/respond' && req.method == 'POST') {
        acceptedRequest = true;
        return http.Response(
          jsonEncode({'ok': true, 'status': 'accepted'}),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response('{}', 404, headers: jsonHeaders);
    });

    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final api = ApiService(baseUrl: 'https://example.com', client: mockClient);
    final state = AppState(apiService: api);
    await state.load();
    await state.login(email: 'hung@example.com', password: 'password123');
    await state.loadFriends();

    expect(AuraFrameSpec.forScore(150), isNull);
    expect(AuraFrameSpec.forScore(200)?.minScore, 200);
    expect(AuraFrameSpec.forScore(350)?.minScore, 350);
    expect(AuraFrameSpec.forScore(540)?.minScore, 500);
    expect(AuraFrameSpec.forScore(600)?.minScore, 500);
    expect(AuraFrameSpec.forScore(700)?.minScore, 700);
    expect(AuraFrameSpec.forScore(1000)?.minScore, 1000);
    expect(AuraFrameSpec.forScore(1000)?.isPinnacle, isTrue);

    tester.view.physicalSize = const Size(1280, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: FriendsScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Own share ID + high-score friend leaderboard + Aura label visible right at the top (no KHUNG AURA ĐIỂM CAO on Friends)
    expect(find.text('ID: EU-A1B2C3'), findsOneWidget);
    expect(find.text('An Nhien'), findsWidgets);
    expect(find.text('KHUNG AURA ĐIỂM CAO'), findsNothing);
    expect(find.text('700'), findsOneWidget);
    expect(find.text('Hào quang Mặt trời Giác ngộ (700+)'), findsOneWidget);

    // Hovering over An Nhien's avatar opens HaloProfileHoverCard popup cleanly beside it
    final hoverGesture =
        await tester.createGesture(kind: PointerDeviceKind.mouse);
    await hoverGesture.addPointer(location: Offset.zero);
    addTearDown(hoverGesture.removePointer);
    await hoverGesture.moveTo(tester.getCenter(find.byType(HaloProfileHoverCard).first));
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('720'), findsOneWidget); // best score inside Halo hover card
    expect(find.text('6/7'), findsOneWidget); // unlocked badges count (all except 1000 pinnacle)
    await hoverGesture.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 220));

    // Incoming friend request -> scroll down & tap Accept -> moves Bao Tram into Friends list
    await tester.scrollUntilVisible(
      find.text('Chấp nhận'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Bao Tram'), findsOneWidget);
    await tester.tap(find.text('Chấp nhận'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.friends.any((f) => f.name == 'Bao Tram'), isTrue);
    await tester.scrollUntilVisible(
      find.text('Tia sáng Mặt trời Rực rỡ (500+)'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tia sáng Mặt trời Rực rỡ (500+)'), findsOneWidget);

    // Direct 1-tap Add Friend by Email / ID ("Kết bạn ngay") works cleanly
    await tester.scrollUntilVisible(
      find.text('Kết bạn ngay'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'minhkhoa@example.com');
    await tester.tap(find.text('Kết bạn ngay'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(sentToSearchUser, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Mobile BottomNav supports iPhone-style press-and-hold Liquid Glass scrubbing across tabs cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    var currentTab = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) => Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: BottomNav(
                activeIndex: currentTab,
                onTap: (idx) => setState(() => currentTab = idx),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final startCenter = tester.getCenter(find.text(viStrings.navToday));
    final friendsCenter = tester.getCenter(find.text(viStrings.navFriends));

    // Press & hold for 140ms to summon Liquid Glass lens + floating tooltip
    final gesture = await tester.startGesture(startCenter);
    await tester.pump(const Duration(milliseconds: 140));
    // While scrubbing on Today, floating glass bubble duplicates the label "Hôm nay"
    expect(find.text(viStrings.navToday), findsNWidgets(2));

    // Slide finger smoothly across tabs to Bạn bè (index 4)
    await gesture.moveTo(friendsCenter);
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text(viStrings.navFriends), findsNWidgets(2));

    // Release finger -> commits navigation to Bạn bè (index 4) and dismisses lens
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 180));
    expect(currentTab, 4);
    expect(find.text(viStrings.navFriends), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Shared Energy Pet 220+ honest gate, 500+ sunbeams, avatar sync, and auto-comfort for low-energy friends work cleanly',
      (tester) async {
    const tinyPngDataUrl =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    var avatarPushedToServer = false;
    var nurturedPet = false;
    var autoComfortSent = false;
    var manualCheerSent = false;
    var petXp = 120;

    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/me' && req.method == 'PATCH') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if ((body['avatar'] as String?) == tinyPngDataUrl) {
          avatarPushedToServer = true;
        }
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-me',
              'name': 'Hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'avatar': tinyPngDataUrl,
              'friendCode': 'EU-123C56',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/auth/me' && req.method == 'GET') {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-me',
              'name': 'Hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'avatar': '',
              'friendCode': 'EU-123C56',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/pet/nurture' && req.method == 'POST') {
        nurturedPet = true;
        petXp += 35;
        return http.Response(
          jsonEncode({
            'ok': true,
            'fed': true,
            'reason': 'FED',
            'xpGained': 35,
            'messageVi': 'Cả 2 bạn đều đạt 220+! Pet Mầm Nắng nhận +35 XP.',
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/encourage' && req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['isAuto'] == true) {
          autoComfortSent = true;
        } else if (body['kind'] == 'cheer') {
          manualCheerSent = true;
        }
        return http.Response(
          jsonEncode({
            'ok': true,
            'encouragement': {
              'id': 'enc-1',
              'friendshipId': 'f-low',
              'senderId': 'u-me',
              'recipientId': body['friendUserId'],
              'senderName': 'Hung',
              'senderAvatar': tinyPngDataUrl,
              'recipientName': 'Minh',
              'friendCode': 'EU-LOW150',
              'kind': body['kind'],
              'message': body['message'],
              'isAuto': body['isAuto'] ?? false,
              'isMine': true,
              'createdAt': DateTime.now().toIso8601String(),
            },
          }),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends' && req.method == 'GET') {
        return http.Response(
          jsonEncode({
            'myProfile': {
              'id': 'u-me',
              'name': 'Hung',
              'avatar': tinyPngDataUrl,
              'friendCode': 'EU-123C56',
              'todayAverageScore': 540,
              'hasAuraFrame': true,
              'hasSunbeams': true,
              'relationship': 'self',
            },
            'friends': [
              {
                'id': 'u-good',
                'friendshipId': 'f-good',
                'name': 'Lan Chi',
                'avatar': tinyPngDataUrl,
                'friendCode': 'EU-LAN520',
                'todayAverageScore': 520,
                'bestScore': 540,
                'totalCheckIns': 5,
                'streak': 3,
                'hasAuraFrame': true,
                'hasSunbeams': true,
                'relationship': 'accepted',
                'pet': {
                  'name': 'Mầm Nắng',
                  'xp': petXp,
                  'level': 2,
                  'stage': 'sprout',
                  'stageVi': 'Bé Mầm Năng Lượng',
                  'stageEn': 'Energy Sprout',
                  'nextLevelXp': 250,
                  'progress': 0.25,
                  'dualFedDays': 3,
                  'fedToday': nurturedPet,
                  'minRequiredScore': 220,
                  'myScore': 540,
                  'friendScore': 520,
                  'myQualified220': true,
                  'friendQualified220': true,
                  'bothQualified220': true,
                  'honestStatus': 'BOTH_QUALIFIED',
                  'dailyPotentialXp': 35,
                },
              },
              {
                'id': 'u-low',
                'friendshipId': 'f-low',
                'name': 'Minh',
                'avatar': tinyPngDataUrl,
                'friendCode': 'EU-LOW150',
                'todayAverageScore': 150,
                'bestScore': 210,
                'totalCheckIns': 2,
                'streak': 1,
                'hasAuraFrame': false,
                'hasSunbeams': false,
                'relationship': 'accepted',
                'pet': {
                  'name': 'Bé Đom Đóm',
                  'xp': 40,
                  'level': 1,
                  'stage': 'egg',
                  'stageVi': 'Trứng Ánh Sáng',
                  'stageEn': 'Luminous Egg',
                  'nextLevelXp': 100,
                  'progress': 0.4,
                  'dualFedDays': 0,
                  'fedToday': false,
                  'minRequiredScore': 220,
                  'myScore': 540,
                  'friendScore': 150,
                  'myQualified220': true,
                  'friendQualified220': false,
                  'bothQualified220': false,
                  'honestStatus': 'FRIEND_SCORE_LOW',
                  'dailyPotentialXp': 0,
                },
              },
            ],
            'incomingRequests': [],
            'outgoingRequests': [],
            'encouragements': [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({'checkIns': [], 'dailyReflections': {}}),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response('{}', 200, headers: jsonHeaders);
    });

    SharedPreferences.setMockInitialValues({
      'angel-onboarded-v1': true,
      'angel.authToken': 'jwt-avatar-pet',
      'angel.authUser': jsonEncode({
        'id': 'u-me',
        'name': 'Hung',
        'email': 'hung@example.com',
        'emailVerified': true,
        'lang': 'vi',
        'avatar': '',
        'friendCode': 'EU-123C56',
      }),
      'angel.avatarDataUrl.u-me': tinyPngDataUrl,
    });

    final state = AppState(
      apiService: ApiService(
        baseUrl: 'https://energyup-api.vercel.app',
        client: mockClient,
      ),
    );
    await state.load();
    await state.loadFriends();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify Sunbeams >= 500 and avatar reconciliation + auto-comfort on low energy
    expect(AuraFrameSpec.forScore(350)?.hasSunbeams, isFalse);
    expect(AuraFrameSpec.forScore(500)?.hasSunbeams, isTrue);
    expect(AuraFrameSpec.forScore(600)?.hasSunbeams, isTrue);
    expect(avatarPushedToServer, isTrue);
    expect(autoComfortSent, isTrue);
    expect(state.lastAutoEncouragedNames, contains('Minh'));

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: FriendsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cổ vũ bạn').first);
    await tester.pumpAndSettle();
    expect(manualCheerSent, isTrue);

    await tester.scrollUntilVisible(
      find.text('Mầm Nắng'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Mầm Nắng'), findsOneWidget);
    expect(find.text('Nuôi Pet (Chuẩn 220+)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nuôi Pet (Chuẩn 220+)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuôi Pet (Chuẩn 220+)'));
    await tester.pumpAndSettle();
    expect(nurturedPet, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '3D Chibi detects overworked frustration & worry and shows Messenger low-energy bubble in HomeShell',
      (tester) async {
    final frustratedMood = ConversationEmotionAnalyzer.analyzeTurn(
      userText: 'Mình làm việc quá nhiều tăng ca suốt nên bực tức lắm',
    );
    expect(frustratedMood, CompanionEmotion.frustrated);
    expect(frustratedMood.wireKey, 'frustrated');

    final worriedMood = ConversationEmotionAnalyzer.analyzeTurn(
      userText: 'Hôm nay mình thấy lo lắng bất an quá',
    );
    expect(worriedMood, CompanionEmotion.worried);
    expect(worriedMood.wireKey, 'worried');

    final now = DateTime.now();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();
    await tester.pump(const Duration(milliseconds: 50));
    await state.addCheckIn(
      CheckIn(
        id: 'low-msg-bubble-1',
        date: todayStr,
        time: '14:20',
        timeOfDay: 'Afternoon',
        emotion: 'Tức giận',
        emotionEmoji: '😤',
        score: 150,
        triggers: const ['Công việc'],
        reflection: 'Làm việc quá sức',
      ),
    );

    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.byType(ChibiMessengerBubble), findsOneWidget);
    expect(find.byType(MiniChibi3DIcon), findsOneWidget);
    expect(find.text('Trò chuyện ngay'), findsOneWidget);

    await tester.tap(find.text('Trò chuyện ngay'));
    await tester.pump(const Duration(milliseconds: 200));

    // Switched to AI tab (index 5) so floating Messenger bubble hides automatically
    expect(find.byType(ChibiMessengerBubble), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'High-energy shows celebratory Messenger bubble, 700+ & 1000 Pinnacle aura outshine 500+, full/firstName encouragement works, and Group Pet supports 2-10 friends cleanly',
      (tester) async {
    expect(AuraFrameSpec.forScore(600)!.minScore, 500);
    expect(AuraFrameSpec.forScore(700)!.rayCount,
        greaterThan(AuraFrameSpec.forScore(500)!.rayCount));
    expect(AuraFrameSpec.forScore(700)!.rayCount, 24);
    expect(AuraFrameSpec.forScore(500)!.rayCount, 14);
    expect(AuraFrameSpec.forScore(1000)!.isPinnacle, isTrue);
    expect(AuraFrameSpec.forScore(1000)!.rayCount, 32);
    expect(AuraFrameSpec.forScore(1000)!.rayCount,
        greaterThan(AuraFrameSpec.forScore(700)!.rayCount));

    // Encouragement naming: full name when firstName is blank (never slicing to surname "Trần"),
    // and declared firstName when provided.
    final fullNameComfort = AppState.buildLifeLovingEncouragement(
      friendName: 'Trần Quang Hưng',
      friendFirstName: '',
      kind: 'comfort',
      vi: true,
      score: 120,
      variant: 0,
    );
    expect(fullNameComfort, contains('Trần Quang Hưng ơi'));
    expect(fullNameComfort, isNot(startsWith('Trần ơi')));

    final firstNameCheer = AppState.buildLifeLovingEncouragement(
      friendName: 'Trần Quang Hưng',
      friendFirstName: 'Hưng',
      kind: 'cheer',
      vi: true,
      score: 540,
      variant: 0,
    );
    expect(firstNameCheer, contains('Hưng ơi'));
    expect(firstNameCheer, isNot(contains('Trần Quang Hưng')));

    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    var createdGroupWith3 = false;
    var nurturedGroup = false;

    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/me') {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-me',
              'name': 'Hung',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'avatar': '',
              'friendCode': 'EU-123C56',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/pet-groups' && req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final members = (body['memberUserIds'] as List?) ?? const [];
        if (members.length >= 2) createdGroupWith3 = true;
        return http.Response(
          jsonEncode({
            'ok': true,
            'petGroup': {
              'id': 'pg-1',
              'name': 'Biệt đội Ánh Sáng',
              'xp': 120,
              'level': 2,
              'stage': 'sprout',
              'stageVi': 'Bé Mầm Năng Lượng',
              'stageEn': 'Energy Sprout',
              'nextLevelXp': 250,
              'progress': 0.25,
              'dualFedDays': 2,
              'minRequiredScore': 220,
              'minMembers': 2,
              'maxMembers': 10,
              'allQualified220': true,
              'dailyPotentialXp': 40,
              'members': [
                {'id': 'u-me', 'name': 'Hung', 'score': 540, 'qualified220': true, 'isSelf': true},
                {'id': 'u-a', 'name': 'Lan Chi', 'score': 350, 'qualified220': true},
                {'id': 'u-b', 'name': 'Bao Tram', 'score': 500, 'qualified220': true},
              ],
            },
          }),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends/pet-groups/pg-1/nurture' &&
          req.method == 'POST') {
        nurturedGroup = true;
        return http.Response(
          jsonEncode({
            'ok': true,
            'fed': true,
            'reason': 'FED',
            'xpGained': 40,
            'messageVi': 'Cả nhóm 3 bạn đều đạt 220+! Pet nhận +40 XP.',
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends' && req.method == 'GET') {
        return http.Response(
          jsonEncode({
            'myProfile': {
              'id': 'u-me',
              'name': 'Hung',
              'friendCode': 'EU-123C56',
              'todayAverageScore': 540,
              'hasAuraFrame': true,
              'hasSunbeams': true,
              'relationship': 'self',
            },
            'friends': [
              {
                'id': 'u-a',
                'friendshipId': 'f-a',
                'name': 'Lan Chi',
                'friendCode': 'EU-AAA111',
                'todayAverageScore': 350,
                'hasAuraFrame': true,
                'relationship': 'accepted',
                'pet': {
                  'name': 'Mầm Nắng',
                  'xp': 120,
                  'level': 2,
                  'stage': 'sprout',
                  'stageVi': 'Bé Mầm Năng Lượng',
                  'nextLevelXp': 250,
                  'progress': 0.25,
                  'myScore': 540,
                  'friendScore': 350,
                  'myQualified220': true,
                  'friendQualified220': true,
                  'bothQualified220': true,
                },
              },
              {
                'id': 'u-b',
                'friendshipId': 'f-b',
                'name': 'Bao Tram',
                'friendCode': 'EU-BBB222',
                'todayAverageScore': 500,
                'hasAuraFrame': true,
                'relationship': 'accepted',
              },
            ],
            'incomingRequests': [],
            'outgoingRequests': [],
            'encouragements': [],
            'petGroups': createdGroupWith3
                ? [
                    {
                      'id': 'pg-1',
                      'name': 'Biệt đội Ánh Sáng',
                      'xp': nurturedGroup ? 160 : 120,
                      'level': 2,
                      'stage': 'sprout',
                      'stageVi': 'Bé Mầm Năng Lượng',
                      'nextLevelXp': 250,
                      'progress': 0.4,
                      'dualFedDays': 3,
                      'fedToday': nurturedGroup,
                      'minRequiredScore': 220,
                      'minMembers': 2,
                      'maxMembers': 10,
                      'allQualified220': true,
                      'dailyPotentialXp': 40,
                      'members': [
                        {'id': 'u-me', 'name': 'Hung', 'score': 540, 'qualified220': true, 'isSelf': true},
                        {'id': 'u-a', 'name': 'Lan Chi', 'score': 350, 'qualified220': true},
                        {'id': 'u-b', 'name': 'Bao Tram', 'score': 500, 'qualified220': true},
                      ],
                    }
                  ]
                : [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({'checkIns': [], 'dailyReflections': {}}),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response('{}', 200, headers: jsonHeaders);
    });

    final now = DateTime.now();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues({
      'angel-onboarded-v1': true,
      'angel.authToken': 'jwt-group-pet',
      'angel.authUser': jsonEncode({
        'id': 'u-me',
        'name': 'Hung',
        'email': 'hung@example.com',
        'emailVerified': true,
        'lang': 'vi',
        'friendCode': 'EU-123C56',
      }),
    });
    final state = AppState(
      apiService: ApiService(
        baseUrl: 'https://energyup-api.vercel.app',
        client: mockClient,
      ),
    );
    await state.load();
    await state.loadFriends();
    await tester.pump(const Duration(milliseconds: 50));
    await state.addCheckIn(
      CheckIn(
        id: 'high-joy-1',
        date: todayStr,
        time: '15:00',
        timeOfDay: 'Afternoon',
        emotion: 'Niềm vui',
        emotionEmoji: '😄',
        score: 540,
        triggers: const ['Gia đình'],
        reflection: 'Rất yêu đời!',
      ),
    );

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 140));

    // High energy celebration Messenger bubble appears!
    expect(find.byType(ChibiMessengerBubble), findsOneWidget);
    expect(find.text('Chia vui cùng mình'), findsOneWidget);

    // Switch to Bạn bè tab (index 6) and invite extra friend to Co-Pet (2-10 members)
    await tester.tap(find.text(viStrings.navFriends));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 260));

    await tester.scrollUntilVisible(
      find.text('Thêm bạn cùng nuôi Pet (2–10 người)'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(FriendsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Thêm bạn cùng nuôi Pet (2–10 người)'));
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.text('Mời bạn cùng nuôi Pet (2/10)'), findsOneWidget);
    await tester.tap(find.text('Bao Tram').last);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('Thêm (1)'));
    await tester.pump(const Duration(milliseconds: 260));

    expect(createdGroupWith3, isTrue);
    expect(find.text('NHÓM PET (3/10 · Tối thiểu 2)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nuôi Pet nhóm (220+)'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Nuôi Pet nhóm (220+)'));
    await tester.pump(const Duration(milliseconds: 260));
    expect(nurturedGroup, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Guest cannot use AI tab; Auth asks Username & Full name; Encouragement shows Username only; Admin Dashboard manages & tests cleanly',
      (tester) async {
    // 1. Encouragement strictly uses Username (never Full name)
    final usernameOnlyComfort = AppState.buildLifeLovingEncouragement(
      friendUsername: 'hung_99',
      friendName: 'Trần Quang Hưng',
      kind: 'comfort',
      vi: true,
      score: 120,
      variant: 0,
    );
    expect(usernameOnlyComfort, contains('hung_99 ơi'));
    expect(usernameOnlyComfort, isNot(contains('Trần Quang Hưng')));

    // 2. Guest Mode is blocked from HealthAiScreen and does not show ChibiMessengerBubble
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final guestState = AppState();
    await guestState.load();
    await guestState.continueAsGuest();

    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: guestState,
        child: const MaterialApp(home: Scaffold(body: HealthAiScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Trợ lý AI chỉ dành cho thành viên'), findsOneWidget);
    expect(find.text('Đăng nhập / Tạo tài khoản'), findsOneWidget);
    expect(find.byType(Chibi3dView), findsNothing);

    // 3. AuthScreen Register tab asks Username and Full name
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: guestState,
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Tên người dùng (Username) hoặc Email'), findsOneWidget);
    await tester.tap(find.text('Đăng ký').first);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Tên người dùng (Username)'), findsOneWidget);
    expect(find.text('Họ và tên (Full name)'), findsOneWidget);

    // 4. Admin Dashboard appears for admin role and runs Test Lab actions
    final jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    var setScoreCalled = false;
    var seedDemoCalled = false;

    final adminClient = MockClient((req) async {
      if (req.url.path == '/api/auth/me') {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-admin',
              'name': 'EnergyUp Administrator',
              'fullName': 'EnergyUp Administrator',
              'username': 'admin',
              'role': 'admin',
              'email': 'admin@energyup.app',
              'emailVerified': true,
              'lang': 'vi',
              'friendCode': 'EU-ADMIN1',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/admin/overview') {
        return http.Response(
          jsonEncode({
            'stats': {
              'totalUsers': 4,
              'verifiedUsers': 3,
              'adminUsers': 1,
              'newUsersToday': 1,
              'totalCheckIns': 18,
              'todayCheckIns': 5,
              'avgScoreAll': 420,
              'avgScoreToday': setScoreCalled ? 1000 : 540,
              'totalConversations': 6,
              'totalFriendships': 2,
              'totalPetGroups': 1,
              'totalEncouragements': 3,
            },
            'auraDistribution': {
              'under200': 1,
              'tier200': 1,
              'tier350': 0,
              'tier500': 1,
              'tier700': 0,
              'tier1000': setScoreCalled ? 1 : 0,
            },
            'users': [
              {
                'id': 'u-admin',
                'username': 'admin',
                'fullName': 'EnergyUp Administrator',
                'email': 'admin@energyup.app',
                'role': 'admin',
                'emailVerified': true,
                'friendCode': 'EU-ADMIN1',
                'totalCheckIns': 5,
                'todayAverageScore': setScoreCalled ? 1000 : 540,
              },
              {
                'id': 'u-user1',
                'username': 'hung_99',
                'fullName': 'Trần Quang Hưng',
                'email': 'hung@example.com',
                'role': 'user',
                'emailVerified': false,
                'friendCode': 'EU-123C56',
                'totalCheckIns': 2,
                'todayAverageScore': 150,
              },
            ],
            'petGroups': [
              {
                'id': 'pg-demo',
                'name': 'Biệt đội Test EnergyUp',
                'xp': 260,
                'memberCount': 3,
                'dualFedDays': 5,
                'members': ['admin', 'linh_sunny', 'minh_chill'],
              },
            ],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/admin/test/set-score' && req.method == 'POST') {
        setScoreCalled = true;
        return http.Response(
          jsonEncode({
            'ok': true,
            'score': 1000,
            'checkIn': {
              'id': 'admin-test-1000',
              'date': '2026-12-17',
              'time': '10:00',
              'timeOfDay': 'Morning',
              'emotion': 'Thuần thức',
              'emotionEmoji': '✨',
              'score': 1000,
              'triggers': ['Admin Test'],
              'reflection': 'Admin Test Lab score: 1000',
            },
          }),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/admin/test/seed-demo' && req.method == 'POST') {
        seedDemoCalled = true;
        return http.Response(
          jsonEncode({'ok': true, 'petGroupId': 'pg-demo'}),
          201,
          headers: jsonHeaders,
        );
      }
      if (req.url.path == '/api/friends') {
        return http.Response(
          jsonEncode({
            'friends': [],
            'incomingRequests': [],
            'outgoingRequests': [],
            'encouragements': [],
            'petGroups': [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response(
        jsonEncode({'checkIns': [], 'dailyReflections': {}, 'chatConversations': []}),
        200,
        headers: jsonHeaders,
      );
    });

    SharedPreferences.setMockInitialValues({
      'angel-onboarded-v1': true,
      'angel.authToken': 'jwt-admin',
      'angel.authUser': jsonEncode({
        'id': 'u-admin',
        'name': 'EnergyUp Administrator',
        'fullName': 'EnergyUp Administrator',
        'username': 'admin',
        'role': 'admin',
        'email': 'admin@energyup.app',
        'emailVerified': true,
        'lang': 'vi',
        'friendCode': 'EU-ADMIN1',
      }),
    });
    final adminState = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: adminClient),
    );
    await adminState.load();
    expect(adminState.isAdmin, isTrue);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: adminState,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 140));

    expect(find.text('Quản trị (Admin)'), findsOneWidget);
    await tester.tap(find.text('Quản trị (Admin)'));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(find.text('Dashboard Quản trị & Test'), findsOneWidget);

    final adminScrollable = find
        .descendant(
          of: find.byType(AdminDashboardScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('1000 (Đỉnh cao)'),
      250,
      scrollable: adminScrollable,
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('1000 (Đỉnh cao)'));
    await tester.pump(const Duration(milliseconds: 260));
    expect(setScoreCalled, isTrue);

    await tester.scrollUntilVisible(
      find.text('Tạo nhanh Bạn bè Demo & Nhóm Pet để Test'),
      250,
      scrollable: adminScrollable,
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('Tạo nhanh Bạn bè Demo & Nhóm Pet để Test'));
    await tester.pump(const Duration(milliseconds: 260));
    expect(seedDemoCalled, isTrue);

    await tester.scrollUntilVisible(
      find.text('@hung_99'),
      250,
      scrollable: adminScrollable,
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('@hung_99'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'CheckInFlow evaluates custom free-text states (High/Low) and supports Beta AI Face Recognition camera flow',
      (tester) async {
    // 1. Unit assertions for CustomEmotionEvaluator (High >= 200 vs Low < 200)
    // Single-word fatigue ("mệt", unaccented "met", elongated "mệtttt quááá", "hơi mệt")
    final metEval = CustomEmotionEvaluator.evaluate('mệt');
    expect(metEval.isHigh, isFalse);
    expect(metEval.score, lessThan(200));
    expect(metEval.score, equals(75));

    final metAsciiEval = CustomEmotionEvaluator.evaluate('met');
    expect(metAsciiEval.isHigh, isFalse);
    expect(metAsciiEval.score, lessThan(200));

    final metElongated = CustomEmotionEvaluator.evaluate('mệtttt quááá');
    expect(metElongated.isHigh, isFalse);
    expect(metElongated.score, lessThanOrEqualTo(75));

    final hoiMet = CustomEmotionEvaluator.evaluate('hơi mệt');
    expect(hoiMet.isHigh, isFalse);
    expect(hoiMet.score, lessThan(200));

    // Double negation vs true relief ("chưa hết mệt" = Low vs "đỡ mệt" / "hết mệt" = High)
    final chuaHetMet = CustomEmotionEvaluator.evaluate('chưa hết mệt');
    expect(chuaHetMet.isHigh, isFalse);
    expect(chuaHetMet.score, lessThan(200));

    final doMet = CustomEmotionEvaluator.evaluate('đỡ mệt rồi');
    expect(doMet.isHigh, isTrue);
    expect(doMet.score, greaterThanOrEqualTo(200));

    // Longest-phrase-first disambiguation ("buồn cười" = Joy 540 vs "buồn ngủ" = Fatigue 75)
    final buonCuoi = CustomEmotionEvaluator.evaluate('buồn cười');
    expect(buonCuoi.isHigh, isTrue);
    expect(buonCuoi.score, equals(540));

    final buonNgu = CustomEmotionEvaluator.evaluate('buồn ngủ');
    expect(buonNgu.isHigh, isFalse);
    expect(buonNgu.score, lessThan(200));

    // Negated constructive states ("không ổn", "ko ổn", "không tự tin", "mất động lực")
    for (final s in ['không ổn', 'ko ổn', 'không tự tin', 'mất động lực', 'không vui chút nào']) {
      final ev = CustomEmotionEvaluator.evaluate(s);
      expect(ev.isHigh, isFalse, reason: 'Expected "$s" to be Low (<200)');
      expect(ev.score, lessThan(200), reason: 'Expected "$s" score < 200');
    }

    // Contrastive clauses ("nhưng" both ways)
    final contrastDown =
        CustomEmotionEvaluator.evaluate('Ngoài mặt cười nhưng trong lòng buồn quá');
    expect(contrastDown.isHigh, isFalse);
    expect(contrastDown.score, lessThan(200));

    final contrastUp =
        CustomEmotionEvaluator.evaluate('Tuy hơi mệt nhưng vẫn vui và cố gắng');
    expect(contrastUp.isHigh, isTrue);
    expect(contrastUp.score, greaterThanOrEqualTo(200));

    final lowEval = CustomEmotionEvaluator.evaluate(
      'Cực kỳ mệt mỏi, kiệt sức và lo lắng deadline',
    );
    expect(lowEval.isHigh, isFalse);
    expect(lowEval.score, lessThan(200));

    final highEval = CustomEmotionEvaluator.evaluate(
      'Hôm nay nhẹ lòng, biết ơn và rất vui vẻ',
    );
    expect(highEval.isHigh, isTrue);
    expect(highEval.score, greaterThanOrEqualTo(350));

    // 2. Widget test inside CheckInFlow
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: CheckInFlow(initialTimeOfDay: 'Morning'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    // Beta AI Face Recognition card & Custom state input card both visible
    expect(find.text('Beta · Đang thử nghiệm'), findsOneWidget);
    expect(find.text('Hoặc tự ghi trạng thái của bạn'), findsOneWidget);

    // Enter single word "mệt" -> immediately rated MỨC THẤP · 75 (never 250 Bình thản!)
    await tester.enterText(
      find.byType(TextField).first,
      'mệt',
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('MỨC THẤP · 75'), findsOneWidget);

    // Enter custom low-energy state -> immediately rated MỨC THẤP (<= 150)
    await tester.enterText(
      find.byType(TextField).first,
      'Áp lực công việc và hơi lo lắng',
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('MỨC THẤP ·'), findsOneWidget);

    // Enter custom high-energy state -> immediately rated MỨC CAO
    await tester.enterText(
      find.byType(TextField).first,
      'Hôm nay nhẹ lòng và vui vẻ',
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('MỨC CAO ·'), findsOneWidget);

    // Open Beta AI Face Recognition camera dialog -> scan -> apply
    await tester.tap(find.text('Quét biểu cảm khuôn mặt · AI Face (Beta)'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('BETA · Đang thử nghiệm'), findsOneWidget);
    expect(find.text('AI Face Recognition'), findsOneWidget);

    await tester.tap(find.text('Quét biểu cảm (Beta)'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Mức Cao · 540'), findsOneWidget);

    await tester.tap(find.text('Dùng trạng thái này'));
    await tester.pumpAndSettle();
    expect(
      find.text('Cười rạng rỡ chân thực · Niềm vui · Mức Cao (540 · Chân thực 94%)'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Expanded 40 emotions & 22 life areas, greeting & low-energy friend notifications, and spacious 2-row clear-glass mobile BottomNav work cleanly',
      (tester) async {
    expect(emotions.length, greaterThanOrEqualTo(40));
    expect(triggers.length, greaterThanOrEqualTo(22));
    expect(viStrings.emotionLabel('Fatigue'), 'Mệt mỏi');
    expect(viStrings.emotionLabel('Stressed'), 'Căng thẳng');
    expect(viStrings.emotionLabel('Motivated'), 'Có động lực');
    expect(viStrings.triggerLabel('Study'), 'Học tập & Thi cử');
    expect(viStrings.triggerLabel('Sleep'), 'Giấc ngủ');
    expect(viStrings.triggerLabel('Love & Dating'), 'Tình yêu & Hẹn hò');

    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();

    // Test at realistic mobile viewport (390x844)
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 160));

    // Verify mobile 2-row BottomNav renders readable tabs with no overflow
    expect(find.byType(BottomNav), findsOneWidget);
    expect(find.text(viStrings.navToday), findsOneWidget);
    expect(find.text(viStrings.navSettings), findsOneWidget);

    // Trigger warm greeting notification -> banner appears with Ghi nhận ngay CTA
    state.triggerGreetingCheckInNotification(force: true);
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('Ghi nhận ngay'), findsAtLeastNWidgets(2));

    // Dismiss greeting and trigger low-energy friend comfort alert -> banner shows An ủi ngay -> navigates to Friends
    state.dismissBannerNotification();
    await tester.pump(const Duration(milliseconds: 100));
    state.triggerTestFriendLowNotification();
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('An ủi ngay'), findsOneWidget);
    await tester.tap(find.text('An ủi ngay'));
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byType(FriendsScreen), findsOneWidget);

    // Open Settings tab and verify new Mobile & Desktop Notifications section
    await tester.tap(
      find.descendant(of: find.byType(BottomNav), matching: find.text(viStrings.navSettings)),
    );
    await tester.pump(const Duration(milliseconds: 280));
    final settingsScroll = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Gửi thử thông báo bạn bè năng lượng thấp'),
      200,
      scrollable: settingsScroll,
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('THÔNG BÁO ĐIỆN THOẠI & MÁY TÍNH'), findsOneWidget);
    expect(find.text('Gửi thử thông báo chào hỏi'), findsOneWidget);
    expect(find.text('Gửi thử thông báo bạn bè năng lượng thấp'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Cỡ chữ (Text Size)'),
      200,
      scrollable: settingsScroll,
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Cỡ chữ (Text Size)'), findsOneWidget);
    await tester.tap(find.text('Lớn'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(state.textScale, closeTo(1.12, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TodayScreen preserves exact recorded emotion label (Mệt mỏi != Thờ ơ), InsightsScreen persists permanently across Day/Week/Month/Year, and EnergyScreen browses past days',
      (tester) async {
    final now = DateTime.now();
    final todayStr = dateKey(now);
    final yesterdayStr = dateKey(now.subtract(const Duration(days: 1)));
    final lastMonthDt = DateTime(now.year, now.month - 1, 15);
    final lastMonthStr = dateKey(lastMonthDt);

    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState(
      apiService: ApiService(baseUrl: 'https://example.com', client: _noopApiClient()),
    );
    await state.load();
    await state.continueAsGuest();

    // Add a past check-in from yesterday (Fatigue = 60) and last month (Joy = 540),
    // leaving TODAY empty first to verify Insights & Energy still show permanent history!
    await state.addCheckIn(CheckIn(
      id: 'hist-yesterday',
      date: yesterdayStr,
      time: '19:05',
      timeOfDay: 'Evening',
      emotion: 'Fatigue',
      emotionEmoji: '😮‍💨',
      score: 60,
      triggers: const ['Work'],
      reflection: '',
    ));
    await state.addCheckIn(CheckIn(
      id: 'hist-lastmonth',
      date: lastMonthStr,
      time: '09:00',
      timeOfDay: 'Morning',
      emotion: 'Joy',
      emotionEmoji: '☀️',
      score: 540,
      triggers: const ['Health'],
      reflection: '',
    ));

    // 1. InsightsScreen shows permanent history across Ngày / Tuần / Tháng / Năm even with 0 check-ins today
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: InsightsScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('Ngày'), findsOneWidget);
    expect(find.text('Tuần'), findsOneWidget);
    expect(find.text('Tháng'), findsOneWidget);
    expect(find.text('Năm'), findsOneWidget);
    expect(find.textContaining('2 lần ghi nhận đã lưu'), findsOneWidget);

    // Switch to Năm -> shows both check-ins in permanent history
    await tester.tap(find.text('Năm'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.textContaining('LỊCH SỬ BIẾN ĐỘNG (2 MỐC)'), findsOneWidget);

    // 2. EnergyScreen lets user pick previous day chip and see past Fatigue (Mệt mỏi) check-in
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: Scaffold(body: EnergyScreen(isActive: true, visitSeq: 1)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(find.text('Ngày'), findsOneWidget);
    expect(find.text('Năm'), findsOneWidget);
    final yesterdayChip = find.textContaining(yesterdayStr.substring(5));
    expect(yesterdayChip, findsOneWidget);
    await tester.tap(yesterdayChip);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.scrollUntilVisible(
      find.text('Ghi nhận ngày $yesterdayStr'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Ghi nhận ngày $yesterdayStr'), findsOneWidget);
    expect(find.text('Mệt mỏi'), findsWidgets);

    // 3. TodayScreen displays exact recorded emotion '— Mệt mỏi' (NOT '— Thờ ơ') when Fatigue (60) is logged today
    await state.addCheckIn(CheckIn(
      id: 'today-fatigue',
      date: todayStr,
      time: '19:05',
      timeOfDay: 'Afternoon',
      emotion: 'Fatigue',
      emotionEmoji: '😮‍💨',
      score: 60,
      triggers: const ['Work'],
      reflection: '',
    ));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: TodayScreen(
              onStartCheckIn: () {},
              onCloseTheDay: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('— Mệt mỏi'), findsWidgets);
    expect(find.text('— Thờ ơ'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '5s Strict Face AI catches tired->late-smile masking, non-Duchenne forced smiles, volatility, and renders 3-phase timeline UI',
      (tester) async {
    // 1. Scenario A: Tired 0–3.2s -> Sudden forced smile 3.3–5.0s ("ban đầu mệt cuối cùng cười")
    final tiredThenForcedSmile = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        if (i * 170 < 3300)
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {
              'fatigue': 0.68,
              'sadness': 0.14,
              'calm_neutral': 0.12,
              'joy': 0.02,
            },
            ear: 0.20,
            perclosHit: true,
            au12Smile: 0.04,
            au6Cheek: 0.02,
            upperFatigue: 0.65,
          )
        else
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {
              'joy': 0.58,
              'warm_smile': 0.20,
              'fatigue': 0.12,
              'calm_neutral': 0.08,
            },
            ear: 0.215,
            perclosHit: true,
            au12Smile: 0.56,
            au6Cheek: 0.06,
            upperFatigue: 0.44,
          ),
    ];
    final resMasked =
        FaceTimelineAnalyzer.evaluate5sTimeline(tiredThenForcedSmile);
    expect(resMasked.isHigh, isFalse);
    expect(resMasked.score, lessThan(200));
    expect(resMasked.emotionKey, 'Fatigue');
    expect(resMasked.authenticityStatus, 'masked_shift');
    expect(resMasked.shiftDetected, isTrue);
    expect(resMasked.authenticityScore, lessThan(60));
    expect(resMasked.timelinePhases.length, 3);
    expect(resMasked.timelinePhases.first.emotionVi, 'Mệt mỏi');
    expect(resMasked.timelinePhases.last.emotionVi, 'Cười gượng');

    // 2. Scenario B: Tired 0–1.5s -> Even a polished Duchenne smile 1.6–5.0s MUST NOT become High Energy!
    final tiredThenPolishedSmile = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        if (i * 170 < 1600)
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {
              'fatigue': 0.72,
              'sadness': 0.14,
              'calm_neutral': 0.10,
            },
            ear: 0.205,
            perclosHit: true,
            upperFatigue: 0.62,
          )
        else
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {
              'joy': 0.78,
              'warm_smile': 0.14,
              'calm_neutral': 0.06,
            },
            ear: 0.275,
            perclosHit: false,
            au12Smile: 0.62,
            au6Cheek: 0.44,
            upperFatigue: 0.05,
          ),
    ];
    final resPolishedShift =
        FaceTimelineAnalyzer.evaluate5sTimeline(tiredThenPolishedSmile);
    expect(resPolishedShift.isHigh, isFalse);
    expect(resPolishedShift.authenticityStatus, 'masked_shift');
    expect(resPolishedShift.shiftDetected, isTrue);

    // 3. Scenario C: Opening posed smile collapses into sadness/fatigue at end (mask collapse)
    final smileCollapsedToSad = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        if (i * 170 < 1800)
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {'joy': 0.62, 'warm_smile': 0.22, 'calm_neutral': 0.10},
            ear: 0.26,
            au12Smile: 0.48,
            au6Cheek: 0.28,
          )
        else
          FaceFrameObservation(
            tMs: i * 170,
            probs: const {'sadness': 0.66, 'fatigue': 0.20, 'calm_neutral': 0.10},
            ear: 0.21,
            perclosHit: true,
            upperDistress: 0.55,
            upperFatigue: 0.45,
          ),
    ];
    final resCollapsed =
        FaceTimelineAnalyzer.evaluate5sTimeline(smileCollapsedToSad);
    expect(resCollapsed.isHigh, isFalse);
    expect(resCollapsed.authenticityStatus, 'masked_shift');

    // 4. Scenario D: Mouth-only non-Duchenne forced smile throughout all 5s (AU12 high, AU6 near 0, tired eyes)
    final forcedSmileAll5s = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        FaceFrameObservation(
          tMs: i * 170,
          probs: const {'joy': 0.50, 'warm_smile': 0.24, 'fatigue': 0.12, 'calm_neutral': 0.12},
          ear: 0.215,
          perclosHit: true,
          au12Smile: 0.54,
          au6Cheek: 0.04,
          au4BrowDown: 0.24,
          upperFatigue: 0.42,
          upperDistress: 0.30,
        ),
    ];
    final resForced =
        FaceTimelineAnalyzer.evaluate5sTimeline(forcedSmileAll5s);
    expect(resForced.authenticityStatus, 'forced_smile');
    expect(resForced.forcedSmileDetected, isTrue);
    expect(resForced.isHigh, isFalse);

    // 5. Scenario E: Volatile expression switching across every second of 5s
    final volatileFrames = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        FaceFrameObservation(
          tMs: i * 170,
          probs: (i ~/ 6) == 0
              ? const {'sadness': 0.72, 'calm_neutral': 0.20}
              : (i ~/ 6) == 1
                  ? const {'joy': 0.75, 'calm_neutral': 0.18}
                  : (i ~/ 6) == 2
                      ? const {'anger': 0.70, 'calm_neutral': 0.20}
                      : (i ~/ 6) == 3
                          ? const {'joy': 0.76, 'calm_neutral': 0.16}
                          : const {'calm_neutral': 0.75, 'sadness': 0.15},
          ear: 0.25,
          au12Smile: ((i ~/ 6) == 1 || (i ~/ 6) == 3) ? 0.55 : 0.05,
          au6Cheek: ((i ~/ 6) == 1 || (i ~/ 6) == 3) ? 0.38 : 0.02,
        ),
    ];
    final resVolatile = FaceTimelineAnalyzer.evaluate5sTimeline(volatileFrames);
    expect(resVolatile.shiftDetected, isTrue);
    expect(resVolatile.authenticityScore, lessThanOrEqualTo(62));

    // 6. Scenario F: Genuine, steady Duchenne Joy across all 5 seconds
    final genuineJoy = <FaceFrameObservation>[
      for (var i = 0; i < 30; i++)
        FaceFrameObservation(
          tMs: i * 170,
          probs: const {'joy': 0.78, 'warm_smile': 0.14, 'calm_neutral': 0.05},
          ear: 0.285,
          perclosHit: false,
          au12Smile: 0.62,
          au6Cheek: 0.45,
          upperFatigue: 0.04,
          upperDistress: 0.02,
          modelAgreement: 0.94,
        ),
    ];
    final resGenuine = FaceTimelineAnalyzer.evaluate5sTimeline(genuineJoy);
    expect(resGenuine.isHigh, isTrue);
    expect(resGenuine.emotionKey, 'Joy');
    expect(resGenuine.score, 540);
    expect(resGenuine.authenticityStatus, 'authentic');
    expect(resGenuine.authenticityScore, greaterThanOrEqualTo(85));
    expect(resGenuine.shiftDetected, isFalse);
    expect(resGenuine.forcedSmileDetected, isFalse);

    // 7. Widget UI test: dialog renders strict 5s timeline + masking warning cleanly
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showFaceAiRecognitionDialog(
                  ctx,
                  vi: true,
                  s: viStrings,
                ),
                child: const Text('Open 5s Dialog'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open 5s Dialog'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Test: Mệt → Cười cuối'));
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.text('Mức Thấp · 60'), findsOneWidget);
    expect(find.text('DIỄN BIẾN BIỂU CẢM 5 GIÂY (ĐẦU → CUỐI)'), findsOneWidget);
    expect(
      find.text('Phát hiện đổi biểu cảm cuối · Che giấu năng lượng thấp'),
      findsOneWidget,
    );
    expect(find.textContaining('Độ chân thực'), findsOneWidget);
    expect(find.textContaining('Mí nặng (PERCLOS)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'AuthScreen Remember Account checkbox persists credentials across logout/reload and clears when unchecked',
      (tester) async {
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});

    final mockClient = MockClient((req) async {
      final headers = {'content-type': 'application/json; charset=utf-8'};
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-remember-test',
            'user': {
              'id': 'u-rem',
              'name': 'Trần Quang Hưng',
              'fullName': 'Trần Quang Hưng',
              'username': 'hung',
              'role': 'user',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'friendCode': 'EU-REM123',
            },
          }),
          200,
          headers: headers,
        );
      }
      return http.Response(
        jsonEncode({
          'checkIns': [],
          'dailyReflections': {},
          'chatConversations': [],
          'friends': [],
          'incomingRequests': [],
          'outgoingRequests': [],
          'encouragements': [],
          'petGroups': [],
        }),
        200,
        headers: headers,
      );
    });

    final state1 = AppState(
      apiService: ApiService(
        baseUrl: 'https://energyup-api.vercel.app',
        client: mockClient,
      ),
    );
    await state1.load();

    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state1,
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text('Ghi nhớ tài khoản cho lần đăng nhập sau'),
      findsOneWidget,
    );
    final checkboxFinder = find.byKey(const Key('remember_account_checkbox'));
    expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);

    // Fill identifier & password and tick Remember Account
    await tester.enterText(find.byType(TextFormField).at(0), 'hung');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(checkboxFinder);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);

    await tester.tap(find.text('Đăng nhập').last);
    await tester.pump(const Duration(milliseconds: 250));

    expect(state1.isAuthenticated, isTrue);
    expect(state1.rememberMe, isTrue);
    expect(state1.rememberedIdentifier, 'hung');
    expect(state1.rememberedPassword, 'secret123');

    // Logout and mount a fresh AppState + AuthScreen -> credentials stay pre-filled!
    await state1.logout();
    final state2 = AppState(
      apiService: ApiService(
        baseUrl: 'https://energyup-api.vercel.app',
        client: mockClient,
      ),
    );
    await state2.load();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state2,
        child: const MaterialApp(home: AuthScreen(key: ValueKey('auth_2'))),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);
    expect(find.text('hung'), findsOneWidget);
    expect(find.text('secret123'), findsOneWidget);

    // Uncheck Remember Account and sign in -> clears saved credentials
    await tester.tap(checkboxFinder);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);

    await tester.ensureVisible(find.text('Đăng nhập').last);
    await tester.tap(find.text('Đăng nhập').last);
    await tester.pump(const Duration(milliseconds: 500));

    expect(state2.rememberMe, isFalse);
    expect(state2.rememberedIdentifier, isEmpty);
    expect(state2.rememberedPassword, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Shared & Group Energy Pet cards display daily nurture streak, milestone XP bonus tiers, and progress cleanly',
      (tester) async {
    const petWith7DayStreak = SharedEnergyPet(
      name: 'Mầm Nắng',
      xp: 310,
      level: 3,
      stage: 'fox',
      stageVi: 'Cáo Nắng Tích Cực',
      stageEn: 'Radiant Fox',
      nextLevelXp: 500,
      progress: 0.24,
      dualFedDays: 7,
      streakDays: 7,
      bestStreak: 10,
      nextStreakDays: 8,
      streakBonusXp: 25,
      baseDailyXp: 35,
      nextMilestoneDays: 14,
      nextMilestoneBonusXp: 45,
      myScore: 540,
      friendScore: 500,
      myQualified220: true,
      friendQualified220: true,
      bothQualified220: true,
      dailyPotentialXp: 60,
    );
    const friendWithPet = FriendProfile(
      id: 'f-streak',
      name: 'An Nhiên',
      friendCode: 'EU-STRK07',
      todayAverageScore: 500,
      pet: petWith7DayStreak,
    );

    const groupWith3DayStreak = GroupEnergyPet(
      id: 'g-streak',
      name: 'Nhóm Nắng',
      xp: 160,
      level: 2,
      stage: 'sprout',
      stageVi: 'Bé Mầm Năng Lượng',
      stageEn: 'Energy Sprout',
      nextLevelXp: 250,
      progress: 0.4,
      dualFedDays: 3,
      streakDays: 3,
      bestStreak: 3,
      nextStreakDays: 4,
      streakBonusXp: 10,
      baseDailyXp: 30,
      nextMilestoneDays: 7,
      nextMilestoneBonusXp: 25,
      allQualified220: true,
      dailyPotentialXp: 40,
      members: [
        PetGroupMember(id: 'u1', name: 'Hưng', score: 540, qualified220: true, isSelf: true),
        PetGroupMember(id: 'u2', name: 'An Nhiên', score: 500, qualified220: true),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SharedEnergyPetCard(
                  friend: friendWithPet,
                  myAvatar: '',
                  myName: 'Hưng',
                  myScore: 540,
                  vi: true,
                  onNurture: () {},
                  onRename: () {},
                ),
                GroupEnergyPetCard(
                  group: groupWith3DayStreak,
                  vi: true,
                  onNurture: () {},
                  onRename: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Streak nuôi Pet: 7 ngày'), findsOneWidget);
    expect(find.text('(Kỷ lục 10)'), findsOneWidget);
    expect(find.text('Lửa Rực Cháy 7+'), findsOneWidget);
    expect(find.text('⏳ Giữ lửa hôm nay!'), findsWidgets);
    expect(find.text('+25 XP'), findsOneWidget);
    expect(find.text('✓ 3ng +10 XP'), findsWidgets);
    expect(find.text('✓ 7ng +25 XP'), findsOneWidget);
    expect(find.textContaining('Còn 7 ngày liên tiếp nữa đạt mốc 14 ngày (+45 XP/ngày)'), findsOneWidget);

    expect(find.text('Streak nuôi Pet: 3 ngày'), findsOneWidget);
    expect(find.text('Lửa Ấm Áp 3+'), findsOneWidget);
    expect(find.text('+10 XP'), findsOneWidget);
    expect(find.textContaining('Còn 4 ngày liên tiếp nữa đạt mốc 7 ngày (+25 XP/ngày)'), findsOneWidget);

    // Tap the 7-day Streak banner -> opens TikTok-style Streak Celebration & Roadmap dialog
    await tester.tap(find.text('Streak nuôi Pet: 7 ngày'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('7 NGÀY STREAK!'), findsOneWidget);
    expect(find.text('Tuyệt vời!'), findsOneWidget);

    await tester.tap(find.text('Tuyệt vời!'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('7 NGÀY STREAK!'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SettingsScreen houses Face AI Calibration dialog and persists calibrated state cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues(_mockMemberPrefs());
    final state = AppState(
      apiService: ApiService(
        baseUrl: 'https://energyup-api.vercel.app',
        client: _noopApiClient(),
      ),
    );
    await state.load();
    expect(state.faceCalibrated, isFalse);

    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final calibRow = find.text('Hiệu chuẩn khuôn mặt (AI Face)');
    await tester.scrollUntilVisible(calibRow, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(calibRow);
    await tester.pump(const Duration(milliseconds: 150));
    expect(calibRow, findsOneWidget);
    expect(find.text('Chưa hiệu chuẩn'), findsOneWidget);

    await tester.tap(calibRow);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Hiệu chuẩn chuyên sâu (7s)'), findsOneWidget);
    await tester.tap(find.text('Hiệu chuẩn chuyên sâu (7s)'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(state.faceCalibrated, isTrue);
    expect(find.textContaining('Đã lưu hồ sơ khuôn mặt gốc thành công'), findsOneWidget);

    // Reset calibration from Settings dialog
    await tester.tap(find.text('Xóa hiệu chuẩn'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(state.faceCalibrated, isFalse);

    await tester.tap(find.text('Đóng'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
  });
}

Map<String, Object> _mockMemberPrefs() => {
      'angel-onboarded-v1': true,
      'angel.authToken': 'jwt-member-test',
      'angel.authUser': jsonEncode({
        'id': 'u-member',
        'name': 'Trần Quang Hưng',
        'fullName': 'Trần Quang Hưng',
        'username': 'hung',
        'role': 'user',
        'email': 'hung@example.com',
        'emailVerified': true,
        'lang': 'vi',
        'friendCode': 'EU-123C56',
      }),
    };

MockClient _noopApiClient() => MockClient((req) async {
      final headers = {'content-type': 'application/json; charset=utf-8'};
      if (req.url.path == '/api/auth/me') {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-member',
              'name': 'Trần Quang Hưng',
              'fullName': 'Trần Quang Hưng',
              'username': 'hung',
              'role': 'user',
              'email': 'hung@example.com',
              'emailVerified': true,
              'lang': 'vi',
              'friendCode': 'EU-123C56',
            },
          }),
          200,
          headers: headers,
        );
      }
      return http.Response(
        jsonEncode({
          'checkIns': [],
          'dailyReflections': {},
          'chatConversations': [],
          'friends': [],
          'incomingRequests': [],
          'outgoingRequests': [],
          'encouragements': [],
          'petGroups': [],
        }),
        200,
        headers: headers,
      );
    });

class _FakeHandsFreeVoiceService extends VoiceService {
  int startCount = 0;
  int speakCount = 0;
  bool _fakeListening = false;
  bool _fakeSpeaking = false;
  ValueChanged<String>? _onFinal;
  ValueChanged<String>? _onError;
  ValueChanged<String>? _onErrorCode;
  VoidCallback? _speakOnDone;

  @override
  bool get isListening => _fakeListening;

  @override
  bool get isSpeaking => _fakeSpeaking;

  @override
  bool get isProcessingSpeech => false;

  @override
  String get liveTranscript => '';

  @override
  double get inputLevel => 0.0;

  @override
  void unlockAudio() {}

  @override
  Future<bool> startListening({
    required bool isVi,
    required ValueChanged<String> onResult,
    required ValueChanged<String> onFinal,
    required ValueChanged<String> onError,
    ValueChanged<String>? onErrorCode,
  }) async {
    startCount++;
    _fakeListening = true;
    _onFinal = onFinal;
    _onError = onError;
    _onErrorCode = onErrorCode;
    onListeningStateChanged?.call();
    return true;
  }

  void emitTransientNoSpeech() {
    _fakeListening = false;
    onListeningStateChanged?.call();
    _onErrorCode?.call('no-speech');
    _onError?.call('no-speech');
  }

  void emitSpokenSentence(String text) {
    _fakeListening = false;
    onListeningStateChanged?.call();
    _onFinal?.call(text);
  }

  @override
  Future<void> speak(
    String text, {
    required bool isVi,
    VoidCallback? onDone,
  }) async {
    speakCount++;
    _fakeSpeaking = true;
    _speakOnDone = onDone;
    onSpeakingStateChanged?.call();
  }

  void finishSpeaking() {
    _fakeSpeaking = false;
    onSpeakingStateChanged?.call();
    onSpeakingFinished?.call();
    _speakOnDone?.call();
    _speakOnDone = null;
  }

  @override
  Future<void> stopListening({bool submit = true}) async {
    _fakeListening = false;
    onListeningStateChanged?.call();
  }

  @override
  Future<void> stopSpeaking() async {
    _fakeSpeaking = false;
    onSpeakingStateChanged?.call();
  }

  @override
  void dispose() {}
}
