import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/civic_report.dart';

class IssueAnalysisService {
  IssueAnalysisService({FirebaseAI? firebaseAI})
    : _firebaseAI = firebaseAI ?? FirebaseAI.googleAI();

  final FirebaseAI _firebaseAI;

  Future<IssueAnalysis> analyzeImage({
    required Uint8List imageBytes,
    required String mimeType,
  }) async {
    final model = _firebaseAI.generativeModel(
      model: 'gemini-2.5-flash',
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        temperature: 0.2,
      ),
    );
    final response = await model.generateContent([
      Content.multi([
        TextPart(
          'Review this photo for a visible civic infrastructure issue in Nepal. '
          'Only classify potholes, garbage, broken streetlights, water leakage, '
          'or damaged roads. If none is clear, use "Other civic issue". '
          'Return only JSON with string fields category, severity, description, '
          'and recommendedDepartment. Severity must be Low, Medium, or High. '
          'Do not infer a location or claim that an authority has verified it.',
        ),
        InlineDataPart(mimeType, imageBytes),
      ]),
    ]);

    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('Gemini returned an empty analysis.');
    }
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const FormatException('Gemini returned an invalid report format.');
    }
    return IssueAnalysis.fromJson(Map<String, dynamic>.from(decoded));
  }
}
