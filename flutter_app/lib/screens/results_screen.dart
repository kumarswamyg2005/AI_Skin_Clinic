import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:provider/provider.dart';

import '../models/analysis_result.dart';
import '../services/api_service.dart';
import '../services/classifier_service.dart';
import 'report_screen.dart';

class ResultsScreen extends StatelessWidget {
  final File imageFile;
  final Map<String, dynamic>? serverResponse;
  final OfflineResult? offlineResult;

  const ResultsScreen({
    super.key,
    required this.imageFile,
    this.serverResponse,
    this.offlineResult,
  });

  bool get isOnline => serverResponse != null;

  List<Prediction> get predictions {
    if (isOnline) {
      final analysis = serverResponse!['analysis'] as Map<String, dynamic>;
      return (analysis['predictions'] as List)
          .map((p) => Prediction.fromJson(p))
          .toList();
    }
    return offlineResult!.predictions;
  }

  Prediction get topPrediction => predictions.first;

  bool get isLowConfidence => isOnline
      ? serverResponse!['analysis']['low_confidence'] == true
      : offlineResult!.lowConfidence;

  String? get gradcamB64 =>
      isOnline ? serverResponse!['analysis']['gradcam_b64'] as String? : null;

  Advisory? get advisory {
    if (!isOnline) return null;
    final adv = serverResponse!['advisory'];
    if (adv == null) return null;
    return Advisory.fromJson(adv as Map<String, dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Analysis Results'),
        actions: [
          if (isOnline)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _openReport(context),
              tooltip: 'Generate PDF Report',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Mode badge
            if (!isOnline)
              _OfflineBanner()
            else
              const _DisclaimerCard(),

            const SizedBox(height: 12),

            // Urgency badge
            _UrgencyBadge(urgency: topPrediction.urgency),
            const SizedBox(height: 16),

            // Images
            _ImageRow(imageFile: imageFile, gradcamB64: gradcamB64),
            const SizedBox(height: 20),

            // Low confidence warning
            if (isLowConfidence) _LowConfidenceWarning(),

            // Predictions
            _SectionHeader('AI Diagnostic Results'),
            ...predictions.map((p) => _PredictionCard(prediction: p)),
            const SizedBox(height: 16),

            // Advisory
            if (advisory != null) ...[
              _SectionHeader('Health Advisory'),
              _AdvisoryCard(advisory: advisory!),
              const SizedBox(height: 16),
            ],

            // Report button
            if (isOnline) ...[
              ElevatedButton.icon(
                onPressed: () => _openReport(context),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Generate & Download PDF Report'),
              ),
              const SizedBox(height: 8),
            ],

            // Disclaimer
            const _DisclaimerCard(),
          ],
        ),
      ),
    );
  }

  void _openReport(BuildContext context) {
    if (!isOnline || serverResponse == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportScreen(
          imageFile: imageFile,
          serverResponse: serverResponse!,
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Colors.orange, width: 4)),
      ),
      child: const Row(
        children: [
          Icon(Icons.offline_bolt, color: Colors.orange, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline mode — basic AI analysis only. Connect to internet for full advisory.',
              style: TextStyle(fontSize: 12, color: Color(0xFF7D6608)),
            ),
          ),
        ],
      ),
    );
  }
}

class _UrgencyBadge extends StatelessWidget {
  final String urgency;
  const _UrgencyBadge({required this.urgency});

  Color get _bg => urgency == 'RED'
      ? const Color(0xFFFADBD8)
      : urgency == 'YELLOW'
          ? const Color(0xFFFDEBD0)
          : const Color(0xFFD5F5E3);

  Color get _fg => urgency == 'RED'
      ? const Color(0xFF922B21)
      : urgency == 'YELLOW'
          ? const Color(0xFFB7770D)
          : const Color(0xFF1E8449);

  String get _label => urgency == 'RED'
      ? '🚨  Go to Hospital Today'
      : urgency == 'YELLOW'
          ? '⚠️  Visit Doctor Within a Week'
          : '✅  Monitor at Home';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _fg,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _ImageRow extends StatelessWidget {
  final File imageFile;
  final String? gradcamB64;
  const _ImageRow({required this.imageFile, this.gradcamB64});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(imageFile,
                    height: 160, width: double.infinity, fit: BoxFit.cover),
              ),
              const SizedBox(height: 4),
              const Text('Original', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: gradcamB64 != null
                    ? Image.memory(
                        base64Decode(gradcamB64!),
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Center(
                          child: Text('Grad-CAM\nnot available',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, fontSize: 12)),
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              const Text('AI Focus Map', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
      ],
    );
  }
}

class _LowConfidenceWarning extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDEBD0),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Colors.orange, width: 4)),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber, color: Colors.orange),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Unclear result — AI confidence is below 60%.\nPlease consult a dermatologist.',
              style: TextStyle(fontSize: 12, color: Color(0xFFB7770D)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1A73E8),
        ),
      ),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  final Prediction prediction;
  const _PredictionCard({required this.prediction});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: prediction.urgencyColor.withOpacity(0.2),
                  child: Text(
                    '${prediction.rank}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: prediction.urgencyColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    prediction.disease,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: prediction.urgencyColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    prediction.urgency,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: prediction.urgencyColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearPercentIndicator(
              lineHeight: 8,
              percent: prediction.confidence.clamp(0.0, 1.0),
              progressColor: prediction.urgencyColor,
              backgroundColor: Colors.grey[200]!,
              barRadius: const Radius.circular(4),
              padding: EdgeInsets.zero,
              trailing: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  prediction.confidencePct,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdvisoryCard extends StatelessWidget {
  final Advisory advisory;
  const _AdvisoryCard({required this.advisory});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(advisory.plainExplanation,
                style: const TextStyle(fontSize: 13, height: 1.5)),
            if (advisory.firstAidSteps.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('First Aid Steps:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 6),
              ...advisory.firstAidSteps.asMap().entries.map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundColor:
                                const Color(0xFF1A73E8).withOpacity(0.1),
                            child: Text(
                              '${e.key + 1}',
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF1A73E8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(e.value,
                                style: const TextStyle(fontSize: 12, height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
            if (advisory.whenToSeekHelp.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFADBD8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🏥 ', style: TextStyle(fontSize: 14)),
                    Expanded(
                      child: Text(
                        'Seek help if: ${advisory.whenToSeekHelp}',
                        style: const TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (advisory.localTips.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '💡 ${advisory.localTips}',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFADBD8),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Color(0xFFE74C3C), width: 4)),
      ),
      child: const Text(
        '⚕ This AI tool assists health workers — it does NOT replace a doctor. '
        'Always refer to a qualified physician for diagnosis and treatment.',
        style: TextStyle(fontSize: 11, color: Color(0xFF7B241C), height: 1.4),
      ),
    );
  }
}
