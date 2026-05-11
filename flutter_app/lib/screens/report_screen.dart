import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

class ReportScreen extends StatefulWidget {
  final File imageFile;
  final Map<String, dynamic> serverResponse;

  const ReportScreen({
    super.key,
    required this.imageFile,
    required this.serverResponse,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool _isGenerating = false;
  File? _pdfFile;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateReport();
  }

  Future<void> _generateReport() async {
    setState(() {
      _isGenerating = true;
      _error = null;
    });

    try {
      final api = context.read<ApiService>();
      final pdfBytes = await api.generateReport(
        analysisResult: widget.serverResponse['analysis'],
        advisory: widget.serverResponse['advisory'],
        patientMeta: widget.serverResponse['patient_meta'],
        originalImage: widget.imageFile,
      );

      final dir = await getApplicationDocumentsDirectory();
      final topCode = widget.serverResponse['analysis']?['top_prediction']?['code'] ?? 'report';
      final filename = 'skin_report_${topCode}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(pdfBytes);

      setState(() => _pdfFile = file);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _isGenerating = false);
    }
  }

  Future<void> _openPdf() async {
    if (_pdfFile == null) return;
    await OpenFilex.open(_pdfFile!.path);
  }

  Future<void> _shareViaWhatsApp() async {
    if (_pdfFile == null) return;
    const whatsappUrl = 'whatsapp://send';
    if (await canLaunchUrl(Uri.parse(whatsappUrl))) {
      await Share.shareXFiles(
        [XFile(_pdfFile!.path, mimeType: 'application/pdf')],
        text:
            'Skin disease analysis report from AI Skin Clinic.\n\n'
            '⚕ Note: This AI tool assists health workers — it does not replace a doctor.',
        subject: 'Skin Analysis Report',
      );
    } else {
      await Share.shareXFiles(
        [XFile(_pdfFile!.path, mimeType: 'application/pdf')],
        subject: 'Skin Analysis Report',
      );
    }
  }

  Future<void> _shareGeneral() async {
    if (_pdfFile == null) return;
    await Share.shareXFiles(
      [XFile(_pdfFile!.path, mimeType: 'application/pdf')],
      subject: 'Skin Disease Analysis Report',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF Report')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isGenerating) ...[
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 16),
              const Text(
                'Building your PDF report...',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15),
              ),
            ] else if (_error != null) ...[
              const Icon(Icons.error_outline, color: Colors.red, size: 56),
              const SizedBox(height: 12),
              Text(
                'Report generation failed:\n$_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _generateReport,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ] else if (_pdfFile != null) ...[
              const Icon(Icons.picture_as_pdf, color: Color(0xFFE74C3C), size: 72),
              const SizedBox(height: 12),
              const Text(
                'Report Ready!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                _pdfFile!.path.split('/').last,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 32),

              // Open PDF
              ElevatedButton.icon(
                onPressed: _openPdf,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open PDF'),
              ),
              const SizedBox(height: 12),

              // Share via WhatsApp
              ElevatedButton.icon(
                onPressed: _shareViaWhatsApp,
                icon: const Icon(Icons.share),
                label: const Text('Share via WhatsApp'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                ),
              ),
              const SizedBox(height: 12),

              // General share
              OutlinedButton.icon(
                onPressed: _shareGeneral,
                icon: const Icon(Icons.ios_share),
                label: const Text('Share...'),
              ),

              const SizedBox(height: 24),
              const Text(
                '⚕ Reminder: This report is for health worker reference only. '
                'Always consult a qualified physician.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF7B241C)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
