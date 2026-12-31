import 'package:flutter/material.dart';

import 'ui/camera_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CleanCameraApp());
}

class CleanCameraApp extends StatelessWidget {
  const CleanCameraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clean Camera',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          surface: Colors.black,
          primary: Colors.white,
          secondary: Color(0xFFBDBDBD),
        ),
        useMaterial3: true,
      ),
      home: const CameraScreen(),
    );
  }
}
