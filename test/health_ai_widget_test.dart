import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:angel/i18n/strings.dart';
import 'package:angel/screens/auth_screen.dart';
import 'package:angel/screens/health_ai_screen.dart';
import 'package:angel/screens/home_shell.dart';
import 'package:angel/screens/onboarding_screen.dart';
import 'package:angel/services/rag_service.dart';
import 'package:angel/services/voice_service.dart';
import 'package:angel/state/app_state.dart';
import 'package:angel/widgets/bottom_nav.dart';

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
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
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
    expect(tapped, 6);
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
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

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
      viStrings.navInsights,
      viStrings.navJourney,
      viStrings.navHealthAi,
      viStrings.navProfile,
    ]) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.takeException(), isNull);
    }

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
    SharedPreferences.setMockInitialValues({'angel-onboarded-v1': true});
    final state = AppState();
    await state.load();
    await state.continueAsGuest();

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

    // Switch through Energy (split dashboard) & HealthAi (split companion studio)
    for (final label in [
      viStrings.navEnergy,
      viStrings.navInsights,
      viStrings.navJourney,
      viStrings.navProfile,
      viStrings.navHealthAi,
    ]) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.takeException(), isNull);
    }

    expect(find.text('Trò chuyện cùng Bác sĩ của bạn'), findsOneWidget);
  });
}
