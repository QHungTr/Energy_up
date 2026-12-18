import 'dart:convert';
import 'package:web/web.dart' as web;

/// Web bridge that reads the Face AI resting baseline directly from
/// `window.localStorage['energyup.faceBaseline.v1']` so Flutter's SettingsScreen
/// stays 100% in sync with `web/face_ai_beta.html` even on cold reload or after
/// upgrading from an earlier version.
class FaceBaselineStorage {
  static const String storageKey = 'energyup.faceBaseline.v1';

  static bool hasSavedBaseline() {
    try {
      final raw = web.window.localStorage.getItem(storageKey);
      if (raw == null || raw.isEmpty) return false;
      final obj = jsonDecode(raw);
      return obj is Map &&
          obj['baseEar'] is num &&
          obj['baseFacs'] is Map;
    } catch (_) {
      return false;
    }
  }

  static void clearBaseline() {
    try {
      web.window.localStorage.removeItem(storageKey);
    } catch (_) {}
  }
}
