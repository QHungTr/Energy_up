import 'package:flutter/foundation.dart';

/// API endpoint configuration for the EnergyUp Node.js + MongoDB Atlas backend.
///
/// Can be overridden at build time with:
/// `flutter run --dart-define=API_BASE_URL=https://your-api.example.com`
/// or changed at runtime from the Auth screen settings dialog.
class ApiConfig {
  static const String _envBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');
  static const String _envRagBaseUrl =
      String.fromEnvironment('RAG_BASE_URL', defaultValue: '');
  static const String _envCloudApiUrl = String.fromEnvironment(
    'CLOUD_API_URL',
    defaultValue: 'https://energyup-api.vercel.app',
  );
  static const String _envCloudTtsUrl = String.fromEnvironment(
    'CLOUD_TTS_URL',
    defaultValue: 'https://energyup-doctor.netlify.app/.netlify/functions/tts',
  );
  static const String _envCloudChatUrl = String.fromEnvironment(
    'CLOUD_CHAT_URL',
    defaultValue: 'https://energyup-doctor.netlify.app/.netlify/functions/chat',
  );

  /// Live Cloud Auth, Friends & MongoDB Atlas Sync API URL (Vercel).
  static String get cloudApiUrl => normalize(_envCloudApiUrl);

  /// Public HTTPS female MP3 TTS endpoint (Netlify Function) used when local
  /// FastAPI is unreachable (e.g. GitHub Pages on iPhone/iPad Safari).
  static String get cloudTtsUrl => normalize(_envCloudTtsUrl);

  /// Public HTTPS conversational AI companion endpoint (Netlify AI Gateway).
  static String get cloudChatUrl => normalize(_envCloudChatUrl);

  static String get defaultBaseUrl {
    if (_envBaseUrl.trim().isNotEmpty) {
      return normalize(_envBaseUrl);
    }
    if (kIsWeb) {
      return cloudApiUrl;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android emulator routes 10.0.2.2 to the host machine's localhost.
      return 'http://10.0.2.2:4000';
    }
    return cloudApiUrl;
  }

  /// Base URL for the Vietnamese CHW Health AI Companion RAG FastAPI service.
  static String get defaultRagBaseUrl {
    if (_envRagBaseUrl.trim().isNotEmpty) {
      return normalize(_envRagBaseUrl);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  static String normalize(String url) {
    var cleaned = url.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }
}
