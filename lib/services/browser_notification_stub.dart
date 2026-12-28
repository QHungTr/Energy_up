import 'package:flutter/foundation.dart';

/// Non-web / unit-test stub for browser & desktop OS notifications.
class BrowserNotificationService {
  static String _mockPermission = 'default';

  static String get permissionStatus => _mockPermission;

  static bool get isSupported => false;

  static Future<String> syncPermission() async => _mockPermission;

  static Future<String> requestPermission() async {
    _mockPermission = 'granted';
    return _mockPermission;
  }

  static bool showNotification({
    required String title,
    required String body,
    String? tag,
    VoidCallback? onClick,
  }) {
    return false;
  }
}
