import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';
import 'package:regain_ai/features/planner/domain/quiz_models.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:uuid/uuid.dart';

class AiValidationException implements Exception {
  AiValidationException(this.message);

  final String message;

  @override
  String toString() => 'AiValidationException: $message';
}

class ValidatedResumeAnalysis {
  const ValidatedResumeAnalysis({
    required this.extractedSkills,
    required this.experienceSummary,
    required this.educationSummary,
    required this.strengths,
    required this.initialReadinessEstimate,
  });

  final List<String> extractedSkills;
  final String experienceSummary;
  final String educationSummary;
  final List<String> strengths;
  final double initialReadinessEstimate;
}

class ValidatedStudyPlanPayload {
  const ValidatedStudyPlanPayload({
    required this.durationDays,
    required this.summary,
    required this.tasks,
  });

  final int durationDays;
  final String summary;
  final List<StudyTask> tasks;
}

class ValidatedQuizEvaluation {
  const ValidatedQuizEvaluation({
    required this.feedback,
    required this.remedialTasks,
  });

  final String feedback;
  final List<StudyTask> remedialTasks;
}

/// Validates AI JSON payloads strictly against `docs/ai_schemas.md`.
abstract final class AiValidators {
  static const _uuid = Uuid();

  static const Set<String> vettedDomains = {
    'developer.android.com',
    'docs.flutter.dev',
    'dart.dev',
    'neetcode.io',
    'leetcode.com',
    'roadmap.sh',
    'developer.mozilla.org',
    'firebase.google.com',
    'docs.python.org',
    'react.dev',
    'reactjs.org',
    'www.geeksforgeeks.org',
    'geeksforgeeks.org',
    'kotlinlang.org',
    'postgresql.org',
    'git-scm.com',
    'web.dev',
  };

  /// Ensures resource links come from vetted domains or are safe search queries
  /// (never invented/unvetted URLs).
  static String sanitizeResourceUrlOrQuery(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'search: study topic tutorial';

    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      final host = uri.host.toLowerCase();
      final isVetted = vettedDomains.any(
        (d) => host == d || host.endsWith('.$d'),
      );
      if (isVetted) {
        return trimmed;
      }
      // Convert unvetted URL into a safe search query instead of keeping an invented link.
      final fallbackTerm = uri.pathSegments
          .where((s) => s.isNotEmpty)
          .join(' ')
          .replaceAll('-', ' ')
          .trim();
      return fallbackTerm.isEmpty
          ? 'search: ${uri.host}'
          : 'search: $fallbackTerm';
    }
    return trimmed;
  }

  static double _requireScore(dynamic value, String fieldName) {
    if (value is! num) {
      throw AiValidationException('$fieldName must be a number');
    }
    final d = value.toDouble();
    if (d.isNaN || d < 0 || d > 100) {
      throw AiValidationException('$fieldName must be between 0 and 100');
    }
    return d;
  }

  static String _requireNonEmptyString(dynamic value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw AiValidationException('$fieldName must be a non-empty string');
    }
    return value.trim();
  }

  static List<String> _requireStringList(
    dynamic value,
    String fieldName, {
    bool allowEmpty = false,
  }) {
    if (value is! List) {
      throw AiValidationException('$fieldName must be a list');
    }
    final items = value
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (!allowEmpty && items.isEmpty) {
      throw AiValidationException('$fieldName must not be empty');
    }
    return items;
  }

  static ValidatedResumeAnalysis validateResumeAnalysis(
    Map<String, dynamic> json,
  ) {
    final skills = _requireStringList(
      json['extractedSkills'],
      'extractedSkills',
    );
    final exp = _requireNonEmptyString(
      json['experienceSummary'],
      'experienceSummary',
    );
    final edu = _requireNonEmptyString(
      json['educationSummary'],
      'educationSummary',
    );
    final strengths = _requireStringList(
      json['strengths'],
      'strengths',
      allowEmpty: true,
    );
    final score = _requireScore(
      json['initialReadinessEstimate'],
      'initialReadinessEstimate',
    );

    return ValidatedResumeAnalysis(
      extractedSkills: skills,
      experienceSummary: exp,
      educationSummary: edu,
      strengths: strengths,
      initialReadinessEstimate: score,
    );
  }

  static SkillGapAnalysis validateSkillGapAnalysis(
    Map<String, dynamic> json,
  ) {
    final targetRole = _requireNonEmptyString(json['targetRole'], 'targetRole');
    final matched = _requireStringList(
      json['matchedSkills'],
      'matchedSkills',
      allowEmpty: true,
    );
    final rawMissing = json['missingSkills'];
    if (rawMissing is! List || rawMissing.isEmpty) {
      throw AiValidationException('missingSkills must be a non-empty list');
    }

    final missing = <MissingSkill>[];
    for (final item in rawMissing) {
      if (item is! Map) {
        throw AiValidationException('Each missingSkill must be an object');
      }
      final map = Map<String, dynamic>.from(item);
      final skill = _requireNonEmptyString(map['skill'], 'missingSkills.skill');
      final reason =
          _requireNonEmptyString(map['reason'], 'missingSkills.reason');
      final rawPriority = (map['priority'] as String?)?.toLowerCase().trim();
      final priority = switch (rawPriority) {
        'high' => SkillGapPriority.high,
        'medium' => SkillGapPriority.medium,
        'low' => SkillGapPriority.low,
        _ => throw AiValidationException(
            'missingSkills.priority must be high, medium, or low',
          ),
      };
      missing.add(MissingSkill(skill: skill, priority: priority, reason: reason));
    }

    final score = _requireScore(json['readinessScore'], 'readinessScore');

    return SkillGapAnalysis(
      targetRole: targetRole,
      matchedSkills: matched,
      missingSkills: missing,
      readinessScore: score,
      scoreDisclaimer: SkillGapAnalysis.defaultDisclaimer,
    );
  }

  static ValidatedStudyPlanPayload validateStudyPlan(
    Map<String, dynamic> json,
  ) {
    final duration = json['durationDays'];
    if (duration is! num || ![30, 60, 90].contains(duration.toInt())) {
      throw AiValidationException('durationDays must be 30, 60, or 90');
    }
    final durationDays = duration.toInt();
    final summary = _requireNonEmptyString(json['summary'], 'summary');
    final rawTasks = json['tasks'];
    if (rawTasks is! List || rawTasks.isEmpty) {
      throw AiValidationException('tasks must be a non-empty list');
    }

    final tasks = <StudyTask>[];
    for (final item in rawTasks) {
      if (item is! Map) {
        throw AiValidationException('Each task must be an object');
      }
      final map = Map<String, dynamic>.from(item);
      final day = map['dayNumber'];
      if (day is! num || day.toInt() < 1 || day.toInt() > durationDays) {
        throw AiValidationException(
          'task.dayNumber must be between 1 and $durationDays',
        );
      }
      final est = map['estimatedMinutes'];
      if (est is! num || est.toInt() < 10 || est.toInt() > 240) {
        throw AiValidationException(
          'task.estimatedMinutes must be between 10 and 240',
        );
      }
      final topic = _requireNonEmptyString(map['topic'], 'task.topic');
      final title = _requireNonEmptyString(map['title'], 'task.title');
      final desc =
          _requireNonEmptyString(map['description'], 'task.description');
      final resTitle = (map['resourceTitle'] as String?)?.trim();
      final resUrl = (map['resourceUrlOrQuery'] as String?)?.trim() ?? '';

      tasks.add(
        StudyTask(
          id: _uuid.v4(),
          dayNumber: day.toInt(),
          topic: topic,
          title: title,
          description: desc,
          estimatedMinutes: est.toInt(),
          resourceTitle:
              (resTitle == null || resTitle.isEmpty) ? topic : resTitle,
          resourceUrlOrQuery: sanitizeResourceUrlOrQuery(
            resUrl.isEmpty ? 'search: $topic' : resUrl,
          ),
        ),
      );
    }

    tasks.sort((a, b) => a.dayNumber.compareTo(b.dayNumber));

    return ValidatedStudyPlanPayload(
      durationDays: durationDays,
      summary: summary,
      tasks: tasks,
    );
  }

  static GeneratedQuiz validateQuiz(Map<String, dynamic> json) {
    final topic = _requireNonEmptyString(json['topic'], 'topic');
    final rawQuestions = json['questions'];
    if (rawQuestions is! List || rawQuestions.length != 5) {
      throw AiValidationException('questions must contain exactly 5 items');
    }

    final questions = <QuizQuestion>[];
    for (final item in rawQuestions) {
      if (item is! Map) {
        throw AiValidationException('Each question must be an object');
      }
      final map = Map<String, dynamic>.from(item);
      final qText = _requireNonEmptyString(map['question'], 'question.question');
      final options = _requireStringList(map['options'], 'question.options');
      if (options.length != 4) {
        throw AiValidationException(
          'Each question must have exactly 4 options',
        );
      }
      final idx = map['correctIndex'];
      if (idx is! num || idx.toInt() < 0 || idx.toInt() > 3) {
        throw AiValidationException(
          'question.correctIndex must be an integer 0..3',
        );
      }
      final explanation =
          _requireNonEmptyString(map['explanation'], 'question.explanation');
      questions.add(
        QuizQuestion(
          question: qText,
          options: options,
          correctIndex: idx.toInt(),
          explanation: explanation,
        ),
      );
    }

    return GeneratedQuiz(topic: topic, questions: questions);
  }

  static ValidatedQuizEvaluation validateQuizEvaluation(
    Map<String, dynamic> json, {
    required int targetDayNumber,
  }) {
    final feedback = _requireNonEmptyString(json['feedback'], 'feedback');
    final rawRemedial = json['remedialTasks'];
    if (rawRemedial is! List) {
      throw AiValidationException('remedialTasks must be a list');
    }

    final remedialTasks = <StudyTask>[];
    for (final item in rawRemedial) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final topic = _requireNonEmptyString(map['topic'], 'remedial.topic');
      final title = _requireNonEmptyString(map['title'], 'remedial.title');
      final desc =
          _requireNonEmptyString(map['description'], 'remedial.description');
      final est = (map['estimatedMinutes'] as num?)?.toInt() ?? 30;
      final resTitle = (map['resourceTitle'] as String?)?.trim();
      final resUrl = (map['resourceUrlOrQuery'] as String?)?.trim() ?? '';

      remedialTasks.add(
        StudyTask(
          id: _uuid.v4(),
          dayNumber: targetDayNumber,
          topic: topic,
          title: title,
          description: desc,
          estimatedMinutes: est.clamp(10, 120),
          resourceTitle:
              (resTitle == null || resTitle.isEmpty) ? topic : resTitle,
          resourceUrlOrQuery: sanitizeResourceUrlOrQuery(
            resUrl.isEmpty ? 'search: $topic fundamentals' : resUrl,
          ),
          isRemedial: true,
        ),
      );
    }

    return ValidatedQuizEvaluation(
      feedback: feedback,
      remedialTasks: remedialTasks,
    );
  }
}
