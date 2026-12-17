import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/admin_models.dart';
import '../models/auth_user.dart';
import '../models/chat_conversation.dart';
import '../models/check_in.dart';
import '../models/friend_profile.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final String? email;

  const ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.email,
  });

  @override
  String toString() => message;
}

class AuthResult {
  final String token;
  final AuthUser user;

  const AuthResult({required this.token, required this.user});
}

class EmailRegisterResult {
  final bool requiresEmailVerification;
  final String email;
  final String message;
  final String? delivery;
  final String? devVerificationLink;
  final AuthResult? authResult;

  const EmailRegisterResult({
    required this.requiresEmailVerification,
    required this.email,
    required this.message,
    this.delivery,
    this.devVerificationLink,
    this.authResult,
  });
}

class PhoneOtpRequestResult {
  final String phone;
  final int expiresInSeconds;
  final String delivery;
  final String? devOtp;

  const PhoneOtpRequestResult({
    required this.phone,
    required this.expiresInSeconds,
    required this.delivery,
    this.devOtp,
  });
}

class CloudData {
  final List<CheckIn> checkIns;
  final Map<String, String> dailyReflections;
  final List<ChatConversation> chatConversations;

  const CloudData({
    required this.checkIns,
    required this.dailyReflections,
    this.chatConversations = const [],
  });
}

/// REST client talking to the EnergyUp Node.js + MongoDB Atlas backend.
class ApiService {
  static const _timeout = Duration(seconds: 15);

  String baseUrl;
  final http.Client _client;

  ApiService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> _headers([String? token]) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _request(
    Future<http.Response> Function() send,
  ) async {
    http.Response res;
    try {
      res = await send().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Connection timed out. Please check your server URL.');
    } catch (_) {
      throw ApiException('Unable to reach server ($baseUrl).');
    }

    Map<String, dynamic> body = {};
    if (res.bodyBytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          body = decoded;
        }
      } catch (_) {
        // Non-JSON response body
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }

    final errorMessage = (body['error'] as String?) ??
        'Request failed with status ${res.statusCode}';
    throw ApiException(
      errorMessage,
      statusCode: res.statusCode,
      code: body['code'] as String?,
      email: body['email'] as String?,
    );
  }

  /// Registers with username + fullName + email + password; backend sends a verification link.
  Future<EmailRegisterResult> register({
    required String name,
    String? username,
    String? fullName,
    String? firstName,
    required String email,
    required String password,
    required String lang,
  }) async {
    final resolvedFullName =
        (fullName != null && fullName.trim().isNotEmpty) ? fullName.trim() : name.trim();
    final resolvedUsername =
        (username != null && username.trim().isNotEmpty)
            ? username.trim()
            : ((firstName != null && firstName.trim().isNotEmpty)
                ? firstName.trim()
                : resolvedFullName);
    final data = await _request(
      () => _client.post(
        _uri('/api/auth/register'),
        headers: _headers(),
        body: jsonEncode({
          'name': resolvedFullName,
          'fullName': resolvedFullName,
          'username': resolvedUsername,
          'firstName': resolvedUsername,
          'email': email,
          'password': password,
          'lang': lang,
        }),
      ),
    );

    final requiresVerify = (data['requiresEmailVerification'] as bool?) ?? false;
    AuthResult? authResult;
    if (!requiresVerify && data['token'] is String && data['user'] is Map<String, dynamic>) {
      authResult = AuthResult(
        token: data['token'] as String,
        user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    }

    return EmailRegisterResult(
      requiresEmailVerification: requiresVerify,
      email: (data['email'] as String?) ?? email,
      message: (data['message'] as String?) ?? '',
      delivery: data['delivery'] as String?,
      devVerificationLink: data['devVerificationLink'] as String?,
      authResult: authResult,
    );
  }

  Future<EmailRegisterResult> resendVerificationEmail({
    required String email,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/auth/resend-verification'),
        headers: _headers(),
        body: jsonEncode({'email': email}),
      ),
    );
    return EmailRegisterResult(
      requiresEmailVerification: (data['requiresEmailVerification'] as bool?) ?? true,
      email: (data['email'] as String?) ?? email,
      message: (data['message'] as String?) ?? '',
      delivery: data['delivery'] as String?,
      devVerificationLink: data['devVerificationLink'] as String?,
    );
  }

  /// Calls the verification link directly (supports both localhost and Cloud APIs).
  Future<void> verifyEmailByUrl(String verificationUrl) async {
    final uri = Uri.parse(verificationUrl);
    final baseUri = Uri.parse(baseUrl);
    final query = <String, String>{
      ...uri.queryParameters,
      'format': 'json',
    };
    final targetUri = (uri.host == baseUri.host && uri.scheme == baseUri.scheme)
        ? uri.replace(queryParameters: query)
        : Uri(
            scheme: baseUri.scheme,
            host: baseUri.host,
            port: baseUri.hasPort ? baseUri.port : null,
            path: uri.path,
            queryParameters: query,
          );
    await _request(
      () => _client.get(targetUri, headers: _headers()),
    );
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final id = email.trim();
    final data = await _request(
      () => _client.post(
        _uri('/api/auth/login'),
        headers: _headers(),
        body: jsonEncode({
          'identifier': id,
          'email': id,
          'username': id,
          'password': password,
        }),
      ),
    );
    return AuthResult(
      token: data['token'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<PhoneOtpRequestResult> requestPhoneOtp({
    required String phone,
    required bool isRegister,
    String? name,
    required String lang,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/auth/phone/request-otp'),
        headers: _headers(),
        body: jsonEncode({
          'phone': phone,
          'mode': isRegister ? 'register' : 'login',
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          'lang': lang,
        }),
      ),
    );
    return PhoneOtpRequestResult(
      phone: (data['phone'] as String?) ?? phone,
      expiresInSeconds: (data['expiresInSeconds'] as int?) ?? 300,
      delivery: (data['delivery'] as String?) ?? 'console',
      devOtp: data['devOtp'] as String?,
    );
  }

  Future<AuthResult> verifyPhoneOtp({
    required String phone,
    required String otp,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/auth/phone/verify-otp'),
        headers: _headers(),
        body: jsonEncode({
          'phone': phone,
          'otp': otp,
        }),
      ),
    );
    return AuthResult(
      token: data['token'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthUser> fetchMe(String token) async {
    final data = await _request(
      () => _client.get(
        _uri('/api/auth/me'),
        headers: _headers(token),
      ),
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<AuthUser> updateProfile(
    String token, {
    String? name,
    String? username,
    String? fullName,
    String? firstName,
    String? lang,
    String? avatar,
    bool? shareScore,
  }) async {
    final data = await _request(
      () => _client.patch(
        _uri('/api/auth/me'),
        headers: _headers(token),
        body: jsonEncode({
          if (name != null) 'name': name,
          if (fullName != null) 'fullName': fullName,
          if (username != null) 'username': username,
          if (firstName != null) 'firstName': firstName,
          if (lang != null) 'lang': lang,
          if (avatar != null) 'avatar': avatar,
          if (shareScore != null) 'shareScore': shareScore,
        }),
      ),
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<CloudData> syncCloudData(
    String token, {
    required List<CheckIn> checkIns,
    required Map<String, String> dailyReflections,
    List<ChatConversation> chatConversations = const [],
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/sync'),
        headers: _headers(token),
        body: jsonEncode({
          'checkIns': checkIns.map((c) => c.toJson()).toList(),
          'dailyReflections': dailyReflections,
          'chatConversations':
              chatConversations.map((c) => c.toJson()).toList(),
        }),
      ),
    );
    return _parseCloudData(data);
  }

  Future<void> upsertCheckIn(String token, CheckIn checkIn) async {
    await _request(
      () => _client.post(
        _uri('/api/check-ins'),
        headers: _headers(token),
        body: jsonEncode(checkIn.toJson()),
      ),
    );
  }

  Future<void> deleteCheckIn(String token, String checkInId) async {
    await _request(
      () => _client.delete(
        _uri('/api/check-ins/${Uri.encodeComponent(checkInId)}'),
        headers: _headers(token),
      ),
    );
  }

  Future<void> saveDailyReflection(
    String token, {
    required String date,
    required String text,
  }) async {
    await _request(
      () => _client.put(
        _uri('/api/daily-reflections/${Uri.encodeComponent(date)}'),
        headers: _headers(token),
        body: jsonEncode({'text': text}),
      ),
    );
  }

  Future<void> deleteDailyReflection(String token, String date) async {
    await _request(
      () => _client.delete(
        _uri('/api/daily-reflections/${Uri.encodeComponent(date)}'),
        headers: _headers(token),
      ),
    );
  }

  Future<List<ChatConversation>> fetchChatConversations(String token) async {
    final data = await _request(
      () => _client.get(
        _uri('/api/chat-conversations'),
        headers: _headers(token),
      ),
    );
    final raw = (data['conversations'] as List?) ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ChatConversation.fromJson)
        .where((c) => c.id.isNotEmpty)
        .toList();
  }

  Future<ChatConversation> upsertChatConversation(
    String token,
    ChatConversation conversation,
  ) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/chat-conversations'),
        headers: _headers(token),
        body: jsonEncode(conversation.toJson()),
      ),
    );
    final raw = data['conversation'];
    if (raw is Map<String, dynamic>) {
      return ChatConversation.fromJson(raw);
    }
    return conversation;
  }

  Future<void> deleteChatConversation(
    String token,
    String conversationId,
  ) async {
    await _request(
      () => _client.delete(
        _uri('/api/chat-conversations/${Uri.encodeComponent(conversationId)}'),
        headers: _headers(token),
      ),
    );
  }

  Future<FriendsOverview> fetchFriends(
    String token, {
    required String today,
  }) async {
    final uri = _uri('/api/friends').replace(queryParameters: {'today': today});
    final data = await _request(
      () => _client.get(uri, headers: _headers(token)),
    );
    return FriendsOverview.fromJson(data);
  }

  Future<List<FriendProfile>> searchUsers(
    String token, {
    required String query,
    required String today,
  }) async {
    final uri = _uri('/api/friends/search').replace(
      queryParameters: {'q': query, 'today': today},
    );
    final data = await _request(
      () => _client.get(uri, headers: _headers(token)),
    );
    final raw = (data['results'] as List?) ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(FriendProfile.fromJson)
        .toList();
  }

  Future<String> sendFriendRequest(
    String token, {
    String? targetUserId,
    String? identifier,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/request'),
        headers: _headers(token),
        body: jsonEncode({
          if (targetUserId != null && targetUserId.isNotEmpty)
            'targetUserId': targetUserId,
          if (identifier != null && identifier.trim().isNotEmpty)
            'identifier': identifier.trim(),
        }),
      ),
    );
    return (data['status'] as String?) ?? 'pending';
  }

  Future<void> respondFriendRequest(
    String token, {
    required String friendshipId,
    required bool accept,
  }) async {
    await _request(
      () => _client.post(
        _uri('/api/friends/respond'),
        headers: _headers(token),
        body: jsonEncode({
          'friendshipId': friendshipId,
          'action': accept ? 'accept' : 'decline',
        }),
      ),
    );
  }

  Future<void> removeFriend(String token, String friendUserId) async {
    await _request(
      () => _client.delete(
        _uri('/api/friends/${Uri.encodeComponent(friendUserId)}'),
        headers: _headers(token),
      ),
    );
  }

  Future<PetNurtureResult> nurtureSharedPet(
    String token, {
    required String friendUserId,
    String? petName,
    required String today,
    bool renameOnly = false,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/pet/nurture'),
        headers: _headers(token),
        body: jsonEncode({
          'friendUserId': friendUserId,
          if (petName != null && petName.trim().isNotEmpty)
            'petName': petName.trim(),
          'today': today,
          if (renameOnly) 'renameOnly': true,
        }),
      ),
    );
    return PetNurtureResult.fromJson(data);
  }

  Future<FriendEncouragement?> encourageFriend(
    String token, {
    required String friendUserId,
    required String kind,
    String? message,
    bool isAuto = false,
    required String today,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/encourage'),
        headers: _headers(token),
        body: jsonEncode({
          'friendUserId': friendUserId,
          'kind': kind,
          if (message != null && message.trim().isNotEmpty)
            'message': message.trim(),
          'isAuto': isAuto,
          'today': today,
        }),
      ),
    );
    final raw = data['encouragement'];
    if (raw is Map<String, dynamic>) {
      return FriendEncouragement.fromJson(raw);
    }
    return null;
  }

  Future<GroupEnergyPet?> createPetGroup(
    String token, {
    required List<String> memberUserIds,
    String? name,
    String? seedFriendUserId,
    required String today,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/pet-groups'),
        headers: _headers(token),
        body: jsonEncode({
          'memberUserIds': memberUserIds,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          if (seedFriendUserId != null && seedFriendUserId.isNotEmpty)
            'seedFriendUserId': seedFriendUserId,
          'today': today,
        }),
      ),
    );
    final raw = data['petGroup'];
    return raw is Map<String, dynamic> ? GroupEnergyPet.fromJson(raw) : null;
  }

  Future<GroupEnergyPet?> addMembersToPetGroup(
    String token, {
    required String groupId,
    required List<String> memberUserIds,
    required String today,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/pet-groups/${Uri.encodeComponent(groupId)}/members'),
        headers: _headers(token),
        body: jsonEncode({
          'memberUserIds': memberUserIds,
          'today': today,
        }),
      ),
    );
    final raw = data['petGroup'];
    return raw is Map<String, dynamic> ? GroupEnergyPet.fromJson(raw) : null;
  }

  Future<GroupEnergyPet?> removeMemberFromPetGroup(
    String token, {
    required String groupId,
    required String memberId,
  }) async {
    final data = await _request(
      () => _client.delete(
        _uri(
          '/api/friends/pet-groups/${Uri.encodeComponent(groupId)}/members/${Uri.encodeComponent(memberId)}',
        ),
        headers: _headers(token),
      ),
    );
    final raw = data['petGroup'];
    return raw is Map<String, dynamic> ? GroupEnergyPet.fromJson(raw) : null;
  }

  Future<PetNurtureResult> nurturePetGroup(
    String token, {
    required String groupId,
    String? petName,
    required String today,
    bool renameOnly = false,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/friends/pet-groups/${Uri.encodeComponent(groupId)}/nurture'),
        headers: _headers(token),
        body: jsonEncode({
          if (petName != null && petName.trim().isNotEmpty)
            'petName': petName.trim(),
          'today': today,
          if (renameOnly) 'renameOnly': true,
        }),
      ),
    );
    return PetNurtureResult.fromJson(data);
  }

  // ---- Admin Dashboard & Test Lab APIs ----

  Future<AdminOverview> fetchAdminOverview(
    String token, {
    required String today,
  }) async {
    final data = await _request(
      () => _client.get(
        _uri('/api/admin/overview?today=${Uri.encodeQueryComponent(today)}'),
        headers: _headers(token),
      ),
    );
    return AdminOverview.fromJson(data);
  }

  Future<AuthUser> adminUpdateUser(
    String token,
    String userId, {
    String? role,
    bool? emailVerified,
    String? username,
    String? fullName,
  }) async {
    final data = await _request(
      () => _client.patch(
        _uri('/api/admin/users/${Uri.encodeComponent(userId)}'),
        headers: _headers(token),
        body: jsonEncode({
          if (role != null) 'role': role,
          if (emailVerified != null) 'emailVerified': emailVerified,
          if (username != null) 'username': username,
          if (fullName != null) 'fullName': fullName,
        }),
      ),
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> adminDeleteUser(String token, String userId) async {
    await _request(
      () => _client.delete(
        _uri('/api/admin/users/${Uri.encodeComponent(userId)}'),
        headers: _headers(token),
      ),
    );
  }

  Future<CheckIn?> adminSetTestScore(
    String token, {
    String? userId,
    required int score,
    required String today,
    bool clearToday = true,
  }) async {
    final data = await _request(
      () => _client.post(
        _uri('/api/admin/test/set-score'),
        headers: _headers(token),
        body: jsonEncode({
          if (userId != null && userId.isNotEmpty) 'userId': userId,
          'score': score,
          'today': today,
          'clearToday': clearToday,
        }),
      ),
    );
    if (data['checkIn'] is Map<String, dynamic>) {
      return CheckIn.fromJson(data['checkIn'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<void> adminSeedDemo(
    String token, {
    required String today,
  }) async {
    await _request(
      () => _client.post(
        _uri('/api/admin/test/seed-demo'),
        headers: _headers(token),
        body: jsonEncode({'today': today}),
      ),
    );
  }

  CloudData _parseCloudData(Map<String, dynamic> data) {
    final rawCheckIns = (data['checkIns'] as List?) ?? const [];
    final checkIns = rawCheckIns
        .map((e) => CheckIn.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawReflections =
        (data['dailyReflections'] as Map<String, dynamic>?) ?? const {};
    final reflections = rawReflections.map(
      (k, v) => MapEntry(k, v.toString()),
    );

    final rawChats = (data['chatConversations'] as List?) ?? const [];
    final chatConversations = rawChats
        .whereType<Map<String, dynamic>>()
        .map(ChatConversation.fromJson)
        .where((c) => c.id.isNotEmpty)
        .toList();

    return CloudData(
      checkIns: checkIns,
      dailyReflections: reflections,
      chatConversations: chatConversations,
    );
  }
}
