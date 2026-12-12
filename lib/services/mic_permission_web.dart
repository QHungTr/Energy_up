import 'dart:js_interop';
import 'package:web/web.dart' as web;

class MicPermissionResult {
  final bool granted;
  final String code;
  final String detail;

  const MicPermissionResult({
    required this.granted,
    required this.code,
    this.detail = '',
  });
}

/// Explicitly triggers the browser/device microphone permission prompt via
/// `navigator.mediaDevices.getUserMedia({ audio: true })`, then releases the
/// temporary stream so SpeechRecognition can open the microphone cleanly.
Future<MicPermissionResult> requestDeviceMicPermission() async {
  try {
    final mediaDevices = web.window.navigator.mediaDevices;
    final constraints = web.MediaStreamConstraints(audio: true.toJS);
    final stream = await mediaDevices.getUserMedia(constraints).toDart;
    final tracks = stream.getTracks().toDart;
    for (final track in tracks) {
      track.stop();
    }
    return const MicPermissionResult(granted: true, code: 'granted');
  } catch (e) {
    final msg = e.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('notallowed') || lower.contains('permission')) {
      return MicPermissionResult(
        granted: false,
        code: 'denied',
        detail: msg,
      );
    }
    if (lower.contains('notfound') || lower.contains('device')) {
      return MicPermissionResult(
        granted: false,
        code: 'no_device',
        detail: msg,
      );
    }
    return MicPermissionResult(
      granted: false,
      code: 'unsupported',
      detail: msg,
    );
  }
}
