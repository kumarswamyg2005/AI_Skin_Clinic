class Prediction {
  final int rank;
  final int classId;
  final String disease;
  final String code;
  final double confidence;
  final String confidencePct;
  final String urgency;

  const Prediction({
    required this.rank,
    required this.classId,
    required this.disease,
    required this.code,
    required this.confidence,
    required this.confidencePct,
    required this.urgency,
  });

  factory Prediction.fromJson(Map<String, dynamic> j) => Prediction(
        rank: j['rank'],
        classId: j['class_id'],
        disease: j['disease'],
        code: j['code'],
        confidence: (j['confidence'] as num).toDouble(),
        confidencePct: j['confidence_pct'],
        urgency: j['urgency'],
      );

  Color get urgencyColor {
    switch (urgency) {
      case 'RED':
        return const Color(0xFFE74C3C);
      case 'YELLOW':
        return const Color(0xFFF39C12);
      default:
        return const Color(0xFF2ECC71);
    }
  }

  String get urgencyLabel {
    switch (urgency) {
      case 'RED':
        return 'Go to Hospital Today';
      case 'YELLOW':
        return 'Visit Doctor Within a Week';
      default:
        return 'Monitor at Home';
    }
  }
}

// ignore: depend_on_referenced_packages
import 'package:flutter/material.dart';

class AnalysisResult {
  final List<Prediction> predictions;
  final Prediction topPrediction;
  final bool lowConfidence;
  final String? unclearMessage;
  final String? gradcamB64;
  final double blurScore;

  const AnalysisResult({
    required this.predictions,
    required this.topPrediction,
    required this.lowConfidence,
    this.unclearMessage,
    this.gradcamB64,
    required this.blurScore,
  });

  factory AnalysisResult.fromJson(Map<String, dynamic> j) {
    final analysis = j['analysis'] as Map<String, dynamic>;
    return AnalysisResult(
      predictions: (analysis['predictions'] as List)
          .map((p) => Prediction.fromJson(p))
          .toList(),
      topPrediction: Prediction.fromJson(analysis['top_prediction']),
      lowConfidence: analysis['low_confidence'] ?? false,
      unclearMessage: analysis['unclear_message'],
      gradcamB64: analysis['gradcam_b64'],
      blurScore: (analysis['blur_score'] as num).toDouble(),
    );
  }
}

class Advisory {
  final String disease;
  final double confidence;
  final String plainExplanation;
  final List<String> firstAidSteps;
  final String urgency;
  final String urgencyLabel;
  final String urgencyReason;
  final String whenToSeekHelp;
  final String localTips;
  final String disclaimer;

  const Advisory({
    required this.disease,
    required this.confidence,
    required this.plainExplanation,
    required this.firstAidSteps,
    required this.urgency,
    required this.urgencyLabel,
    required this.urgencyReason,
    required this.whenToSeekHelp,
    required this.localTips,
    required this.disclaimer,
  });

  factory Advisory.fromJson(Map<String, dynamic> j) => Advisory(
        disease: j['disease'] ?? '',
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0.0,
        plainExplanation: j['plain_explanation'] ?? '',
        firstAidSteps: List<String>.from(j['first_aid_steps'] ?? []),
        urgency: j['urgency'] ?? 'YELLOW',
        urgencyLabel: j['urgency_label'] ?? '',
        urgencyReason: j['urgency_reason'] ?? '',
        whenToSeekHelp: j['when_to_seek_help'] ?? '',
        localTips: j['local_tips'] ?? '',
        disclaimer: j['disclaimer'] ?? '',
      );

  Color get urgencyColor {
    switch (urgency) {
      case 'RED':
        return const Color(0xFFE74C3C);
      case 'YELLOW':
        return const Color(0xFFF39C12);
      default:
        return const Color(0xFF2ECC71);
    }
  }

  Color get urgencyBgColor {
    switch (urgency) {
      case 'RED':
        return const Color(0xFFFADBD8);
      case 'YELLOW':
        return const Color(0xFFFDEBD0);
      default:
        return const Color(0xFFD5F5E3);
    }
  }
}
