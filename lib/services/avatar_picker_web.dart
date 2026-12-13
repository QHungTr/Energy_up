import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:convert';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../theme/app_theme.dart';
import '../widgets/avatar_crop_dialog.dart';

/// Cross-browser Web avatar uploader + live WebRTC circular camera capture.
/// Uploaded photos open an interactive circular adjuster modal so the user
/// can pan, zoom, and rotate before exporting a 256x256 JPEG (~15-25 KB).
class AvatarPickerService {
  static const int _targetSize = 256;

  static Future<String?> pickImageFromDevice({
    BuildContext? context,
    bool vi = true,
    bool useCamera = false,
  }) {
    final completer = Completer<String?>();
    final input = web.document.createElement('input') as web.HTMLInputElement
      ..type = 'file'
      ..accept = 'image/*'
      ..style.display = 'none';

    if (useCamera) {
      input.setAttribute('capture', 'user');
    }

    web.document.body?.appendChild(input);

    var completed = false;
    void finish(String? value) {
      if (completed) return;
      completed = true;
      input.remove();
      if (!completer.isCompleted) completer.complete(value);
    }

    input.onChange.listen((_) {
      final files = input.files;
      final file = files != null && files.length > 0 ? files.item(0) : null;
      if (file == null) {
        finish(null);
        return;
      }

      final reader = web.FileReader();
      web.EventStreamProviders.loadEndEvent.forTarget(reader).listen((_) async {
        final raw = reader.result;
        if (raw == null) {
          finish(null);
          return;
        }
        try {
          final dataUrl = (raw as JSString).toDart;
          if (context != null && context.mounted) {
            final rawBytes = UriData.parse(dataUrl).contentAsBytes();
            final adjusted = await AvatarCropDialog.show(
              context,
              imageBytes: rawBytes,
              vi: vi,
              encodeFinal: _encodePngBytesToJpegDataUrl,
            );
            finish(adjusted);
            return;
          }
          final cropped = await _cropImageSourceToSquareJpeg(dataUrl);
          finish(cropped);
        } catch (_) {
          finish(null);
        }
      });
      web.EventStreamProviders.errorEvent
          .forTarget(reader)
          .listen((_) => finish(null));
      reader.readAsDataURL(file);
    });

    // If user cancels the file dialog cleanly, resolve after window regains focus
    StreamSubscription<web.Event>? focusSub;
    focusSub =
        web.EventStreamProviders.focusEvent.forTarget(web.window).listen((_) {
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        focusSub?.cancel();
        if (!completed &&
            (input.files == null || input.files!.length == 0)) {
          finish(null);
        }
      });
    });

    input.click();
    return completer.future;
  }

  static Future<String?> _encodePngBytesToJpegDataUrl(Uint8List pngBytes) {
    final pngUrl = 'data:image/png;base64,${base64Encode(pngBytes)}';
    return _cropImageSourceToSquareJpeg(pngUrl);
  }

  static Future<String?> _cropImageSourceToSquareJpeg(String src) {
    final completer = Completer<String?>();
    final img = web.HTMLImageElement();

    img.onLoad.listen((_) {
      try {
        final nw = img.naturalWidth;
        final nh = img.naturalHeight;
        if (nw <= 0 || nh <= 0) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        final side = math.min(nw, nh).toDouble();
        final sx = (nw - side) / 2.0;
        final sy = (nh - side) / 2.0;

        final canvas =
            web.document.createElement('canvas') as web.HTMLCanvasElement
              ..width = _targetSize
              ..height = _targetSize;
        final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
        if (ctx == null) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        ctx.drawImage(
          img,
          sx,
          sy,
          side,
          side,
          0,
          0,
          _targetSize.toDouble(),
          _targetSize.toDouble(),
        );
        final out = canvas.toDataURL('image/jpeg', 0.86.toJS);
        if (!completer.isCompleted) completer.complete(out);
      } catch (_) {
        if (!completer.isCompleted) completer.complete(null);
      }
    });
    img.onError.listen((_) {
      if (!completer.isCompleted) completer.complete(null);
    });
    img.src = src;
    return completer.future;
  }

  /// Opens a circular live WebRTC camera preview dialog so the user can snap
  /// a photo right in Chrome/Edge/Safari, or fall back to device file/camera.
  static Future<String?> showCameraCaptureDialog(
    BuildContext context, {
    required bool vi,
  }) {
    return showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _WebCameraCaptureDialog(vi: vi),
    );
  }
}

class _WebCameraCaptureDialog extends StatefulWidget {
  final bool vi;
  const _WebCameraCaptureDialog({required this.vi});

  @override
  State<_WebCameraCaptureDialog> createState() =>
      _WebCameraCaptureDialogState();
}

class _WebCameraCaptureDialogState extends State<_WebCameraCaptureDialog> {
  static int _camSeq = 0;
  late final String _viewType;
  web.HTMLVideoElement? _videoEl;
  web.MediaStream? _stream;
  bool _starting = true;
  String? _errorMsg;
  String? _capturedDataUrl;

  @override
  void initState() {
    super.initState();
    _camSeq++;
    _viewType = 'energyup-avatar-cam-$_camSeq';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final video = web.document.createElement('video') as web.HTMLVideoElement
        ..autoplay = true
        ..muted = true
        ..playsInline = true
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = 'cover'
        ..style.transform = 'scaleX(-1)'
        ..style.borderRadius = '999px';
      _videoEl = video;
      if (_stream != null) {
        video.srcObject = _stream;
      }
      return video;
    });
    _startCamera();
  }

  Future<void> _startCamera() async {
    setState(() {
      _starting = true;
      _errorMsg = null;
      _capturedDataUrl = null;
    });
    try {
      final constraints = web.MediaStreamConstraints(
        audio: false.toJS,
        video: <String, Object>{
          'facingMode': 'user',
          'width': {'ideal': 640},
          'height': {'ideal': 640},
        }.jsify()!,
      );
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(constraints)
          .toDart;
      if (!mounted) {
        _stopStreamTracks(stream);
        return;
      }
      _stream = stream;
      _videoEl?.srcObject = stream;
      await _videoEl?.play().toDart.catchError((_) => null);
      if (mounted) {
        setState(() => _starting = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _errorMsg = widget.vi
            ? 'Không mở được camera trực tiếp trên trình duyệt này. Bạn có thể bấm nút bên dưới để chụp từ camera máy hoặc chọn ảnh.'
            : 'Could not start live webcam in this browser. Tap below to open device camera or pick an image.';
      });
    }
  }

  void _stopStreamTracks([web.MediaStream? target]) {
    final s = target ?? _stream;
    if (s == null) return;
    final tracks = s.getTracks().toDart;
    for (final t in tracks) {
      t.stop();
    }
    if (target == null) _stream = null;
  }

  void _snapPhoto() {
    final video = _videoEl;
    if (video == null || video.videoWidth <= 0 || video.videoHeight <= 0) return;

    final vw = video.videoWidth;
    final vh = video.videoHeight;
    final side = math.min(vw, vh).toDouble();
    final sx = (vw - side) / 2.0;
    final sy = (vh - side) / 2.0;
    const target = AvatarPickerService._targetSize;

    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
      ..width = target
      ..height = target;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) return;

    // Mirror horizontally to match natural front-camera preview
    ctx.save();
    ctx.translate(target.toDouble(), 0);
    ctx.scale(-1, 1);
    ctx.drawImage(
      video,
      sx,
      sy,
      side,
      side,
      0,
      0,
      target.toDouble(),
      target.toDouble(),
    );
    ctx.restore();

    final out = canvas.toDataURL('image/jpeg', 0.86.toJS);
    setState(() => _capturedDataUrl = out);
  }

  Uint8List? _decodeSnapshot(String dataUrl) {
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _stopStreamTracks();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vi = widget.vi;
    final snapBytes =
        _capturedDataUrl != null ? _decodeSnapshot(_capturedDataUrl!) : null;

    return AlertDialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        vi ? 'Chụp ảnh đại diện' : 'Take profile photo',
        style: AppText.serif(size: 19, color: AppColors.text),
      ),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_errorMsg != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.lavender.withOpacity(0.25)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.videocam_off_outlined,
                        size: 36, color: AppColors.lavender),
                    const SizedBox(height: 10),
                    Text(
                      _errorMsg!,
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                          size: 12.8, color: AppColors.textSoft, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        final picked =
                            await AvatarPickerService.pickImageFromDevice(
                          context: context,
                          vi: vi,
                          useCamera: true,
                        );
                        if (picked != null && context.mounted) {
                          Navigator.of(context).pop(picked);
                        }
                      },
                      icon: const Icon(Icons.camera_alt_rounded, size: 17),
                      label: Text(
                        vi ? 'Mở camera / chọn ảnh' : 'Open camera / photo',
                        style: AppText.sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.canvas,
                  border: Border.all(
                      color: AppColors.lavender.withOpacity(0.45), width: 3),
                ),
                child: ClipOval(
                  child: snapBytes != null
                      ? Image.memory(snapBytes, fit: BoxFit.cover)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            HtmlElementView(viewType: _viewType),
                            if (_starting)
                              const Center(
                                child: CircularProgressIndicator(
                                    color: AppColors.lavender),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(vi ? 'Hủy' : 'Cancel',
              style: AppText.sans(color: AppColors.muted)),
        ),
        if (_errorMsg == null && _capturedDataUrl == null && !_starting)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.lavender),
            onPressed: _snapPhoto,
            icon: const Icon(Icons.camera_rounded, size: 18),
            label: Text(vi ? 'Chụp ngay' : 'Capture',
                style: AppText.sans(
                    weight: FontWeight.w600, color: Colors.white)),
          ),
        if (_capturedDataUrl != null) ...[
          TextButton(
            onPressed: () => setState(() => _capturedDataUrl = null),
            child: Text(vi ? 'Chụp lại' : 'Retake',
                style: AppText.sans(
                    weight: FontWeight.w600, color: AppColors.gold)),
          ),
          if (snapBytes != null)
            TextButton(
              onPressed: () async {
                final adjusted = await AvatarCropDialog.show(
                  context,
                  imageBytes: snapBytes,
                  vi: vi,
                  encodeFinal:
                      AvatarPickerService._encodePngBytesToJpegDataUrl,
                );
                if (adjusted != null && context.mounted) {
                  Navigator.of(context).pop(adjusted);
                }
              },
              child: Text(vi ? 'Căn chỉnh' : 'Adjust',
                  style: AppText.sans(
                      weight: FontWeight.w600, color: AppColors.lavender)),
            ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            onPressed: () => Navigator.of(context).pop(_capturedDataUrl),
            child: Text(vi ? 'Dùng ảnh này' : 'Use photo',
                style: AppText.sans(
                    weight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ],
    );
  }
}
