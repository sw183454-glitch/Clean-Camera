import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../storage/live_photo.dart';
import '../storage/media_storage.dart';

class LivePhotoViewer extends StatefulWidget {
  const LivePhotoViewer({
    required this.livePhoto,
    required this.storage,
    required this.onDelete,
    super.key,
  });

  final LivePhoto livePhoto;
  final MediaStorage storage;
  final Future<void> Function() onDelete;

  @override
  State<LivePhotoViewer> createState() => _LivePhotoViewerState();
}

class _LivePhotoViewerState extends State<LivePhotoViewer> {
  late final VideoPlayerController _video;
  bool _videoReady = false;
  double _positionMs = 0;

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.file(widget.livePhoto.video);
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _video.initialize();
      await _video.setLooping(true);
      if (mounted) setState(() => _videoReady = true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Klip Live gagal dibuka: $error')),
        );
      }
    }
  }

  Future<void> _startPlayback() async {
    if (!_videoReady) return;
    await _video.seekTo(Duration(milliseconds: _positionMs.round()));
    await _video.play();
    if (mounted) setState(() {});
  }

  Future<void> _stopPlayback() async {
    if (!_videoReady) return;
    await _video.pause();
    await _video.seekTo(Duration(milliseconds: widget.livePhoto.keyFrameMs));
    if (mounted) setState(() {});
  }

  Future<void> _exportClip() async {
    try {
      await widget.storage.saveVideo(widget.livePhoto.video);
      _notify('Klip diekspor ke galeri sistem');
    } catch (error) {
      _notify('Ekspor gagal: $error');
    }
  }

  Future<void> _exportStill() async {
    try {
      await widget.storage.exportLiveStill(widget.livePhoto);
      _notify('Foto diam diekspor ke galeri sistem');
    } catch (error) {
      _notify('Ekspor gagal: $error');
    }
  }

  Future<void> _share() async {
    await Share.shareXFiles([
      XFile(widget.livePhoto.image.path),
      XFile(widget.livePhoto.video.path),
    ]);
  }

  Future<void> _delete() async {
    await widget.onDelete();
  }

  Future<void> _handleAction(String value) async {
    try {
      switch (value) {
        case 'still':
          await _exportStill();
          return;
        case 'clip':
          await _exportClip();
          return;
        case 'share':
          await _share();
          return;
        case 'delete':
          await _delete();
          return;
      }
    } catch (error) {
      _notify('Tindakan gagal: $error');
    }
  }

  void _notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('Live Photo'),
          actions: [
            PopupMenuButton<String>(
              onSelected: _handleAction,
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'still', child: Text('Ekspor foto diam')),
                PopupMenuItem(value: 'clip', child: Text('Ekspor klip')),
                PopupMenuItem(value: 'share', child: Text('Bagikan')),
                PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: GestureDetector(
                  onLongPressStart: (_) => _startPlayback(),
                  onLongPressEnd: (_) => _stopPlayback(),
                  child: AspectRatio(
                    aspectRatio: _videoReady
                        ? _video.value.aspectRatio
                        : 3 / 4,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(widget.livePhoto.image, fit: BoxFit.contain),
                        if (_videoReady && _video.value.isPlaying)
                          VideoPlayer(_video),
                        if (!_videoReady)
                          const Center(child: CircularProgressIndicator()),
                        const Positioned(
                          bottom: 18,
                          right: 18,
                          child: Icon(Icons.touch_app, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Column(
                children: [
                  Slider(
                    min: 0,
                    max: (_videoReady
                            ? _video.value.duration.inMilliseconds
                            : 3000)
                        .toDouble()
                        .clamp(1, double.infinity)
                        .toDouble(),
                    value: _positionMs.clamp(
                      0,
                      (_videoReady
                              ? _video.value.duration.inMilliseconds
                              : 3000)
                          .toDouble()
                          .clamp(1, double.infinity)
                          .toDouble(),
                    ).toDouble(),
                    onChanged: (value) => setState(() => _positionMs = value),
                    onChangeEnd: (value) async {
                      if (_videoReady) {
                        await _video.seekTo(Duration(milliseconds: value.round()));
                      }
                    },
                  ),
                  Text(
                    'Tahan untuk memutar · Key frame ${widget.livePhoto.keyFrameMs} ms',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    unawaited(_video.dispose());
    super.dispose();
  }
}
