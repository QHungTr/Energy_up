import 'dart:js_interop';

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

@JS('EnergyUpVoice.isPublicHttps')
external JSBoolean _jsIsPublicHttps();

@JS('EnergyUpVoice')
external JSAny? get _jsVoiceObj;

class WebSpeechBridge {
  static bool get isSupported => _jsVoiceObj != null;

  static bool get isPublicHttps {
    if (_jsVoiceObj == null) return false;
    try {
      return _jsIsPublicHttps().toDart;
    } catch (_) {
      return false;
    }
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
