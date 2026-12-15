import 'package:flutter_test/flutter_test.dart';
import 'package:regain_ai/core/ai/ai_validators.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';

void main() {
  group('AiValidators.validateResumeAnalysis', () {
    test('accepts valid resume analysis JSON', () {
      final res = AiValidators.validateResumeAnalysis({
        'extractedSkills': ['Dart', 'Flutter', 'SQL'],
        'experienceSummary': 'Built 2 mobile apps during internship.',
        'educationSummary': 'B.Tech CSE 3rd Year',
        'strengths': ['Clean UI', 'Fast learner'],
        'initialReadinessEstimate': 62,
      });

      expect(res.extractedSkills, ['Dart', 'Flutter', 'SQL']);
      expect(res.initialReadinessEstimate, 62);
    });

    test('rejects out-of-range readiness score', () {
      expect(
        () => AiValidators.validateResumeAnalysis({
          'extractedSkills': ['Dart'],
          'experienceSummary': 'Exp',
          'educationSummary': 'Edu',
          'strengths': <String>[],
          'initialReadinessEstimate': 120,
        }),
        throwsA(isA<AiValidationException>()),
      );
    });

    test('rejects empty extractedSkills', () {
      expect(
        () => AiValidators.validateResumeAnalysis({
          'extractedSkills': <String>[],
          'experienceSummary': 'Exp',
          'educationSummary': 'Edu',
          'strengths': <String>[],
          'initialReadinessEstimate': 50,
        }),
        throwsA(isA<AiValidationException>()),
      );
    });
  });

  group('AiValidators.validateSkillGapAnalysis', () {
    test('accepts valid skill gap JSON and enforces disclaimer', () {
      final res = AiValidators.validateSkillGapAnalysis({
        'targetRole': 'Software Engineer Intern',
        'matchedSkills': ['Git', 'SQL'],
        'missingSkills': [
          {
            'skill': 'Data Structures',
            'priority': 'high',
            'reason': 'Core interview topic',
          },
        ],
        'readinessScore': 54,
      });

      expect(res.targetRole, 'Software Engineer Intern');
      expect(res.missingSkills.first.priority, SkillGapPriority.high);
      expect(res.scoreDisclaimer, 'AI estimate, not an employer ATS score');
    });

    test('rejects invalid priority', () {
      expect(
        () => AiValidators.validateSkillGapAnalysis({
          'targetRole': 'SWE',
          'matchedSkills': ['Git'],
          'missingSkills': [
            {
              'skill': 'DSA',
              'priority': 'urgent',
              'reason': 'Needed',
            },
          ],
          'readinessScore': 50,
        }),
        throwsA(isA<AiValidationException>()),
      );
    });
  });

  group('AiValidators.validateStudyPlan', () {
    test('accepts valid 60-day study plan and sanitizes unvetted URLs', () {
      final plan = AiValidators.validateStudyPlan({
        'durationDays': 60,
        'summary': '60-day roadmap',
        'tasks': [
          {
            'dayNumber': 2,
            'topic': 'Trees',
            'title': 'Binary Tree Traversals',
            'description': 'Practice BFS and DFS.',
            'estimatedMinutes': 45,
            'resourceTitle': 'Invented Blog',
            'resourceUrlOrQuery': 'https://random-invented-site.xyz/trees-guide',
          },
          {
            'dayNumber': 1,
            'topic': 'Arrays',
            'title': 'Two Pointers',
            'description': 'Solve 3 array problems.',
            'estimatedMinutes': 40,
            'resourceTitle': 'NeetCode',
            'resourceUrlOrQuery': 'https://neetcode.io/roadmap',
          },
        ],
      });

      expect(plan.durationDays, 60);
      expect(plan.tasks.length, 2);
      // Sorted by dayNumber
      expect(plan.tasks.first.dayNumber, 1);
      expect(plan.tasks.first.resourceUrlOrQuery, 'https://neetcode.io/roadmap');
      // Unvetted URL converted to safe search query
      expect(plan.tasks.last.resourceUrlOrQuery, startsWith('search:'));
    });

    test('rejects invalid durationDays', () {
      expect(
        () => AiValidators.validateStudyPlan({
          'durationDays': 45,
          'summary': 'Invalid',
          'tasks': [],
        }),
        throwsA(isA<AiValidationException>()),
      );
    });
  });

  group('AiValidators.validateQuiz', () {
    Map<String, dynamic> validQuestion(int i) => {
          'question': 'Question $i?',
          'options': ['A', 'B', 'C', 'D'],
          'correctIndex': 1,
          'explanation': 'Because B.',
        };

    test('accepts 5 valid questions', () {
      final quiz = AiValidators.validateQuiz({
        'topic': 'Arrays',
        'questions': List.generate(5, validQuestion),
      });

      expect(quiz.questions.length, 5);
      expect(quiz.questions.first.correctIndex, 1);
    });

    test('rejects quiz with != 5 questions', () {
      expect(
        () => AiValidators.validateQuiz({
          'topic': 'Arrays',
          'questions': List.generate(3, validQuestion),
        }),
        throwsA(isA<AiValidationException>()),
      );
    });
  });
}
