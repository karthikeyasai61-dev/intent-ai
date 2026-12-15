import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/focus/domain/focus_session.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:uuid/uuid.dart';

class FocusRepository {
  FocusRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> _sessionsCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('focusSessions');

  DocumentReference<Map<String, dynamic>> _progressDoc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('careerProgress')
      .doc('current');

  CollectionReference<Map<String, dynamic>> _plansCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('studyPlans');

  Stream<List<FocusSession>> watchSessions(String uid) {
    return _sessionsCol(uid)
        .orderBy('completedAt', descending: true)
        .limit(30)
        .snapshots()
        .map((qs) => qs.docs.map(FocusSession.fromFirestore).toList());
  }

  Future<FocusSession> saveSession({
    required String uid,
    required FocusMode mode,
    required int plannedMinutes,
    required int actualMinutes,
    required FocusSessionStatus status,
    required DateTime startedAt,
    required DateTime completedAt,
    StudyTask? linkedTask,
    StudyPlan? activePlan,
    CareerProgress? progress,
  }) async {
    final sessionId = _uuid.v4();
    final session = FocusSession(
      id: sessionId,
      uid: uid,
      mode: mode,
      plannedMinutes: plannedMinutes,
      actualMinutes: actualMinutes,
      status: status,
      startedAt: startedAt,
      completedAt: completedAt,
      taskId: linkedTask?.id,
      taskTitle: linkedTask?.title,
      topic: linkedTask?.topic,
    );

    await _sessionsCol(uid).doc(sessionId).set(session.toFirestore());

    if (linkedTask != null && activePlan != null && actualMinutes > 0) {
      final updatedTasks = activePlan.tasks.map((t) {
        if (t.id == linkedTask.id) {
          return t.copyWith(
            focusMinutesLogged: t.focusMinutesLogged + actualMinutes,
            isCompleted: status == FocusSessionStatus.completed
                ? true
                : t.isCompleted,
          );
        }
        return t;
      }).toList();
      final updatedPlan = activePlan.copyWith(tasks: updatedTasks);
      await _plansCol(uid).doc(activePlan.id).set(updatedPlan.toFirestore());

      if (progress != null) {
        await _progressDoc(uid).set(
          progress
              .copyWith(
                totalFocusMinutes: progress.totalFocusMinutes + actualMinutes,
                completedTasksCount: updatedPlan.completedCount,
                totalTasksCount: updatedTasks.length,
              )
              .toFirestore(),
        );
      }
    } else if (progress != null && actualMinutes > 0) {
      await _progressDoc(uid).set(
        progress
            .copyWith(
              totalFocusMinutes: progress.totalFocusMinutes + actualMinutes,
            )
            .toFirestore(),
      );
    }

    return session;
  }
}
