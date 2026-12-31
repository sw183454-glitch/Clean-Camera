import 'dart:async';
import 'dart:io';
import 'dart:ui' show FontFeature;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../camera/camera_service.dart';
import '../camera/live_buffer.dart';
import '../core/permissions.dart';
import '../storage/media_storage.dart';
import 'gallery_screen.dart';

enum CaptureMode { photo, video }

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final _camera = CameraService();
  final _permissions = const Permissions();
  final _storage = MediaStorage();
  CaptureMode _mode = CaptureMode.photo;
  bool _ready = false;
  bool _cameraDenied = false;
  bool _torch = false;
  bool _live = false;
  bool _microphone = true;
  bool _recording = false;
  bool _paused = false;
  bool _busy = false;
  String _ratio = '4:3';
  String? _initializationError;
  Offset? _focusPosition;
  double _exposure = 0;
  double _minExposure = -2;
  double _maxExposure = 2;
  late Future<List<MediaEntry>> _galleryEntries;
  Duration _recorded = Duration.zero;
  DateTime? _recordStarted;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _galleryEntries = _storage.listMedia();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final granted = await _permissions.requestCamera();
      if (!granted) {
        if (mounted) setState(() => _cameraDenied = true);
        return;
      }
      await _camera.initialize();
      final range = await _camera.exposureRange();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _minExposure = range.$1;
        _maxExposure = range.$2;
        _exposure = 0.clamp(range.$1, range.$2).toDouble();
      });
    } catch (error) {
      if (mounted) setState(() => _initializationError = error.toString());
    }
  }

  Future<void> _takePhoto() async {
    if (_busy || !_ready) return;
    setState(() => _busy = true);
    try {
      final photo = await _camera.takePhoto();
      if (_live && _mode == CaptureMode.photo) {
        final hasMic =
            _microphone ? await _permissions.requestMicrophone() : false;
        if (_microphone && !hasMic && mounted) {
          setState(() => _microphone = false);
        }
        await _camera.configureAudio(hasMic);
        final clip = await LiveBuffer(_camera.controller!).captureMotionClip();
        await _storage.saveLivePhoto(
          imageSource: photo,
          videoSource: clip,
          hasAudio: hasMic,
        );
        await _deleteTemp(photo);
        await _deleteTemp(clip);
        _toast('Live Photo disimpan');
      } else {
        final saved = await _storage.savePhoto(photo);
        await _deleteTemp(photo, except: saved);
        _toast('Foto disimpan');
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleVideo() async {
    if (_busy) return;
    if (_recording) {
      setState(() => _busy = true);
      _timer?.cancel();
      try {
        final video = await _camera.stopVideo();
        final saved = await _storage.saveVideo(video);
        await _deleteTemp(video, except: saved);
        if (mounted) {
          setState(() {
            _recording = false;
            _paused = false;
            _recorded = Duration.zero;
          });
        }
        _toast('Video disimpan');
      } catch (error) {
        _showError(error);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    try {
      var withAudio = false;
      if (_microphone) withAudio = await _permissions.requestMicrophone();
      await _camera.startVideo(withAudio: withAudio);
      if (!mounted) return;
      setState(() {
        _recording = true;
        _paused = false;
        _recorded = Duration.zero;
        _recordStarted = DateTime.now();
        _microphone = withAudio;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_paused && mounted && _recordStarted != null) {
          setState(() {
            _recorded = DateTime.now().difference(_recordStarted!);
          });
        }
      });
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _togglePause() async {
    try {
      if (_paused) {
        await _camera.resumeVideo();
        _recordStarted = DateTime.now().subtract(_recorded);
      } else {
        await _camera.pauseVideo();
      }
      if (mounted) setState(() => _paused = !_paused);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _switchCamera() async {
    try {
      await _camera.switchCamera();
      if (mounted) setState(() {});
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _camera.setTorch(!_torch);
      if (mounted) setState(() => _torch = !_torch);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _focus(TapDownDetails details, Size size) async {
    final position = Offset(
      (details.localPosition.dx / size.width).clamp(0, 1).toDouble(),
      (details.localPosition.dy / size.height).clamp(0, 1).toDouble(),
    );
    try {
      await _camera.focusAt(position);
      final range = await _camera.exposureRange();
      if (!mounted) return;
      setState(() {
        _focusPosition = details.localPosition;
        _minExposure = range.$1;
        _maxExposure = range.$2;
        _exposure = 0.clamp(range.$1, range.$2).toDouble();
      });
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _focusPosition = null);
      });
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteTemp(File file, {File? except}) async {
    if (except?.path == file.path) return;
    if (await file.exists()) await file.delete();
  }

  void _showError(Object error) {
    if (!mounted) return;
    final text = error.toString();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _toast(String message) {
    if (!mounted) return;
    _galleryEntries = _storage.listMedia();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _openGallery() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GalleryScreen(storage: _storage),
      ),
    );
    if (mounted) {
      setState(() => _galleryEntries = _storage.listMedia());
    }
  }

  String _formatTime(Duration value) =>
      '${value.inMinutes.remainder(60).toString().padLeft(2, '0')}:'
      '${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_cameraDenied) return _permissionScreen();
    if (_initializationError != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.camera_alt_outlined, size: 52),
                const SizedBox(height: 16),
                Text(
                  'Kamera tidak dapat dibuka: $_initializationError',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _initializationError = null;
                      _ready = false;
                    });
                    _initialize();
                  },
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final controller = _camera.controller;
    if (!_ready || controller == null || !controller.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              _cameraPreview(controller),
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTapDown: (details) => _focus(details, size),
                child: const SizedBox.expand(),
              ),
              if (_focusPosition != null)
                Positioned(
                  left: _focusPosition!.dx - 26,
                  top: _focusPosition!.dy - 26,
                  child: IgnorePointer(
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.amber, width: 1.5),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Column(
                  children: [
                    _topBar(),
                    const Spacer(),
                    if (_focusPosition != null) _exposureControl(),
                    if (_recording) _recordingIndicator(),
                    _modePicker(),
                    _shutterBar(),
                  ],
                ),
              ),
              if (_busy)
                const ColoredBox(
                  color: Color(0x55000000),
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _cameraPreview(CameraController controller) {
    final nativeAspect = controller.value.aspectRatio;
    // The selected crop is a preview framing guide; capture dimensions remain
    // those provided by the active camera sensor.
    final targetAspect = switch (_ratio) {
      '16:9' => 16 / 9,
      'Full' => MediaQuery.sizeOf(context).aspectRatio,
      _ => 4 / 3,
    };
    final scale = nativeAspect > targetAspect
        ? nativeAspect / targetAspect
        : targetAspect / nativeAspect;
    return ClipRect(
      child: Transform.scale(
        scale: scale,
        child: Center(child: CameraPreview(controller)),
      ),
    );
  }

  Widget _topBar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _roundButton(
              icon: _torch ? Icons.flash_on : Icons.flash_off,
              label: 'Flash',
              active: _torch,
              onTap: _recording ? null : _toggleTorch,
            ),
            _pill(
              text: 'LIVE ${_live ? 'ON' : 'OFF'}',
              active: _live,
              onTap: _recording
                  ? null
                  : () => setState(() => _live = !_live),
            ),
            PopupMenuButton<String>(
              initialValue: _ratio,
              color: const Color(0xFF202020),
              onSelected: (value) => setState(() => _ratio = value),
              itemBuilder: (context) => const [
                PopupMenuItem(value: '4:3', child: Text('4:3')),
                PopupMenuItem(value: '16:9', child: Text('16:9')),
                PopupMenuItem(value: 'Full', child: Text('Full')),
              ],
              child: _topLabel(_ratio, Icons.crop),
            ),
            _roundButton(
              icon: _microphone ? Icons.mic : Icons.mic_off,
              label: 'Mic',
              active: _microphone,
              onTap: _recording
                  ? null
                  : () => setState(() => _microphone = !_microphone),
            ),
          ],
        ),
      );

  Widget _modePicker() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _modeText(CaptureMode.photo, 'FOTO'),
            const SizedBox(width: 28),
            _modeText(CaptureMode.video, 'VIDEO'),
          ],
        ),
      );

  Widget _shutterBar() => Container(
        color: Colors.black,
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 22),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _galleryButton(),
            GestureDetector(
              onTap: _mode == CaptureMode.photo ? _takePhoto : _toggleVideo,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _recording ? Colors.red : Colors.white,
                  border: Border.all(color: Colors.white, width: 5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 8),
                  ],
                ),
                child: Center(
                  child: _recording
                      ? const Icon(Icons.stop, color: Colors.white, size: 34)
                      : Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ),
            _sideControl(
              icon: Icons.flip_camera_android,
              onTap: _recording ? null : _switchCamera,
            ),
          ],
        ),
      );

  Widget _recordingIndicator() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.circle, color: Colors.red, size: 11),
            const SizedBox(width: 8),
            Text(
              _formatTime(_recorded),
              style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
            ),
            const SizedBox(width: 14),
            IconButton(
              onPressed: _togglePause,
              icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
            ),
          ],
        ),
      );

  Widget _exposureControl() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 38, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.exposure, size: 18),
            Expanded(
              child: Slider(
                min: _minExposure,
                max: _maxExposure,
                value: _exposure.clamp(_minExposure, _maxExposure).toDouble(),
                onChanged: (value) async {
                  setState(() => _exposure = value);
                  try {
                    await _camera.setExposure(value);
                  } catch (error) {
                    _showError(error);
                  }
                },
              ),
            ),
          ],
        ),
      );

  Widget _modeText(CaptureMode mode, String label) => GestureDetector(
        onTap: _recording ? null : () => setState(() => _mode = mode),
        child: Text(
          label,
          style: TextStyle(
            color: _mode == mode ? Colors.white : Colors.white54,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      );

  Widget _roundButton({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback? onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: active ? Colors.amber : Colors.white),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 10)),
          ],
        ),
      );

  Widget _pill({
    required String text,
    required bool active,
    required VoidCallback? onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: active ? Colors.white : const Color(0xAA222222),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: active ? Colors.black : Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );

  Widget _topLabel(String text, IconData icon) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 3),
          Text(text, style: const TextStyle(fontSize: 10)),
        ],
      );

  Widget _sideControl({required IconData icon, required VoidCallback? onTap}) =>
      IconButton(
        onPressed: onTap,
        icon: Icon(icon, size: 28, color: Colors.white),
      );

  Widget _galleryButton() => GestureDetector(
        onTap: _recording ? null : _openGallery,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF202020),
              border: Border.all(color: Colors.white54),
              borderRadius: BorderRadius.circular(9),
            ),
            child: FutureBuilder<List<MediaEntry>>(
              future: _galleryEntries,
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Icon(Icons.photo_library_outlined, size: 23);
                }
                final latest = snapshot.data!.first;
                return latest.isVideo
                    ? const Icon(Icons.play_arrow, size: 27)
                    : Image.file(latest.thumbnailFile, fit: BoxFit.cover);
              },
            ),
          ),
        ),
      );

  Widget _permissionScreen() => Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined, size: 58),
                const SizedBox(height: 20),
                const Text(
                  'Izin kamera dibutuhkan',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Izinkan akses kamera di Pengaturan agar aplikasi dapat mengambil foto dan video.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _permissions.openSettings,
                  child: const Text('Buka Pengaturan'),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  void dispose() {
    _timer?.cancel();
    _camera.dispose();
    super.dispose();
  }
}
