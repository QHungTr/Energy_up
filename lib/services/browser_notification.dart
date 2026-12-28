export 'browser_notification_stub.dart'
    if (dart.library.io) 'browser_notification_io.dart'
    if (dart.library.js_interop) 'browser_notification_web.dart';
