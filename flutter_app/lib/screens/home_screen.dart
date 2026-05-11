import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../services/classifier_service.dart';
import '../services/api_service.dart';
import 'capture_screen.dart';
import 'results_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ClassifierService>().loadModel();
    });
  }

  Future<void> _analyzeImage(File imageFile) async {
    setState(() => _isAnalyzing = true);
    try {
      final connectivity = await Connectivity().checkConnectivity();
      final isOnline = connectivity != ConnectivityResult.none;

      if (isOnline) {
        await _analyzeOnline(imageFile);
      } else {
        await _analyzeOffline(imageFile);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _analyzeOnline(File imageFile) async {
    final api = context.read<ApiService>();
    final result = await api.analyzeImage(imageFile);

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ResultsScreen(
            imageFile: imageFile,
            serverResponse: result,
          ),
        ),
      );
    }
  }

  Future<void> _analyzeOffline(File imageFile) async {
    final clf = context.read<ClassifierService>();
    if (!clf.isLoaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Offline model not ready. Please connect to internet for full analysis.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final result = await clf.classifyOffline(imageFile);
    if (result == null) {
      throw Exception('Could not analyse image offline.');
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ResultsScreen(
            imageFile: imageFile,
            offlineResult: result,
          ),
        ),
      );
    }
  }

  Future<void> _pickFromGallery() async {
    final permission = await Permission.photos.request();
    if (!permission.isGranted) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
      maxWidth: 1920,
    );
    if (picked != null) {
      await _analyzeImage(File(picked.path));
    }
  }

  Future<void> _openCamera() async {
    final result = await Navigator.push<File>(
      context,
      MaterialPageRoute(builder: (_) => const CaptureScreen()),
    );
    if (result != null) {
      await _analyzeImage(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final modelStatus = context.watch<ClassifierService>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('AI Skin Clinic'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showAboutDialog,
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Disclaimer banner
                  _DisclaimerBanner(),
                  const SizedBox(height: 24),

                  // Hero section
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.medical_services_outlined,
                            size: 80, color: Color(0xFF1A73E8)),
                        const SizedBox(height: 16),
                        Text(
                          'Skin Disease Detection',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1A1A2E),
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'AI-powered diagnosis assistant\nfor rural health workers',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 48),

                        // Camera button (primary)
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _isAnalyzing ? null : _openCamera,
                            icon: const Icon(Icons.camera_alt, size: 24),
                            label: const Text('Take Photo', style: TextStyle(fontSize: 16)),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Gallery button (secondary)
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: OutlinedButton.icon(
                            onPressed: _isAnalyzing ? null : _pickFromGallery,
                            icon: const Icon(Icons.photo_library_outlined, size: 24),
                            label: const Text('Upload from Gallery',
                                style: TextStyle(fontSize: 16)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1A73E8),
                              side: const BorderSide(color: Color(0xFF1A73E8)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Model status
                  _ModelStatusBar(status: modelStatus),
                ],
              ),
            ),
          ),
          if (_isAnalyzing) _LoadingOverlay(),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showAboutDialog(
      context: context,
      applicationName: 'AI Skin Clinic',
      applicationVersion: '1.0.0',
      children: const [
        Text(
          'This application assists rural health workers with skin disease '
          'identification using AI. It is NOT a replacement for professional '
          'medical diagnosis.\n\n'
          'Model: EfficientNet-B4\n'
          'Dataset: HAM10000 + ISIC 2019\n'
          'Classes: 23 skin conditions',
        ),
      ],
    );
  }
}

class _DisclaimerBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFADBD8),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Color(0xFFE74C3C), width: 4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFF922B21), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This tool assists health workers — it does NOT replace a doctor.',
              style: TextStyle(
                color: const Color(0xFF7B241C),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelStatusBar extends StatelessWidget {
  final ClassifierService status;
  const _ModelStatusBar({required this.status});

  @override
  Widget build(BuildContext context) {
    String text;
    Color color;
    IconData icon;

    if (status.isLoading) {
      text = 'Loading offline model...';
      color = Colors.orange;
      icon = Icons.hourglass_top;
    } else if (status.isLoaded) {
      text = 'Offline mode ready';
      color = Colors.green;
      icon = Icons.offline_bolt;
    } else {
      text = 'Online mode only (offline model unavailable)';
      color = Colors.grey;
      icon = Icons.wifi;
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 11, color: color)),
      ],
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black54,
      child: const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Analysing skin image...'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
