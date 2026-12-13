import 'package:flutter/material.dart';

/// Stubbed avatar upload/camera helper for non-web/VM test targets.
class AvatarPickerService {
  static Future<String?> pickImageFromDevice({
    BuildContext? context,
    bool vi = true,
    bool useCamera = false,
  }) async =>
      null;

  static Future<String?> showCameraCaptureDialog(
    BuildContext context, {
    required bool vi,
  }) async {
    return pickImageFromDevice(context: context, vi: vi, useCamera: true);
  }
}
