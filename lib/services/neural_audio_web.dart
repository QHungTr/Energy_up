import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'web_speech.dart';

enum NeuralPlayOutcome { played, cancelled, unavailable }

/// Persistent, iPhone/iPad Safari & Chrome-safe Web MP3 player for Female TTS.
///
/// Primary playback delegates to `EnergyUpVoice.playMp3Bytes()` which:
///   1. Sets `navigator.audioSession.type = 'playback'` (iOS 17+ loudspeaker override)
///   2. Plays MP3 via unlocked persistent `<audio playsinline>` (bypasses iOS Silent switch)
///   3. Automatically fails over to unlocked Web Audio API (`AudioContext.decodeAudioData`)
///      if `<audio>.play()` is rejected after microphone dictation.
class NeuralAudioPlayer {
  static const _silentWav =
      'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';

  final web.HTMLAudioElement _audio = web.HTMLAudioElement()
    ..preload = 'auto'
    ..setAttribute('playsinline', 'true')
    ..setAttribute('webkit-playsinline', 'true');

  StreamSubscription<web.Event>? _endedSub;
  StreamSubscription<web.Event>? _errorSub;
  JSFunction? _unlockJsHandler;

  String? _activeBlobUrl;
  Completer<NeuralPlayOutcome>? _pendingStart;
  bool _unlocked = false;
  bool _unlockInFlight = false;
  int _seq = 0;

  NeuralAudioPlayer() {
    final handler = ((web.Event _) => unlock()).toJS;
    _unlockJsHandler = handler;
    web.window.addEventListener('touchend', handler);
    web.window.addEventListener('click', handler);
    web.window.addEventListener('keydown', handler);
  }

  /// Synchronously unlocks persistent audio elements & Web Audio API inside a user tap.
  void unlock() {
    WebSpeechBridge.unlockSpeaker();
    if (_unlocked || _unlockInFlight) return;
    try {
      if (_audio.paused && _audio.src.isEmpty) {
        _unlockInFlight = true;
        _audio.src = _silentWav;
        _audio.muted = false;
        _audio.volume = 0.01;
        _audio.play().toDart.then((_) {
          _unlockInFlight = false;
          _unlocked = true;
          final handler = _unlockJsHandler;
          _unlockJsHandler = null;
          if (handler != null) {
            web.window.removeEventListener('touchend', handler);
            web.window.removeEventListener('click', handler);
            web.window.removeEventListener('keydown', handler);
          }
          if (_audio.src == _silentWav) {
            _audio.pause();
            _audio.currentTime = 0;
          }
          _audio.volume = 1.0;
        }).catchError((_) {
          _unlockInFlight = false;
          _audio.volume = 1.0;
        });
      }
    } catch (_) {
      _unlockInFlight = false;
      _audio.volume = 1.0;
    }
  }

  void _revokeBlob() {
    final old = _activeBlobUrl;
    _activeBlobUrl = null;
    if (old != null) {
      try {
        web.URL.revokeObjectURL(old);
      } catch (_) {}
    }
  }

  Uri _resolveEndpoint(String baseUrl) {
    final trimmed = baseUrl.trim();
    if (trimmed.contains('/.netlify/functions/') ||
        trimmed.endsWith('/tts') ||
        trimmed.endsWith('/speak')) {
      return Uri.parse(trimmed);
    }
    return Uri.parse('$trimmed/api/tts/speak');
  }

  Future<NeuralPlayOutcome> playTts({
    required String baseUrl,
    required String text,
    required String lang,
    required void Function() onStart,
    required void Function() onComplete,
    required void Function() onError,
  }) async {
    stop();
    final token = ++_seq;
    final strictLang = lang == 'en' ? 'en' : 'vi';

    Uint8List bytes;
    try {
      final res = await http
          .post(
            _resolveEndpoint(baseUrl),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'audio/mpeg',
            },
            body: jsonEncode({'text': text, 'lang': strictLang}),
          )
          .timeout(const Duration(seconds: 12));

      if (token != _seq) return NeuralPlayOutcome.cancelled;
      if (res.statusCode != 200 || res.bodyBytes.length < 200) {
        return NeuralPlayOutcome.unavailable;
      }
      bytes = res.bodyBytes;
    } catch (_) {
      if (token != _seq) return NeuralPlayOutcome.cancelled;
      return NeuralPlayOutcome.unavailable;
    }

    if (token != _seq) return NeuralPlayOutcome.cancelled;

    // 1. Primary path: iOS-safe JS dual engine (audioSession + <audio> + WebAudio backup)
    if (WebSpeechBridge.isSupported) {
      final completer = Completer<NeuralPlayOutcome>();
      _pendingStart = completer;

      final dispatched = WebSpeechBridge.playMp3Bytes(
        bytes: bytes,
        onStart: () {
          if (token != _seq) return;
          if (!completer.isCompleted) {
            completer.complete(NeuralPlayOutcome.played);
          }
          onStart();
        },
        onEnd: () {
          if (token != _seq) return;
          if (!completer.isCompleted) {
            completer.complete(NeuralPlayOutcome.played);
          }
          onComplete();
        },
        onError: () {
          if (token != _seq) return;
          if (!completer.isCompleted) {
            completer.complete(NeuralPlayOutcome.unavailable);
          } else {
            onError();
          }
        },
      );

      if (dispatched) {
        final outcome = await completer.future.timeout(
          const Duration(seconds: 6),
          onTimeout: () => NeuralPlayOutcome.unavailable,
        );
        if (_pendingStart == completer) _pendingStart = null;
        if (token != _seq) return NeuralPlayOutcome.cancelled;
        return outcome;
      }
      if (_pendingStart == completer) _pendingStart = null;
    }

    // 2. Fallback Dart HTMLAudioElement path
    try {
      _revokeBlob();
      final parts = <JSAny>[bytes.toJS].toJS;
      final blob = web.Blob(parts, web.BlobPropertyBag(type: 'audio/mpeg'));
      final blobUrl = web.URL.createObjectURL(blob);
      _activeBlobUrl = blobUrl;

      _endedSub?.cancel();
      _errorSub?.cancel();

      _endedSub = _audio.onEnded.listen((_) {
        if (token != _seq) return;
        _revokeBlob();
        onComplete();
      });

      _errorSub = _audio.onError.listen((_) {
        if (token != _seq) return;
        _revokeBlob();
        onError();
      });

      _audio.muted = false;
      _audio.volume = 1.0;
      _audio.src = blobUrl;
      onStart();
      await _audio.play().toDart;

      if (token != _seq) {
        _audio.pause();
        return NeuralPlayOutcome.cancelled;
      }
      return NeuralPlayOutcome.played;
    } catch (_) {
      if (token != _seq) return NeuralPlayOutcome.cancelled;
      _revokeBlob();
      return NeuralPlayOutcome.unavailable;
    }
  }

  void stop() {
    _seq++;
    final pending = _pendingStart;
    _pendingStart = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(NeuralPlayOutcome.cancelled);
    }
    WebSpeechBridge.stopMp3();
    _endedSub?.cancel();
    _endedSub = null;
    _errorSub?.cancel();
    _errorSub = null;
    try {
      _audio.pause();
      _audio.currentTime = 0;
    } catch (_) {}
    _revokeBlob();
  }

  void dispose() {
    final handler = _unlockJsHandler;
    _unlockJsHandler = null;
    if (handler != null) {
      web.window.removeEventListener('touchend', handler);
      web.window.removeEventListener('click', handler);
      web.window.removeEventListener('keydown', handler);
    }
    stop();
  }
}
