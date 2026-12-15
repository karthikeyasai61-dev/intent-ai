import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:regain_ai/core/ai/ai_service.dart';
import 'package:regain_ai/features/auth/domain/student_profile.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:uuid/uuid.dart';

class PlannerRepository {
  PlannerRepository({
    FirebaseFirestore? firestore,
    AiService? aiService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _ai = aiService ?? AiService();

  final FirebaseFirestore _firestore;
  final AiService _ai;
  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> _plansCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('studyPlans');

  DocumentReference<Map<String, dynamic>> _progressDoc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('careerProgress')
      .doc('current');

  Stream<StudyPlan?> watchActivePlan(String uid) {
    return _plansCol(uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map((qs) {
      if (qs.docs.isEmpty) return null;
      return StudyPlan.fromFirestore(qs.docs.first);
    });
  }

  Future<StudyPlan> generateStudyPlan({
    required StudentProfile profile,
    required CareerProgress? progress,
    required int durationDays,
  }) async {
    final aiPlan = await _ai.generateStudyPlan(
      targetRole: profile.targetRole,
      durationDays: durationDays,
      dailyStudyMinutes: profile.dailyStudyMinutes,
      missingSkills: progress?.missingSkills ?? const [],
    );

    final planId = _uuid.v4();
    final plan = StudyPlan(
      id: planId,
      uid: profile.uid,
      targetRole: profile.targetRole,
      durationDays: aiPlan.durationDays,
      summary: aiPlan.summary,
      tasks: aiPlan.tasks,
    );

    await _plansCol(profile.uid)
        .doc(planId)
        .set(plan.toFirestore(isNew: true));

    final currentProgress = progress ??
        CareerProgress.initial(
          uid: profile.uid,
          targetRole: profile.targetRole,
        );
    await _progressDoc(profile.uid).set(
      currentProgress
          .copyWith(
            completedTasksCount: 0,
            totalTasksCount: plan.tasks.length,
          )
          .toFirestore(),
    );

    return plan;
  }

  Future<void> toggleTaskCompletion({
    required String uid,
    required StudyPlan plan,
    required String taskId,
    required CareerProgress? progress,
  }) async {
    final updatedTasks = plan.tasks.map((t) {
      if (t.id == taskId) {
        return t.copyWith(isCompleted: !t.isCompleted);
      }
      return t;
    }).toList();

    final updatedPlan = plan.copyWith(tasks: updatedTasks);
    await _plansCol(uid).doc(plan.id).set(updatedPlan.toFirestore());

    if (progress != null) {
      await _progressDoc(uid).set(
        progress
            .copyWith(
              completedTasksCount: updatedPlan.completedCount,
              totalTasksCount: updatedTasks.length,
            )
            .toFirestore(),
      );
    }
  }
}
