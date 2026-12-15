import 'package:cloud_firestore/cloud_firestore.dart';

/// Persisted under `users/{uid}/resumes/{resumeId}`.
class ResumeAnalysis {
  const ResumeAnalysis({
    required this.id,
    required this.uid,
    required this.fileName,
    required this.storageUrl,
    required this.extractedText,
    required this.extractedSkills,
    required this.experienceSummary,
    required this.educationSummary,
    required this.strengths,
    required this.readinessScore,
    this.createdAt,
  });

  final String id;
  final String uid;
  final String fileName;
  final String storageUrl;
  final String extractedText;
  final List<String> extractedSkills;
  final String experienceSummary;
  final String educationSummary;
  final List<String> strengths;
  final double readinessScore;
  final DateTime? createdAt;

  factory ResumeAnalysis.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return ResumeAnalysis(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      fileName: (data['fileName'] as String?) ?? '',
      storageUrl: (data['storageUrl'] as String?) ?? '',
      extractedText: (data['extractedText'] as String?) ?? '',
      extractedSkills: (data['extractedSkills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      experienceSummary: (data['experienceSummary'] as String?) ?? '',
      educationSummary: (data['educationSummary'] as String?) ?? '',
      strengths: (data['strengths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      readinessScore: (data['readinessScore'] as num?)?.toDouble() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'fileName': fileName,
      'storageUrl': storageUrl,
      'extractedText': extractedText,
      'extractedSkills': extractedSkills,
      'experienceSummary': experienceSummary,
      'educationSummary': educationSummary,
      'strengths': strengths,
      'readinessScore': readinessScore,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
