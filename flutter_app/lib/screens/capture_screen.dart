import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Camera capture screen with guide overlay for correct skin photo framing.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isReady = false;
  bool _isTaking = false;
  FlashMode _flashMode = FlashMode.auto;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;

      final back = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      _controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await _controller!.initialize();
      await _controller!.setFlashMode(_flashMode);

      if (mounted) setState(() => _isReady = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera error: $e')),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<void> _capture() async {
    if (_isTaking || _controller == null) return;
    setState(() => _isTaking = true);

    try {
      final xFile = await _controller!.takePicture();
      if (mounted) {
        Navigator.pop(context, File(xFile.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Capture failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isTaking = false);
    }
  }

  void _toggleFlash() {
    final modes = [FlashMode.auto, FlashMode.always, FlashMode.off];
    final idx = modes.indexOf(_flashMode);
    final next = modes[(idx + 1) % modes.length];
    setState(() => _flashMode = next);
    _controller?.setFlashMode(next);
  }

  IconData get _flashIcon {
    switch (_flashMode) {
      case FlashMode.always:
        return Icons.flash_on;
      case FlashMode.off:
        return Icons.flash_off;
      default:
        return Icons.flash_auto;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Take Skin Photo'),
        actions: [
          IconButton(icon: Icon(_flashIcon), onPressed: _toggleFlash),
        ],
      ),
      body: _isReady
          ? Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(_controller!),
                _GuideOverlay(),
                _CaptureButton(onCapture: _capture, isTaking: _isTaking),
              ],
            )
          : const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
    );
  }
}

class _GuideOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final boxSize = size.width * 0.75;

    return Stack(
      children: [
        // Dimmed corners
        CustomPaint(
          size: size,
          painter: _OverlayDimPainter(boxSize: boxSize),
        ),
        // Centre guide box
        Center(
          child: Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF1A73E8), width: 2.5),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        // Instructions
        Positioned(
          bottom: 140,
          left: 0,
          right: 0,
          child: Column(
            children: const [
              Text(
                'Place the skin lesion inside the frame',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13,
                    shadows: [Shadow(blurRadius: 4)]),
              ),
              SizedBox(height: 4),
              Text(
                '• Hold steady  • Good natural light  • 10–15 cm distance',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 11,
                    shadows: [Shadow(blurRadius: 4)]),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverlayDimPainter extends CustomPainter {
  final double boxSize;
  _OverlayDimPainter({required this.boxSize});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black54;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final half = boxSize / 2;

    // Top, bottom, left, right rectangles around the clear box
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, cy - half), paint);
    canvas.drawRect(Rect.fromLTRB(0, cy + half, size.width, size.height), paint);
    canvas.drawRect(Rect.fromLTRB(0, cy - half, cx - half, cy + half), paint);
    canvas.drawRect(Rect.fromLTRB(cx + half, cy - half, size.width, cy + half), paint);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _CaptureButton extends StatelessWidget {
  final VoidCallback onCapture;
  final bool isTaking;
  const _CaptureButton({required this.onCapture, required this.isTaking});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 40,
      left: 0,
      right: 0,
      child: Center(
        child: GestureDetector(
          onTap: isTaking ? null : onCapture,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isTaking ? Colors.grey : Colors.white,
              border: Border.all(color: const Color(0xFF1A73E8), width: 3),
            ),
            child: isTaking
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.camera, size: 36, color: Color(0xFF1A73E8)),
          ),
        ),
      ),
    );
  }
}
