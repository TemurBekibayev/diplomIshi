import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';

class MotionDetector {
  Uint8List? _previousFramesBytes;
  DateTime _lastProcessTime = DateTime.now();

  // Settings
  final int sampleStep = 15; // Piksellarni sakrab o'qish (samaradorlik uchun)
  int threshold = 30; // Ranglar farqi (0-255)
  double sensitivity = 0.02; // Umumiy tekshirilgan piksellarning necha foizi o'zgarganda harakat deyilishi

  void updateSensitivity(double percentage) {
    // percentage 0 dan 1 gacha keladi (sliderdan).
    // 1 eng sezgir (ozgina harakatga ham chalinadi) -> sensitivity = 0.005
    // 0 eng past sezgirlik -> sensitivity = 0.08
    sensitivity = 0.08 - (percentage * 0.075);
  }

  Rect? processFrame(CameraImage image) {
    // Kadrni har 400 millisekundda bir tekshiramiz (30 fps ortiqcha CPU yemaydi)
    final now = DateTime.now();
    if (now.difference(_lastProcessTime).inMilliseconds < 400) {
      return null;
    }

    // Asosan Android yuv420 formatida yoki iOS bgra8888 da beradi.
    final Uint8List currentBytes = image.planes[0].bytes;
    int pixelStride = image.planes[0].bytesPerPixel ?? 1;
    int bytesPerRow = image.planes[0].bytesPerRow;
    int width = image.width;
    int height = image.height;

    if (_previousFramesBytes == null || _previousFramesBytes!.length != currentBytes.length) {
      _previousFramesBytes = Uint8List.fromList(currentBytes);
      _lastProcessTime = now;
      return null;
    }

    int changedPixels = 0;
    int totalSampled = 0;

    int maxLen = currentBytes.length;
    int step = sampleStep * pixelStride;

    int minX = width;
    int minY = height;
    int maxX = 0;
    int maxY = 0;

    for (int i = 0; i < maxLen; i += step) {
      final diff = (currentBytes[i] - _previousFramesBytes![i]).abs();
      if (diff > threshold) {
        changedPixels++;

        int y = i ~/ bytesPerRow;
        int x = (i % bytesPerRow) ~/ pixelStride;
        if (x < width && y < height) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
      totalSampled++;
    }

    // Keyingi safar uchun hozirgi kadrni saqlab qo'yamiz
    for (int i = 0; i < maxLen; i += step) {
      _previousFramesBytes![i] = currentBytes[i];
    }
    
    _lastProcessTime = now;

    if (totalSampled == 0) return null;

    double ratio = changedPixels / totalSampled;
    
    // Yoritish birdaniga o'zgarganda yoki kamera silkinganda yolg'on signal
    // oldini olish uchun (agar >50% ekran o'zgarsa harakat emas, shovqin deb olamiz)
    if (ratio > 0.5) {
      return null;
    }

    if (ratio > sensitivity && minX <= maxX && minY <= maxY) {
      return Rect.fromLTRB(
        minX / width,
        minY / height,
        maxX / width,
        maxY / height,
      );
    }
    
    return null;
  }
}
