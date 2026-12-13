import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../config/api_config.dart';
import 'mic_permission.dart';
import 'neural_audio.dart';
import 'web_speech.dart';

/// Bilingual (VI / EN) voice assistant helper with:
/// - Dual-engine Web Speech Recognition (native BCP-47 `vi-VN`/`en-US` Web Speech
///   with automatic failover to 16kHz PCM WAV -> `/api/stt/transcribe`)
/// - Crystal-clear Neural Female Voice (`vi-VN-HoaiMyNeural` for Vietnamese,
///   `en-US-JennyNeural` for English) with automatic female `gTTS` failover
/// - STRICT language & female-voice enforcement: Vietnamese NEVER falls back to
///   an English male system voice (e.g. Windows Microsoft David).
class VoiceService {
  final String? ttsBaseUrl;
  final NeuralAudioPlayer _neural = NeuralAudioPlayer();

  FlutterTts? _tts;
  SpeechToText? _stt;
  bool _sttInitialized = false;
  bool _micPermissionGranted = false;
  bool _listening = false;
  bool _processingSpeech = false;
  bool _speaking = false;
  bool _usingNeural = false;
  String _liveTranscript = '';
  double _inputLevel = 0.0;
  int _speakSeq = 0;
  int _listenSeq = 0;

  // Dynamic callbacks for mobile SpeechToText so initialize() never holds stale closures.
  bool _mobileIsVi = true;
  String _mobileCaptured = '';
  ValueChanged<String>? _mobileOnFinal;
  ValueChanged<String>? _mobileOnError;
  ValueChanged<String>? _mobileOnErrorCode;

  VoiceService({this.ttsBaseUrl});

  bool get isListening => _listening;
  bool get isProcessingSpeech => _processingSpeech;
  bool get isSpeaking => _speaking;
  bool get micConnected => _micPermissionGranted;
  bool get usingNeural => _usingNeural;
  String get liveTranscript => _liveTranscript;
  double get inputLevel => _inputLevel;

  String activeVoiceLabel({required bool isVi}) =>
      isVi ? 'Hoài My · Nữ VN' : 'Jenny · Female EN';

  VoidCallback? onSpeakingStateChanged;
  VoidCallback? onSpeakingFinished;
  VoidCallback? onListeningStateChanged;
  VoidCallback? onMicStateChanged;

  /// Call synchronously inside any tap/click handler to keep Web/Safari audio & speaker unlocked.
  void unlockAudio() {
    _neural.unlock();
    WebSpeechBridge.unlockSpeaker();
  }

  Future<FlutterTts> _ensureTts() async {
    if (_tts != null) return _tts!;
    final tts = FlutterTts();
    tts.setStartHandler(() {
      _speaking = true;
      onSpeakingStateChanged?.call();
    });
    tts.setCompletionHandler(() {
      _speaking = false;
      onSpeakingStateChanged?.call();
      onSpeakingFinished?.call();
    });
    tts.setCancelHandler(() {
      _speaking = false;
      onSpeakingStateChanged?.call();
    });
    tts.setErrorHandler((_) {
      _speaking = false;
      onSpeakingStateChanged?.call();
      onSpeakingFinished?.call();
    });
    _tts = tts;
    return tts;
  }

  /// Cleans bracketed citations and symbols so spoken audio sounds natural.
  static String cleanForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'\[\d+\]'), '')
        .replaceAll('>=', ' từ ')
        .replaceAll('·', ', ')
        .replaceAll('—', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _trimForNeural(String text, {int maxChars = 600}) {
    if (text.length <= maxChars) return text;
    final cut = text.substring(0, maxChars);
    final lastStop = cut.lastIndexOf(RegExp(r'[.!?]'));
    if (lastStop > maxChars * 0.5) {
      return cut.substring(0, lastStop + 1).trim();
    }
    final lastSpace = cut.lastIndexOf(' ');
    return (lastSpace > 0 ? cut.substring(0, lastSpace) : cut).trim();
  }

  /// Strict offline fallback: ONLY picks a voice that genuinely matches [isVi]
  /// and prefers female voices (explicitly rejecting Windows English male voices
  /// like David/Mark when Vietnamese is selected).
  Future<bool> _speakWithStrictDeviceTts(
    String cleaned, {
    required bool isVi,
    required int seq,
  }) async {
    try {
      final tts = await _ensureTts();
      if (seq != _speakSeq) return false;

      final rawVoices = await tts.getVoices;
      if (seq != _speakSeq) return false;

      Map<String, String>? chosen;
      if (rawVoices is List) {
        final targetPrefix = isVi ? 'vi' : 'en';
        const femaleHints = [
          'hoaimy',
          'linh',
          'an',
          'mai',
          'jenny',
          'aria',
          'zira',
          'samantha',
          'victoria',
          'karen',
          'susan',
          'moira',
          'tessa',
          'female',
          'google tiếng việt',
          'google us english',
          'google uk english female',
        ];
        const maleBlocklist = [
          'david',
          'mark',
          'george',
          'daniel',
          'alex',
          'fred',
          'guy',
          'namminh',
          'male',
        ];

        final candidates = <Map<String, String>>[];
        for (final item in rawVoices) {
          if (item is Map) {
            final name = (item['name'] ?? '').toString();
            final locale = (item['locale'] ?? '').toString();
            final lowLoc = locale.toLowerCase();
            final lowName = name.toLowerCase();
            if (!lowLoc.startsWith(targetPrefix)) continue;
            if (maleBlocklist.any((m) => lowName.contains(m))) continue;
            candidates.add({'name': name, 'locale': locale});
          }
        }

        for (final c in candidates) {
          final low = c['name']!.toLowerCase();
          if (femaleHints.any((h) => low.contains(h))) {
            chosen = c;
            break;
          }
        }
        chosen ??= candidates.isNotEmpty ? candidates.first : null;
      }

      if (chosen == null) {
        _speaking = false;
        _usingNeural = false;
        onSpeakingStateChanged?.call();
        onSpeakingFinished?.call();
        return false;
      }

      await tts.stop();
      await tts.setVoice(chosen);
      await tts.setLanguage(chosen['locale'] ?? (isVi ? 'vi-VN' : 'en-US'));
      await tts.setSpeechRate(kIsWeb ? 1.0 : 0.48);
      await tts.setPitch(1.05);
      _usingNeural = false;
      _speaking = true;
      onSpeakingStateChanged?.call();
      await tts.speak(cleaned);
      return true;
    } catch (_) {
      if (seq == _speakSeq) {
        _speaking = false;
        _usingNeural = false;
        onSpeakingStateChanged?.call();
        onSpeakingFinished?.call();
      }
      return false;
    }
  }

  bool _isUsableBackend(String? base) {
    if (base == null || base.trim().isEmpty) return false;
    final low = base.trim().toLowerCase();
    if (WebSpeechBridge.isPublicHttps &&
        (low.startsWith('http://localhost') ||
            low.startsWith('http://127.0.0.1'))) {
      return false;
    }
    return true;
  }

  /// Resolves the best female MP3 TTS endpoint:
  /// - Local / custom RAG backend when reachable (`http://localhost:8000` or custom HTTPS)
  /// - Public Cloud Female MP3 TTS Netlify Function on public HTTPS (fixes iPhone Safari!)
  String? _effectiveTtsEndpoint() {
    if (_isUsableBackend(ttsBaseUrl)) return ttsBaseUrl!.trim();
    if (kIsWeb && ApiConfig.cloudTtsUrl.isNotEmpty) {
      return ApiConfig.cloudTtsUrl;
    }
    return null;
  }

  Future<void> speak(
    String text, {
    required bool isVi,
    VoidCallback? onDone,
  }) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) {
      onDone?.call();
      return;
    }

    final ttsEndpoint = _effectiveTtsEndpoint();

    // If no MP3 TTS endpoint exists at all, speak via synchronous browser speechSynthesis.
    if (ttsEndpoint == null && WebSpeechBridge.isSupported) {
      _speakSeq++;
      final seq = _speakSeq;
      _neural.stop();

      void finish() {
        if (seq != _speakSeq) return;
        _speaking = false;
        onSpeakingStateChanged?.call();
        onSpeakingFinished?.call();
        onDone?.call();
      }

      final started = WebSpeechBridge.speakNative(
        text: cleaned,
        lang: isVi ? 'vi' : 'en',
        onStart: () {
          if (seq != _speakSeq) return;
          _usingNeural = false;
          _speaking = true;
          onSpeakingStateChanged?.call();
        },
        onEnd: finish,
        onError: finish,
      );
      if (!started && seq == _speakSeq) {
        onDone?.call();
      }
      return;
    }

    await stopSpeaking();
    final seq = ++_speakSeq;

    void finish() {
      if (seq != _speakSeq) return;
      _speaking = false;
      onSpeakingStateChanged?.call();
      onSpeakingFinished?.call();
      onDone?.call();
    }

    if (ttsEndpoint != null) {
      final clipped = _trimForNeural(cleaned);
      final lang = isVi ? 'vi' : 'en';
      final outcome = await _neural.playTts(
        baseUrl: ttsEndpoint,
        text: clipped,
        lang: lang,
        onStart: () {
          if (seq != _speakSeq) return;
          _usingNeural = true;
          _speaking = true;
          onSpeakingStateChanged?.call();
        },
        onComplete: finish,
        onError: finish,
      );

      if (seq != _speakSeq || outcome == NeuralPlayOutcome.cancelled) {
        return;
      }
      if (outcome == NeuralPlayOutcome.played) {
        return;
      }
    }

    if (WebSpeechBridge.isSupported) {
      final started = WebSpeechBridge.speakNative(
        text: cleaned,
        lang: isVi ? 'vi' : 'en',
        onStart: () {
          if (seq != _speakSeq) return;
          _usingNeural = false;
          _speaking = true;
          onSpeakingStateChanged?.call();
        },
        onEnd: finish,
        onError: finish,
      );
      if (started) return;
      if (seq == _speakSeq) onDone?.call();
      return;
    }

    final ok = await _speakWithStrictDeviceTts(cleaned, isVi: isVi, seq: seq);
    if (!ok && seq == _speakSeq) {
      onDone?.call();
    }
  }

  Future<void> stopSpeaking() async {
    _speakSeq++;
    _neural.stop();
    WebSpeechBridge.stopNativeSpeech();
    try {
      await _tts?.stop();
    } catch (_) {}
    if (_speaking) {
      _speaking = false;
      onSpeakingStateChanged?.call();
    }
  }

  Future<String?> requestMicAccess({required bool isVi}) async {
    final perm = await requestDeviceMicPermission();
    if (perm.granted) {
      _micPermissionGranted = true;
      onMicStateChanged?.call();
      return null;
    }
    _micPermissionGranted = false;
    onMicStateChanged?.call();
    return _formatMicError(perm.code, isVi);
  }

  String _formatMicError(String code, bool isVi) {
    final c = code.toLowerCase();
    if (c == 'ios-denied') {
      return isVi
          ? 'Trên iPhone Safari: bấm biểu tượng aA ở thanh địa chỉ → Cài đặt trang web → Micro → Cho phép, rồi thử bấm nói lại nhé!'
          : 'On iPhone Safari: tap aA in the address bar → Website Settings → Microphone → Allow, then tap again.';
    }
    if (c == 'ios-dictation') {
      return isVi
          ? 'Trên iPhone: hãy vào Cài đặt → Cài đặt chung → Bàn phím → bật Đọc chính tả (Enable Dictation) và Cho phép Micro cho Safari rồi thử lại nhé!'
          : 'On iPhone: enable Settings → General → Keyboard → Enable Dictation and allow Safari Microphone access, then try again.';
    }
    if (c == 'ios-safari-unsupported') {
      return isVi
          ? 'Phiên bản Safari này chưa hỗ trợ nhận giọng nói trực tiếp — bạn có thể bấm biểu tượng micro trên bàn phím iPhone để đọc thẳng vào khung chat nhé!'
          : 'This Safari version does not expose Web Speech API — you can tap the iPhone keyboard mic to dictate straight into the chat box!';
    }
    if (c == 'denied' || c == 'not-allowed') {
      return isVi
          ? 'Bạn đã từ chối quyền Micro. Hãy bấm biểu tượng ổ khóa trên thanh địa chỉ → Cho phép Micro rồi thử lại.'
          : 'Microphone permission was denied. Click the lock icon in the address bar → Allow Microphone and try again.';
    }
    if (c == 'no-device' || c == 'no_device') {
      return isVi
          ? 'Không tìm thấy thiết bị Micro trên máy. Hãy cắm micro/tai nghe rồi thử lại.'
          : 'No microphone hardware was detected on this device.';
    }
    if (c == 'no-speech') {
      return isVi
          ? 'Chưa nghe rõ giọng nói của bạn. Hãy nói gần micro hơn rồi thử lại nhé!'
          : 'Could not hear any speech clearly. Please speak closer to the mic and try again.';
    }
    if (c == 'network' || c == 'no-backend') {
      return isVi
          ? 'Trình duyệt hiện tại chưa kết nối được dịch vụ nhận giọng nói. Bạn có thể gõ hoặc dùng micro bàn phím trong khung chat nhé.'
          : 'Voice recognition service is unavailable in this browser. You can type or use keyboard dictation in the chat box.';
    }
    return isVi
        ? 'Không thể khởi động Micro trên trình duyệt này ($code). Bạn có thể dùng khung chat hoặc thử lại trên Chrome/Safari.'
        : 'Could not start the microphone ($code). You can use the chat box or try again in Chrome/Safari.';
  }

  /// Synchronously stops any active speech/listening without awaiting, preserving
  /// iOS Safari's strict user-gesture chain when starting the microphone!
  void _stopSyncForMic() {
    _speakSeq++;
    _neural.stop();
    WebSpeechBridge.stopNativeSpeech();
    if (_speaking) {
      _speaking = false;
      onSpeakingStateChanged?.call();
    }
    _tts?.stop();
  }

  Future<bool> startListening({
    required bool isVi,
    required ValueChanged<String> onResult,
    required ValueChanged<String> onFinal,
    required ValueChanged<String> onError,
    ValueChanged<String>? onErrorCode,
  }) async {
    // 1. WEB PATH: MUST invoke WebSpeechBridge.start() SYNCHRONOUSLY inside
    //    the user tap (ZERO awaits beforehand!) so iPhone Safari grants mic access!
    if (WebSpeechBridge.isSupported) {
      _stopSyncForMic();
      final token = ++_listenSeq;
      _liveTranscript = '';
      _inputLevel = 0.0;
      _processingSpeech = false;
      _listening = true;
      onListeningStateChanged?.call();

      final sttUrl = _isUsableBackend(ttsBaseUrl) ? (ttsBaseUrl ?? '') : '';

      WebSpeechBridge.start(
        lang: isVi ? 'vi' : 'en',
        sttBaseUrl: sttUrl,
        onReady: (_) {
          if (token != _listenSeq) return;
          if (!_micPermissionGranted) {
            _micPermissionGranted = true;
            onMicStateChanged?.call();
          }
          _listening = true;
          _processingSpeech = false;
          onListeningStateChanged?.call();
        },
        onPartial: (words) {
          if (token != _listenSeq) return;
          _liveTranscript = words;
          onResult(words);
          onListeningStateChanged?.call();
        },
        onLevel: (level) {
          if (token != _listenSeq) return;
          if ((level - _inputLevel).abs() > 0.04) {
            _inputLevel = level;
            onListeningStateChanged?.call();
          }
        },
        onProcessing: () {
          if (token != _listenSeq) return;
          _listening = false;
          _processingSpeech = true;
          _inputLevel = 0.0;
          onListeningStateChanged?.call();
        },
        onFinal: (finalText) {
          if (token != _listenSeq) return;
          _listening = false;
          _processingSpeech = false;
          _inputLevel = 0.0;
          _liveTranscript = finalText;
          onResult(finalText);
          onListeningStateChanged?.call();
          onFinal(finalText);
        },
        onError: (code) {
          if (token != _listenSeq) return;
          _listening = false;
          _processingSpeech = false;
          _inputLevel = 0.0;
          onListeningStateChanged?.call();
          onErrorCode?.call(code.toLowerCase());
          onError(_formatMicError(code, isVi));
        },
      );
      return true;
    }

    // 2. MOBILE NATIVE PATH
    unlockAudio();
    await stopSpeaking();
    await stopListening(submit: false);

    final token = ++_listenSeq;
    _liveTranscript = '';
    _inputLevel = 0.0;
    _processingSpeech = false;
    if (!_micPermissionGranted) {
      final permErr = await requestMicAccess(isVi: isVi);
      if (permErr != null) {
        onError(permErr);
        return false;
      }
    }

    _mobileIsVi = isVi;
    _mobileCaptured = '';
    _mobileOnFinal = onFinal;
    _mobileOnError = onError;
    _mobileOnErrorCode = onErrorCode;

    try {
      _stt ??= SpeechToText();
      if (!_sttInitialized) {
        _sttInitialized = await _stt!.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (_listening) {
                _listening = false;
                onListeningStateChanged?.call();
                final text = _mobileCaptured.trim();
                _mobileCaptured = '';
                if (text.isNotEmpty) {
                  _mobileOnFinal?.call(text);
                } else {
                  _mobileOnErrorCode?.call('no-speech');
                  _mobileOnError?.call(_formatMicError('no-speech', _mobileIsVi));
                }
              }
            }
          },
          onError: (err) {
            _listening = false;
            onListeningStateChanged?.call();
            _mobileOnErrorCode?.call(err.errorMsg.toLowerCase());
            _mobileOnError?.call(_formatMicError(err.errorMsg, _mobileIsVi));
          },
        );
      }

      if (!_sttInitialized) {
        onError(_formatMicError('unsupported', isVi));
        return false;
      }

      _listening = true;
      onListeningStateChanged?.call();

      await _stt!.listen(
        localeId: isVi ? 'vi-VN' : 'en-US',
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
        ),
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        onResult: (result) {
          if (token != _listenSeq) return;
          _mobileCaptured = result.recognizedWords;
          _liveTranscript = result.recognizedWords;
          onResult(result.recognizedWords);
          onListeningStateChanged?.call();
          if (result.finalResult) {
            _listening = false;
            onListeningStateChanged?.call();
            final text = _mobileCaptured.trim();
            _mobileCaptured = '';
            if (text.isNotEmpty) {
              onFinal(text);
            }
          }
        },
      );
      return true;
    } catch (_) {
      _listening = false;
      onListeningStateChanged?.call();
      onError(_formatMicError('unsupported', isVi));
      return false;
    }
  }

  /// Stops active listening. When [submit] is true (default), any speech captured
  /// so far is finalized and delivered via `onFinal` instead of being discarded.
  Future<void> stopListening({bool submit = true}) async {
    if (WebSpeechBridge.isSupported) {
      if (submit && _listening) {
        WebSpeechBridge.stopAndSubmit();
        return;
      }
      _listenSeq++;
      WebSpeechBridge.cancel();
      if (_listening || _processingSpeech) {
        _listening = false;
        _processingSpeech = false;
        _inputLevel = 0.0;
        onListeningStateChanged?.call();
      }
      return;
    }

    if (!submit) {
      _listenSeq++;
      _mobileCaptured = '';
    }
    try {
      await _stt?.stop();
    } catch (_) {}
    if (_listening) {
      _listening = false;
      onListeningStateChanged?.call();
      if (submit) {
        final text = _mobileCaptured.trim();
        _mobileCaptured = '';
        if (text.isNotEmpty) {
          _mobileOnFinal?.call(text);
        }
      }
    }
  }

  void dispose() {
    _speakSeq++;
    _listenSeq++;
    WebSpeechBridge.cancel();
    WebSpeechBridge.stopNativeSpeech();
    _neural.dispose();
    _tts?.stop();
    _stt?.cancel();
  }
}
