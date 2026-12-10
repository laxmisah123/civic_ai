import 'package:cloud_firestore/cloud_firestore.dart';

enum IssueCategory {
  pothole('Pothole', 'Roads Department'),
  garbage('Garbage', 'Municipal Sanitation Department'),
  brokenStreetlight('Broken streetlight', 'Electricity Authority'),
  waterLeakage('Water leakage', 'Water Supply Department'),
  damagedRoad('Damaged road', 'Roads Department'),
  other('Other civic issue', 'Municipal Ward Office');

  const IssueCategory(this.label, this.defaultDepartment);

  final String label;
  final String defaultDepartment;

  static IssueCategory parse(Object? value) {
    final normalized = value?.toString().toLowerCase().trim() ?? '';
    if (normalized.contains('pothole')) return IssueCategory.pothole;
    if (normalized.contains('garbage') ||
        normalized.contains('waste') ||
        normalized.contains('litter')) {
      return IssueCategory.garbage;
    }
    if (normalized.contains('streetlight') ||
        normalized.contains('street light') ||
        normalized.contains('lamp')) {
      return IssueCategory.brokenStreetlight;
    }
    if (normalized.contains('water') || normalized.contains('leak')) {
      return IssueCategory.waterLeakage;
    }
    if (normalized.contains('road') || normalized.contains('pavement')) {
      return IssueCategory.damagedRoad;
    }
    return IssueCategory.other;
  }
}

enum IssueSeverity {
  low('Low'),
  medium('Medium'),
  high('High');

  const IssueSeverity(this.label);

  final String label;

  static IssueSeverity parse(Object? value) {
    return switch (value?.toString().toLowerCase().trim()) {
      'high' || 'critical' || 'urgent' => IssueSeverity.high,
      'medium' || 'moderate' => IssueSeverity.medium,
      _ => IssueSeverity.low,
    };
  }
}

enum ReportStatus {
  draft('Saved on this device'),
  submitted('Submitted'),
  reviewing('Under review'),
  inProgress('In progress'),
  resolved('Resolved');

  const ReportStatus(this.label);

  final String label;

  static ReportStatus parse(Object? value) {
    final normalized = value?.toString().toLowerCase().trim() ?? '';
    if (normalized == 'draft') return ReportStatus.draft;
    if (normalized.contains('resolv') || normalized.contains('closed')) {
      return ReportStatus.resolved;
    }
    if (normalized.contains('progress') || normalized.contains('assigned')) {
      return ReportStatus.inProgress;
    }
    if (normalized.contains('review') || normalized.contains('verif')) {
      return ReportStatus.reviewing;
    }
    return ReportStatus.submitted;
  }
}

class IssueAnalysis {
  const IssueAnalysis({
    required this.category,
    required this.severity,
    required this.description,
    required this.department,
  });

  final IssueCategory category;
  final IssueSeverity severity;
  final String description;
  final String department;

  factory IssueAnalysis.fromJson(Map<String, dynamic> json) {
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Gemini response is missing "$key".');
      }
      return value.trim();
    }

    return IssueAnalysis(
      category: IssueCategory.parse(requiredText('category')),
      severity: IssueSeverity.parse(requiredText('severity')),
      description: requiredText('description'),
      department: requiredText('recommendedDepartment'),
    );
  }

  IssueAnalysis copyWith({
    IssueCategory? category,
    IssueSeverity? severity,
    String? description,
    String? department,
  }) {
    return IssueAnalysis(
      category: category ?? this.category,
      severity: severity ?? this.severity,
      description: description ?? this.description,
      department: department ?? this.department,
    );
  }
}

class CivicReport {
  const CivicReport({
    required this.id,
    required this.category,
    required this.severity,
    required this.description,
    required this.department,
    required this.status,
    this.userId,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.createdAt,
    this.isLocalDraft = false,
  });

  final String id;
  final String? userId;
  final String? imageUrl;
  final IssueCategory category;
  final IssueSeverity severity;
  final String description;
  final String department;
  final ReportStatus status;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;
  final bool isLocalDraft;

  factory CivicReport.fromMap(String id, Map<String, dynamic> data) {
    final createdAtValue = data['createdAt'];
    final createdAt = switch (createdAtValue) {
      Timestamp value => value.toDate(),
      DateTime value => value,
      _ => null,
    };

    return CivicReport(
      id: id,
      userId: data['userId'] as String?,
      imageUrl: data['imageUrl'] as String?,
      category: IssueCategory.parse(data['category']),
      severity: IssueSeverity.parse(data['severity']),
      description: data['description'] as String? ?? '',
      department: data['recommendedDepartment'] as String? ?? '',
      status: ReportStatus.parse(data['status']),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      createdAt: createdAt,
      isLocalDraft: data['isLocalDraft'] as bool? ?? false,
    );
  }
}
