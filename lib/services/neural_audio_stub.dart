enum NeuralPlayOutcome { played, cancelled, unavailable }

/// Stub player used on Android and headless widget tests (delegates to language-checked FlutterTts).
class NeuralAudioPlayer {
  void unlock() {}

  Future<NeuralPlayOutcome> playTts({
    required String baseUrl,
    required String text,
    required String lang,
    required void Function() onStart,
    required void Function() onComplete,
    required void Function() onError,
  }) async {
    return NeuralPlayOutcome.unavailable;
  }

  void stop() {}

  void dispose() {}
}
