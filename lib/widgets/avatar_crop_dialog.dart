import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Interactive circular avatar cropper / adjuster modal.
/// Lets users drag to reposition, zoom in/out, and rotate uploaded photos
/// inside a circular frame before exporting a 256x256 square avatar.
class AvatarCropDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final bool vi;
  final Future<String?> Function(Uint8List pngBytes)? encodeFinal;

  const AvatarCropDialog({
    super.key,
    required this.imageBytes,
    required this.vi,
    this.encodeFinal,
  });

  static Future<String?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    required bool vi,
    Future<String?> Function(Uint8List pngBytes)? encodeFinal,
  }) {
    return showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AvatarCropDialog(
        imageBytes: imageBytes,
        vi: vi,
        encodeFinal: encodeFinal,
      ),
    );
  }

  @override
  State<AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<AvatarCropDialog> {
  static const double _viewportSize = 236.0;
  static const double _exportSize = 256.0;
  static const double _minZoom = 1.0;
  static const double _maxZoom = 3.5;

  ui.Image? _uiImage;
  String? _loadError;
  bool _saving = false;

  double _zoom = 1.0;
  int _quarterTurns = 0;
  Offset _offset = Offset.zero;

  double _gestureStartZoom = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _decodeImage();
  }

  Future<void> _decodeImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _uiImage = frame.image);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = widget.vi
            ? 'Không thể đọc tệp ảnh này. Hãy chọn một ảnh PNG hoặc JPG khác.'
            : 'Could not read this image. Please choose another PNG or JPG photo.';
      });
    }
  }

  @override
  void dispose() {
    _uiImage?.dispose();
    super.dispose();
  }

  double _baseScale(ui.Image img) {
    final effW =
        _quarterTurns.isOdd ? img.height.toDouble() : img.width.toDouble();
    final effH =
        _quarterTurns.isOdd ? img.width.toDouble() : img.height.toDouble();
    return math.max(_viewportSize / effW, _viewportSize / effH);
  }

  Offset _clampOffset(Offset raw, double zoom, [int? turnsOverride]) {
    final img = _uiImage;
    if (img == null) return Offset.zero;
    final turns = turnsOverride ?? _quarterTurns;
    final effW = turns.isOdd ? img.height.toDouble() : img.width.toDouble();
    final effH = turns.isOdd ? img.width.toDouble() : img.height.toDouble();
    final base = math.max(_viewportSize / effW, _viewportSize / effH);
    final totalScale = base * zoom;
    final maxDx = math.max(0.0, (effW * totalScale - _viewportSize) / 2.0);
    final maxDy = math.max(0.0, (effH * totalScale - _viewportSize) / 2.0);
    return Offset(
      raw.dx.clamp(-maxDx, maxDx),
      raw.dy.clamp(-maxDy, maxDy),
    );
  }

  void _resetTransform() {
    setState(() {
      _zoom = 1.0;
      _quarterTurns = 0;
      _offset = Offset.zero;
    });
  }

  void _rotate90() {
    setState(() {
      final nextTurns = (_quarterTurns + 1) % 4;
      // Rotate current pan offset clockwise 90 deg too so center stays intuitive
      final rotatedOffset = Offset(-_offset.dy, _offset.dx);
      _quarterTurns = nextTurns;
      _offset = _clampOffset(rotatedOffset, _zoom, nextTurns);
    });
  }

  Future<void> _exportCropped() async {
    final img = _uiImage;
    if (img == null || _saving) return;
    setState(() => _saving = true);

    try {
      final base = _baseScale(img);
      final totalScale = base * _zoom;
      const ratio = _exportSize / _viewportSize;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        const Rect.fromLTWH(0, 0, _exportSize, _exportSize),
      );
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, _exportSize, _exportSize),
        Paint()..color = Colors.white,
      );
      canvas.translate(
        _exportSize / 2 + _offset.dx * ratio,
        _exportSize / 2 + _offset.dy * ratio,
      );
      canvas.rotate(_quarterTurns * math.pi / 2);
      final drawScale = totalScale * ratio;
      canvas.scale(drawScale, drawScale);
      canvas.drawImage(
        img,
        Offset(-img.width / 2.0, -img.height / 2.0),
        Paint()..filterQuality = FilterQuality.high,
      );

      final rendered = await recorder
          .endRecording()
          .toImage(_exportSize.toInt(), _exportSize.toInt());
      final byteData =
          await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();

      if (byteData == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      final pngBytes = byteData.buffer.asUint8List();
      final encoded = widget.encodeFinal != null
          ? await widget.encodeFinal!(pngBytes)
          : 'data:image/png;base64,${base64Encode(pngBytes)}';

      if (!mounted) return;
      Navigator.of(context).pop(encoded);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vi = widget.vi;
    final img = _uiImage;

    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.teal.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.crop_rounded,
                        color: AppColors.teal, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vi
                              ? 'Chỉnh ảnh cho vừa avatar'
                              : 'Adjust avatar photo',
                          style: AppText.serif(size: 18),
                        ),
                        Text(
                          vi
                              ? 'Kéo để di chuyển · Phóng to hoặc xoay ảnh'
                              : 'Drag to move · Zoom or rotate to frame',
                          style: AppText.sans(
                              size: 11.8, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: vi ? 'Đóng' : 'Close',
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close,
                        size: 20, color: AppColors.muted),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_loadError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    _loadError!,
                    textAlign: TextAlign.center,
                    style: AppText.sans(size: 13.5, color: AppColors.pink),
                  ),
                )
              else if (img == null)
                const SizedBox(
                  height: _viewportSize,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.teal),
                  ),
                )
              else ...[
                Container(
                  width: _viewportSize,
                  height: _viewportSize,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2421),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.teal.withOpacity(0.16),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Listener(
                      onPointerSignal: (event) {
                        if (event is PointerScrollEvent) {
                          GestureBinding.instance.pointerSignalResolver
                              .register(event, (PointerSignalEvent resolved) {
                            final scroll = resolved as PointerScrollEvent;
                            final factor = scroll.scrollDelta.dy > 0 ? 0.9 : 1.11;
                            final nextZoom =
                                (_zoom * factor).clamp(_minZoom, _maxZoom);
                            if (nextZoom != _zoom && mounted) {
                              setState(() {
                                _zoom = nextZoom;
                                _offset = _clampOffset(_offset, nextZoom);
                              });
                            }
                          });
                        }
                      },
                      child: GestureDetector(
                      onScaleStart: (details) {
                        _gestureStartZoom = _zoom;
                        _gestureStartOffset = _offset;
                        _gestureStartFocal = details.localFocalPoint;
                      },
                      onScaleUpdate: (details) {
                        final nextZoom = (_gestureStartZoom * details.scale)
                            .clamp(_minZoom, _maxZoom);
                        final delta =
                            details.localFocalPoint - _gestureStartFocal;
                        setState(() {
                          _zoom = nextZoom;
                          _offset = _clampOffset(
                            _gestureStartOffset + delta,
                            nextZoom,
                          );
                        });
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          OverflowBox(
                            maxWidth: double.infinity,
                            maxHeight: double.infinity,
                            child: Transform.translate(
                              offset: _offset,
                              child: Transform.rotate(
                                angle: _quarterTurns * math.pi / 2,
                                child: SizedBox(
                                  width:
                                      img.width * _baseScale(img) * _zoom,
                                  height:
                                      img.height * _baseScale(img) * _zoom,
                                  child: RawImage(
                                    image: img,
                                    fit: BoxFit.fill,
                                    filterQuality: FilterQuality.medium,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _CircleCropOverlayPainter(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    IconButton(
                      tooltip: vi ? 'Thu nhỏ' : 'Zoom out',
                      onPressed: () {
                        final next = (_zoom - 0.25).clamp(_minZoom, _maxZoom);
                        setState(() {
                          _zoom = next;
                          _offset = _clampOffset(_offset, next);
                        });
                      },
                      icon: const Icon(Icons.zoom_out_rounded,
                          size: 20, color: AppColors.textSoft),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppColors.teal,
                          inactiveTrackColor: AppColors.teal.withOpacity(0.18),
                          thumbColor: AppColors.teal,
                          overlayColor: AppColors.teal.withOpacity(0.14),
                          trackHeight: 4,
                        ),
                        child: Slider(
                          value: _zoom,
                          min: _minZoom,
                          max: _maxZoom,
                          onChanged: (val) {
                            setState(() {
                              _zoom = val;
                              _offset = _clampOffset(_offset, val);
                            });
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: vi ? 'Phóng to' : 'Zoom in',
                      onPressed: () {
                        final next = (_zoom + 0.25).clamp(_minZoom, _maxZoom);
                        setState(() {
                          _zoom = next;
                          _offset = _clampOffset(_offset, next);
                        });
                      },
                      icon: const Icon(Icons.zoom_in_rounded,
                          size: 20, color: AppColors.textSoft),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSoft,
                        side: BorderSide(
                            color: AppColors.lavender.withOpacity(0.35)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                      ),
                      onPressed: _saving ? null : _rotate90,
                      icon: const Icon(Icons.rotate_right_rounded, size: 17),
                      label: Text(
                        vi ? 'Xoay 90°' : 'Rotate 90°',
                        style: AppText.sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: AppColors.text),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.muted,
                        side: BorderSide(
                            color: AppColors.muted.withOpacity(0.28)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                      ),
                      onPressed: _saving ? null : _resetTransform,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: Text(
                        vi ? 'Đặt lại' : 'Reset',
                        style: AppText.sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: AppColors.textSoft),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSoft,
                        side: BorderSide(
                            color: AppColors.muted.withOpacity(0.3)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: Text(
                        vi ? 'Hủy' : 'Cancel',
                        style: AppText.sans(
                            size: 13.5,
                            weight: FontWeight.w600,
                            color: AppColors.textSoft),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: (img == null || _saving)
                          ? null
                          : _exportCropped,
                      icon: _saving
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        vi ? 'Dùng ảnh này' : 'Apply photo',
                        style: AppText.sans(
                            size: 13.5,
                            weight: FontWeight.w600,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleCropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final circlePath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    final outerPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      circlePath,
    );

    canvas.drawPath(
      outerPath,
      Paint()..color = Colors.black.withOpacity(0.55),
    );

    // Thin circular ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withOpacity(0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Subtle guide crosshairs inside circle
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.18)
      ..strokeWidth = 0.8;
    canvas.save();
    canvas.clipPath(circlePath);
    for (final t in const [1 / 3, 2 / 3]) {
      final dx = size.width * t;
      final dy = size.height * t;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), gridPaint);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), gridPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CircleCropOverlayPainter oldDelegate) => false;
}
