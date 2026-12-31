import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';

/// Coordinates the camera plugin's available short motion-clip capture.
///
/// The camera plugin does not expose encoded rolling pre-roll frames. This
/// fallback records a short clip after the still is captured; true iOS Live
/// Photo is native to iOS via AVFoundation/Swift. Flutter on Android stores a
/// JPG+MP4 bundle. HEIC is only possible on iOS when available; JPEG is default.
class LiveBuffer {
  const LiveBuffer(this._controller);

  final CameraController _controller;

  Future<File> captureMotionClip() async {
    if (_controller.value.isRecordingVideo) {
      throw StateError('Kamera sedang merekam video.');
    }
    await _controller.startVideoRecording();
    await Future<void>.delayed(const Duration(seconds: 3));
    final file = await _controller.stopVideoRecording();
    return File(file.path);
  }
}
