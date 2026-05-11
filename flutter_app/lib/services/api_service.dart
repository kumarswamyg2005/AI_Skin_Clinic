import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../models/analysis_result.dart';

class ApiService {
  String get baseUrl =>
      dotenv.env['API_BASE_URL'] ?? 'http://10.0.2.2:8000'; // Android emulator → localhost

  Future<Map<String, dynamic>> analyzeImage(
    File imageFile, {
    int? age,
    String? gender,
    String? skinTone,
    String? symptoms,
    String? clinicName,
  }) async {
    final uri = Uri.parse('$baseUrl/analyze');
    final request = http.MultipartRequest('POST', uri);

    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );
    if (age != null) request.fields['age'] = age.toString();
    if (gender != null && gender.isNotEmpty) request.fields['gender'] = gender;
    if (skinTone != null && skinTone.isNotEmpty) request.fields['skin_tone'] = skinTone;
    if (symptoms != null && symptoms.isNotEmpty) request.fields['additional_symptoms'] = symptoms;
    if (clinicName != null && clinicName.isNotEmpty) request.fields['clinic_name'] = clinicName;

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final err = jsonDecode(response.body);
      throw ApiException(
        err['detail']?['message'] ?? 'Analysis failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
  }

  Future<List<int>> generateReport({
    required Map<String, dynamic> analysisResult,
    required Map<String, dynamic> advisory,
    Map<String, dynamic>? patientMeta,
    File? originalImage,
  }) async {
    final uri = Uri.parse('$baseUrl/report');
    final request = http.MultipartRequest('POST', uri);

    request.fields['analysis_json'] = jsonEncode(analysisResult);
    request.fields['advisory_json'] = jsonEncode(advisory);
    if (patientMeta != null) {
      request.fields['patient_meta_json'] = jsonEncode(patientMeta);
    }
    if (originalImage != null) {
      request.files.add(
        await http.MultipartFile.fromPath('image', originalImage.path),
      );
    }

    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) {
      return response.bodyBytes.toList();
    } else {
      throw ApiException('Report generation failed (${response.statusCode})');
    }
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
