import 'dart:async';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/motion_detector.dart';

class CameraScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  
  const CameraScreen({Key? key, required this.cameras}) : super(key: key);

  @override
  _CameraScreenState createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with SingleTickerProviderStateMixin {
  CameraController? _controller;
  final MotionDetector _motionDetector = MotionDetector();
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  bool _isDetecting = false;
  bool _motionDetected = false;
  Rect? _currentMotionRect;
  double _sensitivity = 0.5; // Default 50%
  Timer? _alarmTimer;

  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _audioPlayer.setReleaseMode(ReleaseMode.loop);

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
    
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) return;
    
    // Choose back camera if available, otherwise first available
    CameraDescription selectedCamera = widget.cameras.first;
    for (var camera in widget.cameras) {
      if (camera.lensDirection == CameraLensDirection.back) {
        selectedCamera = camera;
        break;
      }
    }

    _controller = CameraController(
      selectedCamera,
      ResolutionPreset.medium, // Medium aniqlik CPUni kamroq band qiladi
      enableAudio: false,
    );

    try {
      await _controller!.initialize();
      if (mounted) setState(() {});
    } catch (e) {
      print("Kamera xatosi: \$e");
    }
  }

  void _toggleDetection() {
    if (_controller == null || !_controller!.value.isInitialized) return;

    if (_isDetecting) {
      // To'xtatish
      _controller!.stopImageStream();
      _stopAlarm();
      setState(() {
        _isDetecting = false;
        _motionDetected = false;
        _currentMotionRect = null;
      });
    } else {
      // Boshlash
      setState(() {
        _isDetecting = true;
      });
      _controller!.startImageStream((CameraImage image) {
        Rect? motionRect = _motionDetector.processFrame(image);
        if (motionRect != null) {
          if (mounted) {
            setState(() {
              _currentMotionRect = motionRect;
            });
            if (!_motionDetected) {
              _triggerAlarm();
            }
          }
        }
      });
    }
  }

  void _triggerAlarm() {
    setState(() {
      _motionDetected = true;
    });
    
    // Sirena chalish
    _audioPlayer.play(AssetSource('audios/alarm.wav'));

    // 3 soniyadan keyin eski holatga qaytish (agar yana harakat bo'lsa qayta chalinadi)
    _alarmTimer?.cancel();
    _alarmTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isDetecting) {
        _stopAlarm();
        setState(() {
          _motionDetected = false;
          _currentMotionRect = null;
        });
      }
    });
  }

  void _stopAlarm() {
    _audioPlayer.stop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _audioPlayer.dispose();
    _alarmTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Kamera ko'rinishi
          CameraPreview(_controller!),

          // 2. Qizil ramka effekti (Harakat aniqlanganda barcha ekran o'rniga faqat obyekt atrofida chizamiz)
          if (_motionDetected && _currentMotionRect != null)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Ekranning portret (tik) yoki landshaft daligiga qarab aylantirish (Back camera odatda 90 gradus burilgan bo'ladi)
                  bool isPortrait = constraints.maxHeight > constraints.maxWidth;
                  
                  double leftPos, topPos, boxWidth, boxHeight;
                  
                  if (isPortrait) {
                    // Portret rejimida X va Y o'qlar almashadi
                    leftPos = _currentMotionRect!.top;
                    topPos = _currentMotionRect!.left;
                    boxWidth = _currentMotionRect!.height;
                    boxHeight = _currentMotionRect!.width;
                  } else {
                    leftPos = _currentMotionRect!.left;
                    topPos = _currentMotionRect!.top;
                    boxWidth = _currentMotionRect!.width;
                    boxHeight = _currentMotionRect!.height;
                  }

                  return Stack(
                    children: [
                      Positioned(
                        left: constraints.maxWidth * leftPos,
                        top: constraints.maxHeight * topPos,
                        width: constraints.maxWidth * boxWidth,
                        height: constraints.maxHeight * boxHeight,
                        child: AnimatedBuilder(
                          animation: _animation,
                          builder: (context, child) {
                            return Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.red.withOpacity(_animation.value),
                                  width: 4,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

          // 3. To'liq ramka emas, endi obyekt ramkasi bo'ladi
          if (_motionDetected && _currentMotionRect == null)
            AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.red.withOpacity(_animation.value),
                      width: 8,
                    ),
                  ),
                );
              },
            ),

          // 4. Markaziy yozuv
          if (_motionDetected)
            const Center(
              child: Text(
                "HARAKAT ANIQLANDI!",
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(color: Colors.black, blurRadius: 10, offset: Offset(2, 2))
                  ],
                ),
              ),
            ),

          // 5. Boshqaruv paneli (Pastki qism)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(30),
                  topRight: Radius.circular(30),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Sezgirlik",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                      Text(
                        "${(_sensitivity * 100).toInt()}%",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: _sensitivity,
                    onChanged: _isDetecting ? null : (val) {
                      setState(() {
                        _sensitivity = val;
                        _motionDetector.updateSensitivity(val);
                      });
                    },
                    activeColor: Colors.blueAccent,
                    inactiveColor: Colors.grey,
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _toggleDetection,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isDetecting ? Colors.red : Colors.green,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    icon: Icon(
                      _isDetecting ? Icons.stop : Icons.play_arrow,
                      color: Colors.white,
                      size: 28,
                    ),
                    label: Text(
                      _isDetecting ? "Kuzatuvni To'xtatish" : "Kuzatuvni Boshlash",
                      style: const TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
