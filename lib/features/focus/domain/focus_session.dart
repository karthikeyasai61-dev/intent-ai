import 'package:cloud_firestore/cloud_firestore.dart';

enum FocusMode { pomodoro, deepWork, custom }

enum FocusSessionStatus { completed, endedEarly }

/// Persisted under `users/{uid}/focusSessions/{sessionId}`.
class FocusSession {
  const FocusSession({
    required this.id,
    required this.uid,
    required this.mode,
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.status,
    required this.startedAt,
    required this.completedAt,
    this.taskId,
    this.taskTitle,
    this.topic,
  });

  final String id;
  final String uid;
  final FocusMode mode;
  final int plannedMinutes;
  final int actualMinutes;
  final FocusSessionStatus status;
  final DateTime startedAt;
  final DateTime completedAt;
  final String? taskId;
  final String? taskTitle;
  final String? topic;

  factory FocusSession.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final modeStr = (data['mode'] as String?) ?? 'pomodoro';
    final statusStr = (data['status'] as String?) ?? 'completed';
    return FocusSession(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      mode: FocusMode.values.firstWhere(
        (m) => m.name == modeStr,
        orElse: () => FocusMode.pomodoro,
      ),
      plannedMinutes: (data['plannedMinutes'] as num?)?.toInt() ?? 25,
      actualMinutes: (data['actualMinutes'] as num?)?.toInt() ?? 0,
      status: FocusSessionStatus.values.firstWhere(
        (s) => s.name == statusStr,
        orElse: () => FocusSessionStatus.completed,
      ),
      startedAt:
          (data['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      completedAt:
          (data['completedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      taskId: data['taskId'] as String?,
      taskTitle: data['taskTitle'] as String?,
      topic: data['topic'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'uid': uid,
        'mode': mode.name,
        'plannedMinutes': plannedMinutes,
        'actualMinutes': actualMinutes,
        'status': status.name,
        'startedAt': Timestamp.fromDate(startedAt),
        'completedAt': Timestamp.fromDate(completedAt),
        'taskId': taskId,
        'taskTitle': taskTitle,
        'topic': topic,
      };
}
