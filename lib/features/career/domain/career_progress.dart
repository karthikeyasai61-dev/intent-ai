import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';

/// Persisted under `users/{uid}/careerProgress/current`.
class CareerProgress {
  const CareerProgress({
    required this.uid,
    required this.readinessScore,
    required this.scoreDisclaimer,
    required this.targetRole,
    required this.matchedSkills,
    required this.missingSkills,
    required this.weakTopics,
    required this.masteredTopics,
    required this.totalFocusMinutes,
    required this.completedTasksCount,
    required this.totalTasksCount,
    required this.quizzesTaken,
    required this.quizzesPassed,
    this.latestResumeId,
    this.updatedAt,
  });

  final String uid;
  final double readinessScore;
  final String scoreDisclaimer;
  final String targetRole;
  final List<String> matchedSkills;
  final List<MissingSkill> missingSkills;
  final List<String> weakTopics;
  final List<String> masteredTopics;
  final int totalFocusMinutes;
  final int completedTasksCount;
  final int totalTasksCount;
  final int quizzesTaken;
  final int quizzesPassed;
  final String? latestResumeId;
  final DateTime? updatedAt;

  factory CareerProgress.initial({
    required String uid,
    required String targetRole,
  }) {
    return CareerProgress(
      uid: uid,
      readinessScore: 0,
      scoreDisclaimer: SkillGapAnalysis.defaultDisclaimer,
      targetRole: targetRole,
      matchedSkills: const [],
      missingSkills: const [],
      weakTopics: const [],
      masteredTopics: const [],
      totalFocusMinutes: 0,
      completedTasksCount: 0,
      totalTasksCount: 0,
      quizzesTaken: 0,
      quizzesPassed: 0,
    );
  }

  factory CareerProgress.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return CareerProgress(
      uid: (data['uid'] as String?) ?? '',
      readinessScore: (data['readinessScore'] as num?)?.toDouble() ?? 0,
      scoreDisclaimer: (data['scoreDisclaimer'] as String?) ??
          SkillGapAnalysis.defaultDisclaimer,
      targetRole: (data['targetRole'] as String?) ?? '',
      matchedSkills: (data['matchedSkills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      missingSkills: (data['missingSkills'] as List<dynamic>?)
              ?.map(
                (e) => MissingSkill.fromMap(Map<String, dynamic>.from(e as Map)),
              )
              .toList() ??
          const [],
      weakTopics: (data['weakTopics'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      masteredTopics: (data['masteredTopics'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      totalFocusMinutes: (data['totalFocusMinutes'] as num?)?.toInt() ?? 0,
      completedTasksCount: (data['completedTasksCount'] as num?)?.toInt() ?? 0,
      totalTasksCount: (data['totalTasksCount'] as num?)?.toInt() ?? 0,
      quizzesTaken: (data['quizzesTaken'] as num?)?.toInt() ?? 0,
      quizzesPassed: (data['quizzesPassed'] as num?)?.toInt() ?? 0,
      latestResumeId: data['latestResumeId'] as String?,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'readinessScore': readinessScore.clamp(0, 100),
      'scoreDisclaimer': scoreDisclaimer,
      'targetRole': targetRole,
      'matchedSkills': matchedSkills,
      'missingSkills': missingSkills.map((e) => e.toMap()).toList(),
      'weakTopics': weakTopics,
      'masteredTopics': masteredTopics,
      'totalFocusMinutes': totalFocusMinutes,
      'completedTasksCount': completedTasksCount,
      'totalTasksCount': totalTasksCount,
      'quizzesTaken': quizzesTaken,
      'quizzesPassed': quizzesPassed,
      'latestResumeId': latestResumeId,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  CareerProgress copyWith({
    double? readinessScore,
    String? targetRole,
    List<String>? matchedSkills,
    List<MissingSkill>? missingSkills,
    List<String>? weakTopics,
    List<String>? masteredTopics,
    int? totalFocusMinutes,
    int? completedTasksCount,
    int? totalTasksCount,
    int? quizzesTaken,
    int? quizzesPassed,
    String? latestResumeId,
  }) {
    return CareerProgress(
      uid: uid,
      readinessScore: readinessScore ?? this.readinessScore,
      scoreDisclaimer: scoreDisclaimer,
      targetRole: targetRole ?? this.targetRole,
      matchedSkills: matchedSkills ?? this.matchedSkills,
      missingSkills: missingSkills ?? this.missingSkills,
      weakTopics: weakTopics ?? this.weakTopics,
      masteredTopics: masteredTopics ?? this.masteredTopics,
      totalFocusMinutes: totalFocusMinutes ?? this.totalFocusMinutes,
      completedTasksCount: completedTasksCount ?? this.completedTasksCount,
      totalTasksCount: totalTasksCount ?? this.totalTasksCount,
      quizzesTaken: quizzesTaken ?? this.quizzesTaken,
      quizzesPassed: quizzesPassed ?? this.quizzesPassed,
      latestResumeId: latestResumeId ?? this.latestResumeId,
      updatedAt: updatedAt,
    );
  }
}
