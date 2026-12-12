import 'dart:js_interop';
import 'dart:typed_data';

@JS('EnergyUpVoice.start')
external void _jsStart(
  JSString lang,
  JSString sttBaseUrl,
  JSFunction onReady,
  JSFunction onPartial,
  JSFunction onLevel,
  JSFunction onProcessing,
  JSFunction onFinal,
  JSFunction onError,
);

@JS('EnergyUpVoice.stopAndSubmit')
external void _jsStopAndSubmit();

@JS('EnergyUpVoice.cancel')
external void _jsCancel();

@JS('EnergyUpVoice.unlockSpeaker')
external void _jsUnlockSpeaker();

@JS('EnergyUpVoice.speakNative')
external JSBoolean _jsSpeakNative(
  JSString text,
  JSString lang,
  JSFunction onStart,
  JSFunction onEnd,
  JSFunction onError,
);

@JS('EnergyUpVoice.stopNativeSpeech')
external void _jsStopNativeSpeech();

@JS('EnergyUpVoice.playMp3Bytes')
external void _jsPlayMp3Bytes(
  JSUint8Array bytes,
  JSFunction onStart,
  JSFunction onEnd,
  JSFunction onError,
);

@JS('EnergyUpVoice.stopMp3')
external void _jsStopMp3();

@JS('EnergyUpVoice')
external JSAny? get _jsVoiceObj;

class WebSpeechBridge {
  static bool get isSupported => _jsVoiceObj != null;

  static bool get isPublicHttps {
    final uri = Uri.base;
    return uri.scheme == 'https' &&
        uri.host != 'localhost' &&
        uri.host != '127.0.0.1';
  }

  static void unlockSpeaker() {
    if (_jsVoiceObj == null) return;
    try {
      _jsUnlockSpeaker();
    } catch (_) {}
  }

  static bool speakNative({
    required String text,
    required String lang,
    required void Function() onStart,
    required void Function() onEnd,
    required void Function() onError,
  }) {
    if (_jsVoiceObj == null) return false;
    try {
      return _jsSpeakNative(
        text.toJS,
        lang.toJS,
        (() => onStart()).toJS,
        (() => onEnd()).toJS,
        (() => onError()).toJS,
      ).toDart;
    } catch (_) {
      return false;
    }
  }

  static void stopNativeSpeech() {
    if (_jsVoiceObj == null) return;
    try {
      _jsStopNativeSpeech();
    } catch (_) {}
  }

  static bool playMp3Bytes({
    required Uint8List bytes,
    required void Function() onStart,
    required void Function() onEnd,
    required void Function() onError,
  }) {
    if (_jsVoiceObj == null) return false;
    try {
      _jsPlayMp3Bytes(
        bytes.toJS,
        (() => onStart()).toJS,
        (() => onEnd()).toJS,
        (() => onError()).toJS,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static void stopMp3() {
    if (_jsVoiceObj == null) return;
    try {
      _jsStopMp3();
    } catch (_) {}
  }

  static void start({
    required String lang,
    required String sttBaseUrl,
    required void Function(String mode) onReady,
    required void Function(String text) onPartial,
    required void Function(double level) onLevel,
    required void Function() onProcessing,
    required void Function(String finalText) onFinal,
    required void Function(String code) onError,
  }) {
    _jsStart(
      lang.toJS,
      sttBaseUrl.toJS,
      ((JSString mode) => onReady(mode.toDart)).toJS,
      ((JSString text) => onPartial(text.toDart)).toJS,
      ((JSNumber level) => onLevel(level.toDartDouble)).toJS,
      (() => onProcessing()).toJS,
      ((JSString finalText) => onFinal(finalText.toDart)).toJS,
      ((JSString code) => onError(code.toDart)).toJS,
    );
  }

  static void stopAndSubmit() => _jsStopAndSubmit();

  static void cancel() => _jsCancel();
}
