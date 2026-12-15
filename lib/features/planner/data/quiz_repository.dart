import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:regain_ai/core/ai/adaptive_loop_engine.dart';
import 'package:regain_ai/core/ai/ai_service.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/planner/domain/quiz_models.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:uuid/uuid.dart';

class QuizSubmissionResult {
  const QuizSubmissionResult({
    required this.assessment,
    required this.updatedProgress,
    required this.updatedPlan,
  });

  final QuizAssessment assessment;
  final CareerProgress updatedProgress;
  final StudyPlan updatedPlan;
}

class QuizRepository {
  QuizRepository({
    FirebaseFirestore? firestore,
    AiService? aiService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _ai = aiService ?? AiService();

  final FirebaseFirestore _firestore;
  final AiService _ai;
  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> _assessmentsCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('assessments');

  CollectionReference<Map<String, dynamic>> _plansCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('studyPlans');

  DocumentReference<Map<String, dynamic>> _progressDoc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('careerProgress')
      .doc('current');

  Future<GeneratedQuiz> generateQuiz({
    required String topic,
    required String targetRole,
  }) {
    return _ai.generateTopicQuiz(topic: topic, targetRole: targetRole);
  }

  Future<QuizSubmissionResult> submitQuiz({
    required String uid,
    required GeneratedQuiz quiz,
    required List<int> selectedAnswers,
    required StudyPlan plan,
    required CareerProgress progress,
    required int targetDayNumber,
    String? sourceTaskId,
  }) async {
    var correctCount = 0;
    final missedQuestions = <String>[];

    for (var i = 0; i < quiz.questions.length; i++) {
      final q = quiz.questions[i];
      if (selectedAnswers[i] == q.correctIndex) {
        correctCount++;
      } else {
        missedQuestions.add(q.question);
      }
    }

    final scorePercentage = (correctCount / quiz.questions.length) * 100.0;
    final passed = scorePercentage >= AdaptiveLoopEngine.quizPassThreshold;

    final evaluation = await _ai.evaluateQuiz(
      topic: quiz.topic,
      scorePercentage: scorePercentage,
      missedQuestions: missedQuestions,
      targetDayNumber: targetDayNumber,
    );

    final remedialTasks = passed ? <StudyTask>[] : evaluation.remedialTasks;

    final outcome = AdaptiveLoopEngine.applyQuizOutcome(
      plan: plan,
      progress: progress,
      topic: quiz.topic,
      scorePercentage: scorePercentage,
      remedialTasks: remedialTasks,
      sourceTaskId: sourceTaskId,
    );

    final assessmentId = _uuid.v4();
    final assessment = QuizAssessment(
      id: assessmentId,
      uid: uid,
      topic: quiz.topic,
      questions: quiz.questions,
      selectedAnswers: selectedAnswers,
      scorePercentage: scorePercentage,
      passed: passed,
      feedback: evaluation.feedback,
      remedialTasksAdded: remedialTasks.length,
      taskId: sourceTaskId,
    );

    await Future.wait([
      _assessmentsCol(uid).doc(assessmentId).set(assessment.toFirestore()),
      _plansCol(uid).doc(plan.id).set(outcome.updatedPlan.toFirestore()),
      _progressDoc(uid).set(outcome.updatedProgress.toFirestore()),
    ]);

    return QuizSubmissionResult(
      assessment: assessment,
      updatedProgress: outcome.updatedProgress,
      updatedPlan: outcome.updatedPlan,
    );
  }
}
