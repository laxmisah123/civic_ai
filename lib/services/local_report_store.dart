import 'dart:typed_data';

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/civic_report.dart';

class OfflineReportDraft {
  const OfflineReportDraft({
    required this.id,
    required this.imageBytes,
    required this.imageMimeType,
    required this.analysis,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  final String id;
  final Uint8List imageBytes;
  final String imageMimeType;
  final IssueAnalysis analysis;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  factory OfflineReportDraft.fromMap(String id, Map<dynamic, dynamic> map) {
    final imageBytes = map['imageBytes'];
    if (imageBytes is! Uint8List) {
      throw const FormatException('Offline report image data is invalid.');
    }

    return OfflineReportDraft(
      id: id,
      imageBytes: imageBytes,
      imageMimeType: map['imageMimeType'] as String,
      analysis: IssueAnalysis(
        category: IssueCategory.parse(map['category']),
        severity: IssueSeverity.parse(map['severity']),
        description: map['description'] as String,
        department: map['recommendedDepartment'] as String,
      ),
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
    );
  }

  CivicReport toCivicReport() {
    return CivicReport(
      id: id,
      category: analysis.category,
      severity: analysis.severity,
      description: analysis.description,
      department: analysis.department,
      status: ReportStatus.draft,
      latitude: latitude,
      longitude: longitude,
      createdAt: createdAt,
      isLocalDraft: true,
    );
  }

  Map<String, Object> toMap() {
    return {
      'imageBytes': imageBytes,
      'imageMimeType': imageMimeType,
      'category': analysis.category.label,
      'severity': analysis.severity.label,
      'description': analysis.description,
      'recommendedDepartment': analysis.department,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }
}

class LocalReportStore {
  LocalReportStore(this._box);

  final Box<Map> _box;

  Future<CivicReport> saveDraft({
    required XFile image,
    required IssueAnalysis analysis,
    required double latitude,
    required double longitude,
  }) async {
    final bytes = await image.readAsBytes();
    final draft = OfflineReportDraft(
      id: const Uuid().v4(),
      imageBytes: bytes,
      imageMimeType: _imageMimeType(image),
      analysis: analysis,
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime.now(),
    );
    await _box.put(draft.id, draft.toMap());
    return draft.toCivicReport();
  }

  List<OfflineReportDraft> pendingDrafts() {
    final drafts = _box.toMap().entries.map((entry) {
      return OfflineReportDraft.fromMap(
        entry.key.toString(),
        Map<dynamic, dynamic>.from(entry.value),
      );
    }).toList();
    drafts.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return drafts;
  }

  Stream<List<CivicReport>> watchDrafts() async* {
    List<CivicReport> currentDrafts() =>
        pendingDrafts().map((draft) => draft.toCivicReport()).toList();

    yield currentDrafts();
    yield* _box.watch().map((_) => currentDrafts());
  }

  Future<void> deleteDraft(String id) => _box.delete(id);

  String _imageMimeType(XFile image) {
    final mimeType = image.mimeType;
    if (mimeType != null && mimeType.startsWith('image/')) return mimeType;

    return switch (image.name.split('.').last.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }
}
