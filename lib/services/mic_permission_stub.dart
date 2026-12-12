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

/// On mobile/desktop, SpeechToText handles the native OS microphone permission prompt.
Future<MicPermissionResult> requestDeviceMicPermission() async {
  return const MicPermissionResult(granted: true, code: 'native_delegate');
}
