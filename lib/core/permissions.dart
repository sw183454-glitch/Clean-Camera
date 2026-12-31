import 'package:permission_handler/permission_handler.dart';

class Permissions {
  const Permissions();

  Future<bool> requestCamera() async =>
      (await Permission.camera.request()).isGranted;

  Future<bool> requestMicrophone() async =>
      (await Permission.microphone.request()).isGranted;

  Future<bool> requestGallery() async {
    final statuses = await <Permission>[
      Permission.photos,
      Permission.videos,
      Permission.storage,
    ].request();
    return statuses.values.any((status) => status.isGranted || status.isLimited);
  }

  Future<void> openSettings() => openAppSettings();
}
