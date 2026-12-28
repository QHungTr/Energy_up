import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Web / Mobile-Browser & Desktop OS Notification bridge using the standard
/// W3C Notifications API (`window.Notification`).
class BrowserNotificationService {
  static bool get isSupported {
    try {
      return globalContext.has('Notification');
    } catch (_) {
      return false;
    }
  }

  static String get permissionStatus {
    if (!isSupported) return 'unsupported';
    try {
      return web.Notification.permission;
    } catch (_) {
      return 'unsupported';
    }
  }

  static Future<String> syncPermission() async => permissionStatus;

  static Future<String> requestPermission() async {
    if (!isSupported) return 'unsupported';
    try {
      final current = web.Notification.permission;
      if (current == 'granted' || current == 'denied') return current;
      final res = await web.Notification.requestPermission().toDart;
      return res.toDart;
    } catch (_) {
      return permissionStatus;
    }
  }

  static bool showNotification({
    required String title,
    required String body,
    String? tag,
    VoidCallback? onClick,
  }) {
    if (!isSupported) return false;
    try {
      if (web.Notification.permission != 'granted') return false;
      final opts = web.NotificationOptions(
        body: body,
        icon: './icons/Icon-192.png',
        badge: './icons/Icon-192.png',
        tag: tag ?? 'energyup-notif',
      );
      final notif = web.Notification(title, opts);
      notif.onclick = ((web.Event _) {
        try {
          web.window.focus();
        } catch (_) {}
        onClick?.call();
        try {
          notif.close();
        } catch (_) {}
      }).toJS;
      return true;
    } catch (_) {
      return false;
    }
  }
}
