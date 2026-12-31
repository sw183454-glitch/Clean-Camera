import 'dart:io';

import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/permissions.dart';
import 'live_photo.dart';

class MediaStorage {
  MediaStorage({Permissions permissions = const Permissions()})
      : _permissions = permissions;

  final Permissions _permissions;

  Future<Directory> get _mediaDirectory async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'clean_camera'));
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> savePhoto(File source) async {
    final target = await _newFile('jpg');
    await source.copy(target.path);
    await _saveToSystemGallery(target, isVideo: false);
    return target;
  }

  Future<File> saveVideo(File source) async {
    final extension = p.extension(source.path).toLowerCase();
    final target = await _newFile(extension == '.mov' ? 'mov' : 'mp4');
    await source.copy(target.path);
    await _saveToSystemGallery(target, isVideo: true);
    return target;
  }

  Future<LivePhoto> saveLivePhoto({
    required File imageSource,
    required File videoSource,
    required bool hasAudio,
  }) async {
    final timestamp = DateTime.now();
    final folder = Directory(
      p.join((await _mediaDirectory).path, 'live_${timestamp.microsecondsSinceEpoch}'),
    );
    await folder.create(recursive: true);
    final image = File(p.join(folder.path, 'photo.jpg'));
    final videoExtension = p.extension(videoSource.path).toLowerCase() == '.mov'
        ? 'mov'
        : 'mp4';
    final video = File(p.join(folder.path, 'motion.$videoExtension'));
    await imageSource.copy(image.path);
    await videoSource.copy(video.path);
    final livePhoto = await LivePhoto.create(
      directory: folder,
      image: image,
      video: video,
      createdAt: timestamp,
      hasAudio: hasAudio,
    );
    await _saveToSystemGallery(image, isVideo: false);
    await _saveToSystemGallery(video, isVideo: true);
    return livePhoto;
  }

  Future<List<MediaEntry>> listMedia() async {
    final directory = await _mediaDirectory;
    final entries = <MediaEntry>[];
    await for (final entity in directory.list()) {
      if (entity is Directory && p.basename(entity.path).startsWith('live_')) {
        final live = await LivePhoto.fromDirectory(entity);
        if (live != null) entries.add(MediaEntry.live(live));
      } else if (entity is File) {
        final extension = p.extension(entity.path).toLowerCase();
        if (extension == '.jpg' || extension == '.jpeg') {
          entries.add(MediaEntry.photo(entity));
        } else if (extension == '.mp4' || extension == '.mov') {
          entries.add(MediaEntry.video(entity));
        }
      }
    }
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  Future<File> exportLiveStill(LivePhoto live) async {
    final copy = await _newFile('jpg');
    await live.image.copy(copy.path);
    await _saveToSystemGallery(copy, isVideo: false);
    return copy;
  }

  Future<void> delete(MediaEntry entry) async {
    if (entry.livePhoto != null) {
      await entry.livePhoto!.directory.delete(recursive: true);
    } else {
      await entry.file!.delete();
    }
  }

  Future<File> _newFile(String extension) async {
    final time = DateTime.now().microsecondsSinceEpoch;
    return File(p.join((await _mediaDirectory).path, 'capture_$time.$extension'));
  }

  Future<void> _saveToSystemGallery(File file, {required bool isVideo}) async {
    if (!await _permissions.requestGallery()) {
      throw StateError('Izin galeri dibutuhkan untuk menyimpan media.');
    }
    if (isVideo) {
      await Gal.putVideo(file.path, album: 'Clean Camera');
    } else {
      await Gal.putImage(file.path, album: 'Clean Camera');
    }
  }
}

class MediaEntry {
  const MediaEntry._({
    required this.file,
    required this.livePhoto,
    required this.isVideo,
    required this.createdAt,
  });

  factory MediaEntry.photo(File file) => MediaEntry._(
        file: file,
        livePhoto: null,
        isVideo: false,
        createdAt: file.statSync().modified,
      );

  factory MediaEntry.video(File file) => MediaEntry._(
        file: file,
        livePhoto: null,
        isVideo: true,
        createdAt: file.statSync().modified,
      );

  factory MediaEntry.live(LivePhoto live) => MediaEntry._(
        file: null,
        livePhoto: live,
        isVideo: false,
        createdAt: live.createdAt,
      );

  final File? file;
  final LivePhoto? livePhoto;
  final bool isVideo;
  final DateTime createdAt;

  File get thumbnailFile => livePhoto?.image ?? file!;
}
