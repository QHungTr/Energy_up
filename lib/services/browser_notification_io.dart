import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native iOS (UNUserNotificationCenter) notification bridge with safe VM/Android fallback.
class BrowserNotificationService {
  static const MethodChannel _channel = MethodChannel('energyup/notifications');

  static String _permission = 'default';

  static bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static String get permissionStatus => _permission;

  static bool get isSupported => _isIos;

  static Future<String> syncPermission() async {
    if (!_isIos) return _permission;
    try {
      final res = await _channel.invokeMethod<String>('getPermission');
      if (res == 'granted' || res == 'denied' || res == 'default') {
        _permission = res!;
      }
    } catch (_) {}
    return _permission;
  }

  static Future<String> requestPermission() async {
    if (!_isIos) {
      _permission = 'granted';
      return _permission;
    }
    try {
      final res = await _channel.invokeMethod<String>('requestPermission');
      if (res == 'granted' || res == 'denied' || res == 'default') {
        _permission = res!;
      }
    } catch (_) {}
    return _permission;
  }

  static bool showNotification({
    required String title,
    required String body,
    String? tag,
    VoidCallback? onClick,
  }) {
    if (!_isIos || _permission != 'granted') return false;
    unawaited(
      _channel
          .invokeMethod<bool>('showNotification', {
            'title': title,
            'body': body,
            'tag': tag ?? DateTime.now().millisecondsSinceEpoch.toString(),
          })
          .then<void>((_) {}, onError: (_) {}),
    );
    return true;
  }
}
