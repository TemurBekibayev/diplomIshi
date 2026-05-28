import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'screens/camera_screen.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Ruxsatlarni so'rash
  await Permission.camera.request();
  await Permission.microphone.request(); // Ba'zi qurilmalarda ovozni chalish/yozish uchun kerak bo'lishi mumkin. AudioPlayer uchun odatda shart emas
  
  try {
    cameras = await availableCameras();
  } on CameraException catch (e) {
    print('Error: \$e.code\nError Message: \$e.message');
  }

  runApp(const MotionGuardApp());
}

class MotionGuardApp extends StatelessWidget {
  const MotionGuardApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Harakat Qorovuli',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.blueAccent,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark().copyWith(
          primary: Colors.blueAccent,
          secondary: Colors.redAccent,
        ),
      ),
      home: cameras.isEmpty 
          ? const Scaffold(body: Center(child: Text("Kameralar topilmadi.")))
          : CameraScreen(cameras: cameras),
    );
  }
}
