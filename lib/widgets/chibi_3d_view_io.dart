import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chibi_3d_view_stub.dart' as fallback;

/// Real-time interactive Three.js 3D Doctor on iOS via native WKWebView (`energyup/chibi3d`),
/// falling back cleanly to the tilt card on Android / desktop / headless tests.
class Chibi3dView extends StatefulWidget {
  final String mood;
  final String emotion;
  final String lang;
  final String doctorName;
  final bool interactive;
  final String? emote;
  final int emoteSeq;
  final double height;
  final VoidCallback? onTap;
  final ValueChanged<String>? onEmote;

  const Chibi3dView({
    super.key,
    required this.mood,
    this.emotion = 'neutral',
    required this.lang,
    this.doctorName = '',
    this.interactive = true,
    this.emote,
    this.emoteSeq = 0,
    this.height = 330,
    this.onTap,
    this.onEmote,
  });

  @override
  State<Chibi3dView> createState() => _Chibi3dViewState();
}

class _Chibi3dViewState extends State<Chibi3dView> {
  MethodChannel? _channel;

  bool get _useNativeIosWebView =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  void _onPlatformViewCreated(int viewId) {
    _channel = MethodChannel('energyup/chibi3d_$viewId');
    _channel?.setMethodCallHandler((call) async {
      if (call.method == 'onMessage' && call.arguments is Map) {
        final raw = Map<dynamic, dynamic>.from(call.arguments as Map);
        final type = raw['type']?.toString();
        if (type == 'chibi_emote') {
          final emoteName = raw['emote']?.toString() ?? 'wave';
          if (widget.onEmote != null) {
            widget.onEmote!(emoteName);
          } else {
            widget.onTap?.call();
          }
        } else if (type == 'chibi_tap') {
          if (widget.onEmote != null) {
            widget.onEmote!('wave');
          } else {
            widget.onTap?.call();
          }
        }
      }
    });
    _syncState();
  }

  Map<String, Object> _statePayload() => {
        'type': 'state',
        'mood': widget.mood,
        'emotion': widget.emotion,
        'lang': widget.lang,
        'doctorName': widget.doctorName,
        'interactive': widget.interactive,
      };

  void _syncState() {
    _channel?.invokeMethod<void>('syncState', _statePayload()).ignore();
  }

  void _sendEmote(String emoteName) {
    _channel
        ?.invokeMethod<void>('sendEmote', {'type': 'emote', 'emote': emoteName})
        .ignore();
  }

  @override
  void didUpdateWidget(covariant Chibi3dView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_useNativeIosWebView) return;
    if (oldWidget.interactive != widget.interactive) {
      _channel
          ?.invokeMethod<void>('setInteractive', widget.interactive)
          .ignore();
    }
    if (oldWidget.mood != widget.mood ||
        oldWidget.emotion != widget.emotion ||
        oldWidget.lang != widget.lang ||
        oldWidget.doctorName != widget.doctorName) {
      _syncState();
    }
    if (oldWidget.emoteSeq != widget.emoteSeq &&
        widget.emote != null &&
        widget.emote!.isNotEmpty) {
      _sendEmote(widget.emote!);
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_useNativeIosWebView) {
      return fallback.Chibi3dView(
        mood: widget.mood,
        emotion: widget.emotion,
        lang: widget.lang,
        doctorName: widget.doctorName,
        interactive: widget.interactive,
        emote: widget.emote,
        emoteSeq: widget.emoteSeq,
        height: widget.height,
        onTap: widget.onTap,
        onEmote: widget.onEmote,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: UiKitView(
          viewType: 'energyup/chibi3d',
          layoutDirection: TextDirection.ltr,
          creationParams: _statePayload(),
          creationParamsCodec: const StandardMessageCodec(),
          gestureRecognizers: widget.interactive
              ? <Factory<OneSequenceGestureRecognizer>>{
                  Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
                }
              : const <Factory<OneSequenceGestureRecognizer>>{},
          onPlatformViewCreated: _onPlatformViewCreated,
        ),
      ),
    );
  }
}
