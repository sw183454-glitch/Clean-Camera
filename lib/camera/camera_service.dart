import 'dart:io';

import 'package:camera/camera.dart';

class CameraService {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  bool _isFront = false;
  bool _audioEnabled = false;

  CameraController? get controller => _controller;
  bool get isFrontCamera => _isFront;

  Future<void> initialize() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) throw StateError('Kamera tidak ditemukan.');
    _cameraIndex = _cameras.indexWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
    );
    if (_cameraIndex < 0) _cameraIndex = 0;
    await _createController(enableAudio: false);
  }

  Future<void> switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _createController(enableAudio: _audioEnabled);
  }

  Future<void> _createController({required bool enableAudio}) async {
    final previous = _controller;
    _controller = null;
    await previous?.dispose();
    final camera = _cameras[_cameraIndex];
    _isFront = camera.lensDirection == CameraLensDirection.front;
    final controller = CameraController(
      camera,
      ResolutionPreset.max,
      enableAudio: enableAudio,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    _controller = controller;
    await controller.initialize();
    _audioEnabled = enableAudio;
    await controller.setFocusMode(FocusMode.auto);
    await controller.setExposureMode(ExposureMode.auto);
  }

  Future<File> takePhoto() async {
    final controller = _requireController();
    if (controller.value.isTakingPicture) {
      throw StateError('Foto sebelumnya masih diproses.');
    }
    final image = await controller.takePicture();
    return File(image.path);
  }

  Future<void> setTorch(bool enabled) async {
    await _requireController().setFlashMode(
      enabled ? FlashMode.torch : FlashMode.off,
    );
  }

  Future<void> focusAt(Offset normalizedPoint) async {
    final controller = _requireController();
    await controller.setFocusPoint(normalizedPoint);
    await controller.setExposurePoint(normalizedPoint);
  }

  Future<(double, double)> exposureRange() async {
    final controller = _requireController();
    return (
      await controller.getMinExposureOffset(),
      await controller.getMaxExposureOffset(),
    );
  }

  Future<void> setExposure(double value) =>
      _requireController().setExposureOffset(value);

  Future<void> startVideo({required bool withAudio}) async {
    await configureAudio(withAudio);
    final controller = _requireController();
    if (controller.value.isRecordingVideo) return;
    await controller.startVideoRecording();
  }

  Future<void> configureAudio(bool enabled) async {
    if (_audioEnabled != enabled) {
      await _createController(enableAudio: enabled);
    }
  }

  Future<File> stopVideo() async {
    final controller = _requireController();
    final video = await controller.stopVideoRecording();
    return File(video.path);
  }

  Future<void> pauseVideo() async {
    final controller = _requireController();
    if (controller.value.isRecordingVideo &&
        controller.value.isRecordingPaused == false) {
      await controller.pauseVideoRecording();
    }
  }

  Future<void> resumeVideo() async {
    final controller = _requireController();
    if (controller.value.isRecordingPaused) {
      await controller.resumeVideoRecording();
    }
  }

  CameraController _requireController() {
    final current = _controller;
    if (current == null || !current.value.isInitialized) {
      throw StateError('Kamera belum siap.');
    }
    return current;
  }

  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}
