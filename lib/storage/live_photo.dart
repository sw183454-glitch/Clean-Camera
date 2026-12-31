import 'dart:convert';
import 'dart:io';

class LivePhoto {
  const LivePhoto({
    required this.directory,
    required this.image,
    required this.video,
    required this.metadataFile,
    required this.keyFrameMs,
    required this.createdAt,
  });

  final Directory directory;
  final File image;
  final File video;
  final File metadataFile;
  final int keyFrameMs;
  final DateTime createdAt;

  static Future<LivePhoto> create({
    required Directory directory,
    required File image,
    required File video,
    required DateTime createdAt,
    required bool hasAudio,
  }) async {
    final metadataFile = File('${directory.path}/metadata.json');
    const keyFrameMs = 1500;
    await metadataFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'image': image.uri.pathSegments.last,
        'video': video.uri.pathSegments.last,
        'keyFrameMs': keyFrameMs,
        'audio': hasAudio,
      }),
    );
    return LivePhoto(
      directory: directory,
      image: image,
      video: video,
      metadataFile: metadataFile,
      keyFrameMs: keyFrameMs,
      createdAt: createdAt,
    );
  }

  static Future<LivePhoto?> fromDirectory(Directory directory) async {
    final metadata = File('${directory.path}/metadata.json');
    if (!await metadata.exists()) return null;
    try {
      final decoded = jsonDecode(await metadata.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final image = File('${directory.path}/${decoded['image']}');
      final video = File('${directory.path}/${decoded['video']}');
      if (!await image.exists() || !await video.exists()) return null;
      return LivePhoto(
        directory: directory,
        image: image,
        video: video,
        metadataFile: metadata,
        keyFrameMs: decoded['keyFrameMs'] as int? ?? 1500,
        createdAt: DateTime.tryParse(decoded['createdAt'] as String? ?? '') ??
            directory.statSync().modified,
      );
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
