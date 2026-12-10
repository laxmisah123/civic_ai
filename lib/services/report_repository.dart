import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../models/civic_report.dart';
import 'auth_service.dart';
import 'local_report_store.dart';

class ReportRepository {
  ReportRepository({
    required LocalReportStore localStore,
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    AuthService? authService,
  }) : _localStore = localStore,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? FirebaseStorage.instance,
       _authService = authService ?? AuthService();

  final LocalReportStore _localStore;
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final AuthService _authService;

  Future<CivicReport> saveDraft({
    required XFile image,
    required IssueAnalysis analysis,
    required double latitude,
    required double longitude,
  }) async {
    return _localStore.saveDraft(
      image: image,
      analysis: analysis,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<int> syncPendingReports() async {
    var syncedCount = 0;
    for (final draft in _localStore.pendingDrafts()) {
      await _uploadDraft(draft);
      await _localStore.deleteDraft(draft.id);
      syncedCount++;
    }
    return syncedCount;
  }

  Future<void> _uploadDraft(OfflineReportDraft draft) async {
    final user = await _authService.ensureSignedIn();
    final report = _firestore.collection('reports').doc(draft.id);
    final publicReport = _firestore
        .collection('publicReports')
        .doc(draft.id);
    final imageReference = _storage
        .ref()
        .child('reports/${user.uid}/${draft.id}');

    await imageReference.putData(
      draft.imageBytes,
      SettableMetadata(contentType: draft.imageMimeType),
    );
    final imageUrl = await imageReference.getDownloadURL();
    final batch = _firestore.batch();

    batch.set(report, {
      'userId': user.uid,
      'imageUrl': imageUrl,
      'category': draft.analysis.category.label,
      'severity': draft.analysis.severity.label,
      'description': draft.analysis.description,
      'recommendedDepartment': draft.analysis.department,
      'latitude': draft.latitude,
      'longitude': draft.longitude,
      'status': ReportStatus.submitted.name,
      'createdAt': Timestamp.fromDate(draft.createdAt),
    });
    batch.set(publicReport, {
      'category': draft.analysis.category.label,
      'severity': draft.analysis.severity.label,
      'description': draft.analysis.description,
      'recommendedDepartment': draft.analysis.department,
      'latitude': draft.latitude,
      'longitude': draft.longitude,
      'status': ReportStatus.submitted.name,
      'createdAt': Timestamp.fromDate(draft.createdAt),
    });
    await batch.commit();
  }

  Stream<List<CivicReport>> watchMyReports() async* {
    final user = await _authService.ensureSignedIn();
    yield* _firestore
        .collection('reports')
        .where('userId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => CivicReport.fromMap(document.id, document.data()))
              .toList(growable: false),
        );
  }

  Stream<List<CivicReport>> watchMapReports() async* {
    await _authService.ensureSignedIn();
    yield* _firestore
        .collection('publicReports')
        .limit(500)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => CivicReport.fromMap(document.id, document.data()))
              .toList(growable: false),
        );
  }
}
