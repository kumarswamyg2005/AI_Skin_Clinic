import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';

import '../models/analysis_result.dart';

const _mean = [0.485, 0.456, 0.406];
const _std = [0.229, 0.224, 0.225];
const _inputSize = 224;
const _confidenceThreshold = 0.60;

const _classNames = [
  'Melanoma', 'Melanocytic Nevus', 'Basal Cell Carcinoma',
  'Actinic Keratosis', 'Benign Keratosis', 'Dermatofibroma',
  'Vascular Lesion', 'Squamous Cell Carcinoma', 'Seborrheic Keratosis',
  'Solar Lentigo', 'Lentigo Simplex', 'Lichen Planus', 'Psoriasis',
  'Eczema (Atopic Dermatitis)', 'Tinea (Ringworm/Fungal)', 'Vitiligo',
  'Rosacea', 'Contact Dermatitis', 'Herpes Zoster (Shingles)',
  'Impetigo', 'Scabies', 'Urticaria (Hives)', 'Wart (Verruca)',
];

const _classCodes = [
  'MEL', 'NV', 'BCC', 'AKIEC', 'BKL', 'DF', 'VASC',
  'SCC', 'SK', 'SL', 'LS', 'LP', 'PSO', 'ECZEMA',
  'TINEA', 'VIT', 'ROSA', 'CD', 'HZ', 'IMP',
  'SCAB', 'URTI', 'WART',
];

const _urgencyMap = {
  'MEL': 'RED', 'BCC': 'RED', 'SCC': 'RED', 'HZ': 'RED',
  'NV': 'GREEN', 'BKL': 'GREEN', 'DF': 'GREEN', 'SK': 'GREEN',
  'SL': 'GREEN', 'LS': 'GREEN', 'VIT': 'GREEN', 'ROSA': 'GREEN',
  'WART': 'GREEN',
};

class ClassifierService extends ChangeNotifier {
  OrtSession? _session;
  bool _isLoaded = false;
  bool _isLoading = false;
  String? _error;

  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadModel() async {
    if (_isLoaded || _isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      OrtEnv.instance.init();
      const modelAsset = 'assets/models/skin_classifier.onnx';
      final rawBytes = await rootBundle.load(modelAsset);
      final bytes = rawBytes.buffer.asUint8List();
      final opts = OrtSessionOptions();
      _session = OrtSession.fromBuffer(bytes, opts);
      _isLoaded = true;
    } catch (e) {
      _error = 'Could not load on-device model: $e\n'
          'Server analysis will still work when online.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Run offline inference on [imageFile]. Falls back gracefully if model not loaded.
  Future<OfflineResult?> classifyOffline(File imageFile) async {
    if (_session == null) return null;

    final bytes = await imageFile.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final resized = img.copyResize(decoded, width: _inputSize, height: _inputSize);
    final tensor = _imageToTensor(resized);

    final inputs = {
      'image': OrtValueTensor.createTensorWithDataList(
        tensor,
        [1, 3, _inputSize, _inputSize],
      ),
    };
    final outputs = await _session!.runAsync(OrtRunOptions(), inputs);
    final logits = (outputs![0]!.value as List<List<double>>)[0];
    final probs = _softmax(logits);

    final sortedIdx = List.generate(probs.length, (i) => i)
      ..sort((a, b) => probs[b].compareTo(probs[a]));

    final top3 = sortedIdx.take(3).toList();
    final predictions = top3.asMap().entries.map((e) {
      final idx = e.value;
      final code = idx < _classCodes.length ? _classCodes[idx] : 'UNKNOWN';
      final urgency = _urgencyMap[code] ?? 'YELLOW';
      return Prediction(
        rank: e.key + 1,
        classId: idx,
        disease: idx < _classNames.length ? _classNames[idx] : 'Unknown',
        code: code,
        confidence: probs[idx],
        confidencePct: '${(probs[idx] * 100).toStringAsFixed(1)}%',
        urgency: urgency,
      );
    }).toList();

    return OfflineResult(
      predictions: predictions,
      topPrediction: predictions.first,
      lowConfidence: predictions.first.confidence < _confidenceThreshold,
    );
  }

  Float32List _imageToTensor(img.Image image) {
    final tensor = Float32List(3 * _inputSize * _inputSize);
    for (int c = 0; c < 3; c++) {
      for (int y = 0; y < _inputSize; y++) {
        for (int x = 0; x < _inputSize; x++) {
          final pixel = image.getPixel(x, y);
          final channelValue = c == 0
              ? pixel.r / 255.0
              : c == 1
                  ? pixel.g / 255.0
                  : pixel.b / 255.0;
          tensor[c * _inputSize * _inputSize + y * _inputSize + x] =
              ((channelValue - _mean[c]) / _std[c]).toDouble() as double;
        }
      }
    }
    return tensor;
  }

  List<double> _softmax(List<double> logits) {
    final maxVal = logits.reduce(math.max);
    final exps = logits.map((x) => math.exp(x - maxVal)).toList();
    final sum = exps.reduce((a, b) => a + b);
    return exps.map((e) => e / sum).toList();
  }
}

class OfflineResult {
  final List<Prediction> predictions;
  final Prediction topPrediction;
  final bool lowConfidence;
  const OfflineResult({
    required this.predictions,
    required this.topPrediction,
    required this.lowConfidence,
  });
}
