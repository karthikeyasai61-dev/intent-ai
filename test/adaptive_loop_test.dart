import 'package:flutter_test/flutter_test.dart';
import 'package:regain_ai/core/ai/adaptive_loop_engine.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';

void main() {
  StudyPlan samplePlan() => const StudyPlan(
        id: 'plan-1',
        uid: 'u1',
        targetRole: 'Software Engineer Intern',
        durationDays: 60,
        summary: '60-day plan',
        tasks: [
          StudyTask(
            id: 't1',
            dayNumber: 1,
            topic: 'Arrays & Hashing',
            title: 'Two Pointers',
            description: 'Solve 3 problems.',
            estimatedMinutes: 45,
            resourceTitle: 'NeetCode',
            resourceUrlOrQuery: 'https://neetcode.io/roadmap',
          ),
          StudyTask(
            id: 't2',
            dayNumber: 2,
            topic: 'Trees',
            title: 'Binary Trees',
            description: 'BFS and DFS.',
            estimatedMinutes: 45,
            resourceTitle: 'NeetCode',
            resourceUrlOrQuery: 'https://neetcode.io/roadmap',
          ),
        ],
      );

  CareerProgress sampleProgress() => const CareerProgress(
        uid: 'u1',
        readinessScore: 55.0,
        scoreDisclaimer: 'AI estimate, not an employer ATS score',
        targetRole: 'Software Engineer Intern',
        matchedSkills: ['Git'],
        missingSkills: [],
        weakTopics: [],
        masteredTopics: [],
        totalFocusMinutes: 45,
        completedTasksCount: 1,
        totalTasksCount: 2,
        quizzesTaken: 0,
        quizzesPassed: 0,
      );

  test('Failed quiz (<60%) flags weak topic, adds remedial tasks, lowers score', () {
    const remedial = StudyTask(
      id: 'rem-1',
      dayNumber: 1,
      topic: 'Arrays & Hashing',
      title: 'Remedial: Hash Map Basics',
      description: 'Review hash collisions.',
      estimatedMinutes: 30,
      resourceTitle: 'Search',
      resourceUrlOrQuery: 'search: hash map basics',
      isRemedial: true,
    );

    final result = AdaptiveLoopEngine.applyQuizOutcome(
      plan: samplePlan(),
      progress: sampleProgress(),
      topic: 'Arrays & Hashing',
      scorePercentage: 40.0,
      remedialTasks: [remedial],
      sourceTaskId: 't1',
    );

    expect(result.updatedProgress.weakTopics, contains('Arrays & Hashing'));
    expect(result.updatedProgress.masteredTopics, isEmpty);
    expect(result.updatedProgress.quizzesTaken, 1);
    expect(result.updatedProgress.quizzesPassed, 0);
    expect(result.updatedProgress.readinessScore, lessThan(55.0));

    expect(result.updatedPlan.tasks.length, 3);
    expect(result.updatedPlan.tasks[0].quizPassed, isFalse);
    expect(result.updatedPlan.tasks[1].id, 'rem-1');
    expect(result.updatedPlan.tasks[1].isRemedial, isTrue);
  });

  test('Passed quiz (>=60%) clears weak topic, marks mastered, raises score', () {
    final progressWithWeak = sampleProgress().copyWith(
      weakTopics: ['Arrays & Hashing'],
    );

    final result = AdaptiveLoopEngine.applyQuizOutcome(
      plan: samplePlan(),
      progress: progressWithWeak,
      topic: 'Arrays & Hashing',
      scorePercentage: 80.0,
      remedialTasks: const [],
      sourceTaskId: 't1',
    );

    expect(result.updatedProgress.weakTopics, isEmpty);
    expect(result.updatedProgress.masteredTopics, contains('Arrays & Hashing'));
    expect(result.updatedProgress.quizzesTaken, 1);
    expect(result.updatedProgress.quizzesPassed, 1);
    expect(result.updatedProgress.readinessScore, greaterThan(55.0));
    expect(result.updatedPlan.tasks.length, 2);
    expect(result.updatedPlan.tasks[0].quizPassed, isTrue);
  });

  test('Readiness score is clamped to 0..100', () {
    expect(
      AdaptiveLoopEngine.computeReadinessScore(
        currentScore: 2.0,
        completedTasks: 0,
        totalTasks: 5,
        weakTopicsCount: 3,
        latestQuizScore: 0.0,
      ),
      0.0,
    );
    expect(
      AdaptiveLoopEngine.computeReadinessScore(
        currentScore: 99.0,
        completedTasks: 5,
        totalTasks: 5,
        weakTopicsCount: 0,
        latestQuizScore: 100.0,
      ),
      100.0,
    );
  });
}
