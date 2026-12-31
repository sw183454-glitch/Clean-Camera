import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../storage/live_photo.dart';
import '../storage/media_storage.dart';
import 'live_photo_viewer.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({required this.storage, super.key});

  final MediaStorage storage;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late Future<List<MediaEntry>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = widget.storage.listMedia();
  }

  Future<void> _refresh() async {
    setState(() => _entries = widget.storage.listMedia());
    await _entries;
  }

  Future<void> _open(MediaEntry entry) async {
    if (entry.livePhoto != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => LivePhotoViewer(
            livePhoto: entry.livePhoto!,
            storage: widget.storage,
            onDelete: () => _delete(entry, closeViewer: true),
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (entry.isVideo) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => _VideoPreview(file: entry.file!),
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: InteractiveViewer(
            child: Image.file(entry.file!, fit: BoxFit.contain),
          ),
        ),
      );
    }
  }

  Future<void> _delete(MediaEntry entry, {bool closeViewer = false}) async {
    try {
      await widget.storage.delete(entry);
      if (mounted) {
        if (closeViewer) Navigator.of(context).maybePop();
        await _refresh();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Penghapusan gagal: $error')),
        );
      }
    }
  }

  Future<void> _share(MediaEntry entry) async {
    try {
      final files = entry.livePhoto == null
          ? [XFile(entry.file!.path)]
          : [
              XFile(entry.livePhoto!.image.path),
              XFile(entry.livePhoto!.video.path),
            ];
      await Share.shareXFiles(files);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Berbagi gagal: $error')),
        );
      }
    }
  }

  Future<void> _showActions(MediaEntry entry) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171717),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_full),
              title: const Text('Pratinjau'),
              onTap: () {
                Navigator.pop(context);
                _open(entry);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Bagikan'),
              onTap: () {
                Navigator.pop(context);
                _share(entry);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Hapus'),
              onTap: () async {
                Navigator.pop(context);
                final confirmed = await showDialog<bool>(
                  context: this.context,
                  builder: (context) => AlertDialog(
                    backgroundColor: const Color(0xFF202020),
                    title: const Text('Hapus media?'),
                    content: const Text('Media ini akan dihapus dari galeri aplikasi.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Batal'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) await _delete(entry);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('Galeri'),
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: FutureBuilder<List<MediaEntry>>(
          future: _entries,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('Galeri gagal dimuat: ${snapshot.error}'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final entries = snapshot.data!;
            if (entries.isEmpty) {
              return const Center(
                child: Text('Belum ada foto atau video', style: TextStyle(color: Colors.white70)),
              );
            }
            return GridView.builder(
              padding: const EdgeInsets.all(2),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return GestureDetector(
                  onTap: () => _open(entry),
                  onLongPress: () => _showActions(entry),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (entry.isVideo)
                        const ColoredBox(
                          color: Color(0xFF1B1B1B),
                          child: Icon(Icons.play_circle_outline, size: 42),
                        )
                      else
                        Image.file(entry.thumbnailFile, fit: BoxFit.cover),
                      if (entry.livePhoto != null)
                        const Positioned(
                          top: 7,
                          left: 7,
                          child: _LiveBadge(),
                        ),
                      if (entry.isVideo)
                        const Positioned(
                          right: 7,
                          bottom: 7,
                          child: Icon(Icons.videocam, size: 18),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.motion_photos_on, size: 12),
            SizedBox(width: 3),
            Text('LIVE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

class _VideoPreview extends StatefulWidget {
  const _VideoPreview({required this.file});
  final File file;

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialized;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file);
    _initialized = _controller.initialize();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black),
        body: Center(
          child: FutureBuilder<void>(
            future: _initialized,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Video gagal dibuka: ${snapshot.error}');
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const CircularProgressIndicator();
              }
              return AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_controller),
                    IconButton.filled(
                      onPressed: () {
                        setState(() {
                          _controller.value.isPlaying
                              ? _controller.pause()
                              : _controller.play();
                        });
                      },
                      icon: Icon(
                        _controller.value.isPlaying
                            ? Icons.pause
                            : Icons.play_arrow,
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 8,
                      child: VideoProgressIndicator(
                        _controller,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: Colors.white,
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
