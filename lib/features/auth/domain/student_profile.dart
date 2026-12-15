import 'package:cloud_firestore/cloud_firestore.dart';

/// Student profile persisted under `users/{uid}`.
class StudentProfile {
  const StudentProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.college,
    required this.branch,
    required this.year,
    required this.targetRole,
    required this.existingSkills,
    required this.dailyStudyMinutes,
    required this.onboardingComplete,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String name;
  final String college;
  final String branch;
  final String year;
  final String targetRole;
  final List<String> existingSkills;
  final int dailyStudyMinutes;
  final bool onboardingComplete;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory StudentProfile.empty({required String uid, required String email}) {
    return StudentProfile(
      uid: uid,
      email: email,
      name: '',
      college: '',
      branch: '',
      year: '3rd Year',
      targetRole: '',
      existingSkills: const [],
      dailyStudyMinutes: 60,
      onboardingComplete: false,
    );
  }

  factory StudentProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return StudentProfile(
      uid: doc.id,
      email: (data['email'] as String?) ?? '',
      name: (data['name'] as String?) ?? '',
      college: (data['college'] as String?) ?? '',
      branch: (data['branch'] as String?) ?? '',
      year: (data['year'] as String?) ?? '3rd Year',
      targetRole: (data['targetRole'] as String?) ?? '',
      existingSkills: (data['existingSkills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      dailyStudyMinutes: (data['dailyStudyMinutes'] as num?)?.toInt() ?? 60,
      onboardingComplete: (data['onboardingComplete'] as bool?) ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore({bool isNew = false}) {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'college': college,
      'branch': branch,
      'year': year,
      'targetRole': targetRole,
      'existingSkills': existingSkills,
      'dailyStudyMinutes': dailyStudyMinutes,
      'onboardingComplete': onboardingComplete,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  StudentProfile copyWith({
    String? name,
    String? college,
    String? branch,
    String? year,
    String? targetRole,
    List<String>? existingSkills,
    int? dailyStudyMinutes,
    bool? onboardingComplete,
  }) {
    return StudentProfile(
      uid: uid,
      email: email,
      name: name ?? this.name,
      college: college ?? this.college,
      branch: branch ?? this.branch,
      year: year ?? this.year,
      targetRole: targetRole ?? this.targetRole,
      existingSkills: existingSkills ?? this.existingSkills,
      dailyStudyMinutes: dailyStudyMinutes ?? this.dailyStudyMinutes,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
