import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Real-time interactive Three.js 3D Doctor companion embedded on Flutter Web.
class Chibi3dView extends StatefulWidget {
  final String mood; // idle | listening | thinking | speaking | happy | alert | care | check | dance | sad | cry | love | surprise
  final String emotion; // neutral | happy | dance | sad | cry | care | love | surprise | check | alert
  final String lang; // vi | en
  final String doctorName;
  final bool interactive;
  final String? emote; // wave | dance | cry | love | surprise | check | reset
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
  static int _viewSeq = 0;
  late final String _viewType;
  web.HTMLIFrameElement? _iframe;
  StreamSubscription<web.MessageEvent>? _msgSub;

  @override
  void initState() {
    super.initState();
    _viewSeq++;
    _viewType = 'energyup-doctor-3d-$_viewSeq';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final el = web.HTMLIFrameElement()
        ..src = './chibi_3d.html?v=5'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '20px'
        ..style.pointerEvents = widget.interactive ? 'auto' : 'none'
        ..allow = 'microphone; autoplay';
      el.onLoad.listen((_) => _syncState());
      _iframe = el;
      return el;
    });

    _msgSub = web.window.onMessage.listen((event) {
      final raw = event.data?.dartify();
      if (raw is Map) {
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
  }

  void _applyPointerEvents() {
    final pe = widget.interactive ? 'auto' : 'none';
    _iframe?.style.pointerEvents = pe;
    final parent = _iframe?.parentElement;
    if (parent != null) {
      parent.setAttribute('style', '${parent.getAttribute('style') ?? ''};pointer-events:$pe;');
    }
  }

  @override
  void didUpdateWidget(covariant Chibi3dView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interactive != widget.interactive) {
      _applyPointerEvents();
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

  void _syncState() {
    final payload = <String, Object>{
      'type': 'state',
      'mood': widget.mood,
      'emotion': widget.emotion,
      'lang': widget.lang,
      'doctorName': widget.doctorName,
    }.jsify();
    _iframe?.contentWindow?.postMessage(payload, '*'.toJS);
  }

  void _sendEmote(String emoteName) {
    final payload = <String, Object>{
      'type': 'emote',
      'emote': emoteName,
    }.jsify();
    _iframe?.contentWindow?.postMessage(payload, '*'.toJS);
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
