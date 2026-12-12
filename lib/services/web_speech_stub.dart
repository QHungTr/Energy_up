class WebSpeechBridge {
  static bool get isSupported => false;
  static bool get isPublicHttps => false;

  static void start({
    required String lang,
    required String sttBaseUrl,
    required void Function(String mode) onReady,
    required void Function(String text) onPartial,
    required void Function(double level) onLevel,
    required void Function() onProcessing,
    required void Function(String finalText) onFinal,
    required void Function(String code) onError,
  }) {}

  static void stopAndSubmit() {}

  static void cancel() {}
}
