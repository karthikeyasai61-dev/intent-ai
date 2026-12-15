import 'package:cloud_firestore/cloud_firestore.dart';

class StudyTask {
  const StudyTask({
    required this.id,
    required this.dayNumber,
    required this.topic,
    required this.title,
    required this.description,
    required this.estimatedMinutes,
    required this.resourceTitle,
    required this.resourceUrlOrQuery,
    this.isCompleted = false,
    this.isRemedial = false,
    this.quizPassed,
    this.focusMinutesLogged = 0,
  });

  final String id;
  final int dayNumber;
  final String topic;
  final String title;
  final String description;
  final int estimatedMinutes;
  final String resourceTitle;
  final String resourceUrlOrQuery;
  final bool isCompleted;
  final bool isRemedial;
  final bool? quizPassed;
  final int focusMinutesLogged;

  factory StudyTask.fromMap(Map<String, dynamic> map) {
    return StudyTask(
      id: (map['id'] as String?) ?? '',
      dayNumber: (map['dayNumber'] as num?)?.toInt() ?? 1,
      topic: (map['topic'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      estimatedMinutes: (map['estimatedMinutes'] as num?)?.toInt() ?? 30,
      resourceTitle: (map['resourceTitle'] as String?) ?? '',
      resourceUrlOrQuery: (map['resourceUrlOrQuery'] as String?) ?? '',
      isCompleted: (map['isCompleted'] as bool?) ?? false,
      isRemedial: (map['isRemedial'] as bool?) ?? false,
      quizPassed: map['quizPassed'] as bool?,
      focusMinutesLogged: (map['focusMinutesLogged'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'dayNumber': dayNumber,
        'topic': topic,
        'title': title,
        'description': description,
        'estimatedMinutes': estimatedMinutes,
        'resourceTitle': resourceTitle,
        'resourceUrlOrQuery': resourceUrlOrQuery,
        'isCompleted': isCompleted,
        'isRemedial': isRemedial,
        'quizPassed': quizPassed,
        'focusMinutesLogged': focusMinutesLogged,
      };

  StudyTask copyWith({
    bool? isCompleted,
    bool? isRemedial,
    bool? quizPassed,
    int? focusMinutesLogged,
  }) {
    return StudyTask(
      id: id,
      dayNumber: dayNumber,
      topic: topic,
      title: title,
      description: description,
      estimatedMinutes: estimatedMinutes,
      resourceTitle: resourceTitle,
      resourceUrlOrQuery: resourceUrlOrQuery,
      isCompleted: isCompleted ?? this.isCompleted,
      isRemedial: isRemedial ?? this.isRemedial,
      quizPassed: quizPassed ?? this.quizPassed,
      focusMinutesLogged: focusMinutesLogged ?? this.focusMinutesLogged,
    );
  }
}

/// Persisted under `users/{uid}/studyPlans/{planId}`.
class StudyPlan {
  const StudyPlan({
    required this.id,
    required this.uid,
    required this.targetRole,
    required this.durationDays,
    required this.summary,
    required this.tasks,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String uid;
  final String targetRole;
  final int durationDays;
  final String summary;
  final List<StudyTask> tasks;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get completedCount => tasks.where((t) => t.isCompleted).length;
  int get remedialCount => tasks.where((t) => t.isRemedial).length;

  factory StudyPlan.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return StudyPlan(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      targetRole: (data['targetRole'] as String?) ?? '',
      durationDays: (data['durationDays'] as num?)?.toInt() ?? 60,
      summary: (data['summary'] as String?) ?? '',
      tasks: (data['tasks'] as List<dynamic>?)
              ?.map((e) => StudyTask.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          const [],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore({bool isNew = false}) => {
        'uid': uid,
        'targetRole': targetRole,
        'durationDays': durationDays,
        'summary': summary,
        'tasks': tasks.map((t) => t.toMap()).toList(),
        if (isNew) 'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  StudyPlan copyWith({List<StudyTask>? tasks}) {
    return StudyPlan(
      id: id,
      uid: uid,
      targetRole: targetRole,
      durationDays: durationDays,
      summary: summary,
      tasks: tasks ?? this.tasks,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
