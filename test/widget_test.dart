import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:angel/models/auth_user.dart';
import 'package:angel/models/hawkins.dart';
import 'package:angel/models/check_in.dart';
import 'package:angel/services/api_service.dart';
import 'package:angel/state/app_state.dart';

void main() {
  test('getLevelForScore maps scores to the correct Hawkins level', () {
    expect(getLevelForScore(200).name, 'Courage');
    expect(getLevelForScore(199).name, 'Pride');
    expect(getLevelForScore(1000).name, 'Pure Consciousness');
    expect(getLevelForScore(20).name, 'Shame');
  });

  test('snapToScale snaps to the nearest defined level', () {
    expect(snapToScale(205), 200);
    expect(snapToScale(0), 20);
  });

  test('getDailyEnergy blends average and latest check-in', () {
    final checkIns = [
      const CheckIn(
        id: '1', date: '2026-06-14', time: '09:00', timeOfDay: 'Morning',
        emotion: 'Fear', emotionEmoji: '😨', score: 100, triggers: [], reflection: '',
      ),
      const CheckIn(
        id: '2', date: '2026-06-14', time: '20:00', timeOfDay: 'Evening',
        emotion: 'Courage', emotionEmoji: '🌱', score: 300, triggers: [], reflection: '',
      ),
    ];
    // avg = 200, last = 300 -> 200*0.55 + 300*0.45 = 245
    expect(getDailyEnergy(checkIns), 245);
  });

  test('AuthUser serializes and deserializes cleanly', () {
    final user = AuthUser(
      id: 'u1',
      name: 'Minh Anh',
      email: 'minhanh@example.com',
      lang: 'vi',
      createdAt: DateTime.utc(2026, 6, 1),
    );
    final decoded = AuthUser.fromJson(user.toJson());
    expect(decoded.id, 'u1');
    expect(decoded.name, 'Minh Anh');
    expect(decoded.email, 'minhanh@example.com');
    expect(decoded.lang, 'vi');
  });

  test('AppState login, cloud sync, check-in persistence, and logout work without breaking check-ins', () async {
    SharedPreferences.setMockInitialValues({});

    final syncedCheckIns = <Map<String, dynamic>>[
      const CheckIn(
        id: 'cloud-1',
        date: '2026-06-14',
        time: '08:30',
        timeOfDay: 'Morning',
        emotion: 'Peace',
        emotionEmoji: '🕊️',
        score: 600,
        triggers: ['Rest'],
        reflection: 'Calm morning',
      ).toJson(),
    ];

    const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-test-token',
            'user': {
              'id': 'user-42',
              'name': 'Hung',
              'email': 'hung@example.com',
              'lang': 'vi',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({
            'checkIns': syncedCheckIns,
            'dailyReflections': {'2026-06-14': 'Grateful today'},
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/check-ins') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        syncedCheckIns.add(body);
        return http.Response(
          jsonEncode({'checkIn': body}),
          201,
          headers: jsonHeaders,
        );
      }
      return http.Response(
        jsonEncode({'error': 'Not found'}),
        404,
        headers: jsonHeaders,
      );
    });

    final api = ApiService(baseUrl: 'http://localhost:3000', client: mockClient);
    final state = AppState(apiService: api);
    await state.load();
    expect(state.isAuthenticated, isFalse);

    await state.login(email: 'hung@example.com', password: 'password123');
    expect(state.isAuthenticated, isTrue);
    expect(state.user?.name, 'Hung');
    expect(state.checkIns.length, 1);
    expect(state.dailyReflections['2026-06-14'], 'Grateful today');

    await state.addCheckIn(
      const CheckIn(
        id: 'local-2',
        date: '2026-06-15',
        time: '09:00',
        timeOfDay: 'Morning',
        emotion: 'Joy',
        emotionEmoji: '✨',
        score: 540,
        triggers: ['Work'],
        reflection: 'Great start',
      ),
    );
    expect(state.checkIns.length, 2);

    await state.logout();
    expect(state.isAuthenticated, isFalse);
    expect(state.checkIns, isEmpty);
  });

  test('Email registration requires link verification and Phone OTP signs in', () async {
    SharedPreferences.setMockInitialValues({});
    const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    var emailVerified = false;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/register') {
        return http.Response(
          jsonEncode({
            'requiresEmailVerification': true,
            'email': 'newuser@example.com',
            'delivery': 'console',
            'message': 'Please verify your email',
            'devVerificationLink': 'http://localhost:3000/api/auth/verify-email?token=abc123',
          }),
          201,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/auth/verify-email') {
        emailVerified = true;
        return http.Response(
          jsonEncode({'verified': true, 'email': 'newuser@example.com'}),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/auth/phone/request-otp') {
        return http.Response(
          jsonEncode({
            'phone': '+84912345678',
            'expiresInSeconds': 300,
            'delivery': 'console',
            'devOtp': '654321',
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/auth/phone/verify-otp') {
        return http.Response(
          jsonEncode({
            'token': 'jwt-phone-token',
            'user': {
              'id': 'phone-user-1',
              'name': 'Quang Hung',
              'phone': '+84912345678',
              'phoneVerified': true,
              'lang': 'vi',
            },
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({'checkIns': [], 'dailyReflections': {}}),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response(jsonEncode({'error': 'Not found'}), 404, headers: jsonHeaders);
    });

    final api = ApiService(baseUrl: 'http://10.0.2.2:3000', client: mockClient);
    final state = AppState(apiService: api);
    await state.load();

    // 1. Email register -> requires link verification (not logged in yet)
    final reg = await state.register(
      name: 'New User',
      email: 'newuser@example.com',
      password: 'password123',
    );
    expect(reg.requiresEmailVerification, isTrue);
    expect(reg.devVerificationLink, isNotNull);
    expect(state.isAuthenticated, isFalse);

    await state.verifyEmailByUrl(reg.devVerificationLink!);
    expect(emailVerified, isTrue);

    // 2. Phone OTP request + verify -> logged in with phone user
    final otpReq = await state.requestPhoneOtp(
      phone: '0912345678',
      isRegister: true,
      name: 'Quang Hung',
    );
    expect(otpReq.phone, '+84912345678');
    expect(otpReq.devOtp, '654321');

    await state.verifyPhoneOtp(phone: otpReq.phone, otp: otpReq.devOtp!);
    expect(state.isAuthenticated, isTrue);
    expect(state.user?.phone, '+84912345678');
    expect(state.user?.phoneVerified, isTrue);
    expect(state.user?.contactLabel, '+84912345678');
  });
}
