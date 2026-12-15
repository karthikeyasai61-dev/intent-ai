import 'package:cloud_firestore/cloud_firestore.dart';

class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      question: (map['question'] as String?) ?? '',
      options: (map['options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      correctIndex: (map['correctIndex'] as num?)?.toInt() ?? 0,
      explanation: (map['explanation'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'explanation': explanation,
      };
}

class GeneratedQuiz {
  const GeneratedQuiz({
    required this.topic,
    required this.questions,
  });

  final String topic;
  final List<QuizQuestion> questions;
}

/// Persisted under `users/{uid}/assessments/{assessmentId}`.
class QuizAssessment {
  const QuizAssessment({
    required this.id,
    required this.uid,
    required this.topic,
    required this.questions,
    required this.selectedAnswers,
    required this.scorePercentage,
    required this.passed,
    required this.feedback,
    required this.remedialTasksAdded,
    this.taskId,
    this.createdAt,
  });

  final String id;
  final String uid;
  final String topic;
  final List<QuizQuestion> questions;
  final List<int> selectedAnswers;
  final double scorePercentage;
  final bool passed;
  final String feedback;
  final int remedialTasksAdded;
  final String? taskId;
  final DateTime? createdAt;

  factory QuizAssessment.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return QuizAssessment(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      topic: (data['topic'] as String?) ?? '',
      questions: (data['questions'] as List<dynamic>?)
              ?.map((e) => QuizQuestion.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          const [],
      selectedAnswers: (data['selectedAnswers'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      scorePercentage: (data['scorePercentage'] as num?)?.toDouble() ?? 0,
      passed: (data['passed'] as bool?) ?? false,
      feedback: (data['feedback'] as String?) ?? '',
      remedialTasksAdded:
          (data['remedialTasksAdded'] as num?)?.toInt() ?? 0,
      taskId: data['taskId'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'uid': uid,
        'topic': topic,
        'questions': questions.map((q) => q.toMap()).toList(),
        'selectedAnswers': selectedAnswers,
        'scorePercentage': scorePercentage,
        'passed': passed,
        'feedback': feedback,
        'remedialTasksAdded': remedialTasksAdded,
        'taskId': taskId,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
