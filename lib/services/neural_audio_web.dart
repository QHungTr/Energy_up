import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

enum NeuralPlayOutcome { played, cancelled, unavailable }

/// Persistent, Safari/Chrome-safe Web HTMLAudioElement player for Neural Female TTS MP3s
/// (`vi-VN-HoaiMyNeural` for Vietnamese, `en-US-JennyNeural` for English).
class NeuralAudioPlayer {
  static const _silentWav =
      'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';

  final web.HTMLAudioElement _audio = web.HTMLAudioElement()
    ..preload = 'auto'
    ..setAttribute('playsinline', 'true');

  StreamSubscription<web.Event>? _endedSub;
  StreamSubscription<web.Event>? _errorSub;
  JSFunction? _unlockJsHandler;

  String? _activeBlobUrl;
  bool _unlocked = false;
  int _seq = 0;

  NeuralAudioPlayer() {
    // Automatically unlock persistent audio element on the first user gesture
    // anywhere in the page (critical for Chrome, Edge, and iOS/macOS Safari).
    final handler = ((web.Event _) => unlock()).toJS;
    _unlockJsHandler = handler;
    web.window.addEventListener('pointerdown', handler);
    web.window.addEventListener('keydown', handler);
  }

  /// Synchronously unlocks the persistent HTMLAudioElement inside a user tap.
  void unlock() {
    if (_unlocked) return;
    _unlocked = true;
    final handler = _unlockJsHandler;
    _unlockJsHandler = null;
    if (handler != null) {
      web.window.removeEventListener('pointerdown', handler);
      web.window.removeEventListener('keydown', handler);
    }
    try {
      if (_audio.paused && _audio.src.isEmpty) {
        _audio.src = _silentWav;
        _audio.volume = 0.0;
        _audio.play().toDart.then((_) {
          _audio.pause();
          _audio.currentTime = 0;
          _audio.volume = 1.0;
        }).catchError((_) {
          _audio.volume = 1.0;
        });
      }
    } catch (_) {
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
            Uri.parse('$baseUrl/api/tts/speak'),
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
      web.window.removeEventListener('pointerdown', handler);
      web.window.removeEventListener('keydown', handler);
    }
    stop();
  }
}
