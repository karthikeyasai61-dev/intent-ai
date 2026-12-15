import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:regain_ai/core/ai/ai_service.dart';
import 'package:regain_ai/features/auth/domain/student_profile.dart';
import 'package:regain_ai/features/career/data/resume_pdf_extractor.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/career/domain/resume_analysis.dart';
import 'package:uuid/uuid.dart';

class CareerRepository {
  CareerRepository({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    AiService? aiService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _ai = aiService ?? AiService();

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final AiService _ai;
  static const _uuid = Uuid();

  DocumentReference<Map<String, dynamic>> _progressDoc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('careerProgress')
      .doc('current');

  CollectionReference<Map<String, dynamic>> _resumesCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('resumes');

  Stream<CareerProgress?> watchCareerProgress(String uid) {
    return _progressDoc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return CareerProgress.fromFirestore(snap);
    });
  }

  Stream<ResumeAnalysis?> watchLatestResume(String uid) {
    return _resumesCol(uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map((qs) {
      if (qs.docs.isEmpty) return null;
      return ResumeAnalysis.fromFirestore(qs.docs.first);
    });
  }

  Future<CareerProgress> uploadAndAnalyzeResume({
    required StudentProfile profile,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    // 1. Extract text locally from PDF
    final extractedText = ResumePdfExtractor.extractText(fileBytes);

    // 2. Upload PDF to Firebase Storage under users/{uid}/resumes/.
    // If Storage is not provisioned (e.g. Spark plan), proceed with text-only persistence.
    var storageUrl = 'local://extracted-only';
    try {
      final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final storageRef = _storage.ref().child(
            'users/${profile.uid}/resumes/${DateTime.now().millisecondsSinceEpoch}_$safeName',
          );
      await storageRef.putData(
        fileBytes,
        SettableMetadata(contentType: 'application/pdf'),
      );
      storageUrl = await storageRef.getDownloadURL();
    } on FirebaseException {
      storageUrl = 'local://extracted-only';
    }

    // 3. Call AI proxy: Résumé analysis
    final resumeAi = await _ai.analyzeResume(
      resumeText: extractedText,
      targetRole: profile.targetRole,
      existingSkills: profile.existingSkills,
    );

    // 4. Call AI proxy: Skill-gap analysis
    final gapAi = await _ai.analyzeSkillGaps(
      extractedSkills: resumeAi.extractedSkills,
      targetRole: profile.targetRole,
      year: profile.year,
      branch: profile.branch,
    );

    // 5. Persist validated ResumeAnalysis & CareerProgress
    final resumeId = _uuid.v4();
    final resumeDoc = ResumeAnalysis(
      id: resumeId,
      uid: profile.uid,
      fileName: fileName,
      storageUrl: storageUrl,
      extractedText: extractedText,
      extractedSkills: resumeAi.extractedSkills,
      experienceSummary: resumeAi.experienceSummary,
      educationSummary: resumeAi.educationSummary,
      strengths: resumeAi.strengths,
      readinessScore: gapAi.readinessScore,
    );

    await _resumesCol(profile.uid).doc(resumeId).set(resumeDoc.toFirestore());

    final existingProgressSnap = await _progressDoc(profile.uid).get();
    final existingProgress = existingProgressSnap.exists
        ? CareerProgress.fromFirestore(existingProgressSnap)
        : CareerProgress.initial(
            uid: profile.uid,
            targetRole: profile.targetRole,
          );

    final updatedProgress = existingProgress.copyWith(
      readinessScore: gapAi.readinessScore,
      targetRole: gapAi.targetRole,
      matchedSkills: gapAi.matchedSkills,
      missingSkills: gapAi.missingSkills,
      latestResumeId: resumeId,
    );

    await _progressDoc(profile.uid).set(updatedProgress.toFirestore());
    return updatedProgress;
  }
}
