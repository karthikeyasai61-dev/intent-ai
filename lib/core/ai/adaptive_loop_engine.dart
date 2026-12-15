import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';

/// Deterministic adaptive-loop calculations for readiness score and roadmap updates.
/// Kept pure so it can be thoroughly unit-tested without Firebase mocks.
abstract final class AdaptiveLoopEngine {
  static const double quizPassThreshold = 60.0;

  /// Recomputes readiness score in `[0, 100]` from current progress and quiz outcome.
  static double computeReadinessScore({
    required double currentScore,
    required int completedTasks,
    required int totalTasks,
    required int weakTopicsCount,
    double? latestQuizScore,
  }) {
    var score = currentScore;

    if (latestQuizScore != null) {
      if (latestQuizScore < quizPassThreshold) {
        score -= 5.0;
      } else if (latestQuizScore >= 80.0) {
        score += 5.0;
      } else {
        score += 3.0;
      }
    }

    if (totalTasks > 0) {
      final completionRatio = (completedTasks / totalTasks).clamp(0.0, 1.0);
      // Gentle upward nudge when completing tasks, bounded so it doesn't inflate artificially.
      score += completionRatio * 2.0;
    }

    if (weakTopicsCount > 0 && latestQuizScore != null && latestQuizScore < quizPassThreshold) {
      score -= 1.5;
    }

    return double.parse(score.clamp(0.0, 100.0).toStringAsFixed(1));
  }

  /// Applies a quiz result to [plan] and [progress], flagging weak topics and
  /// inserting [remedialTasks] right after [sourceTaskId] (or at the front) when failed.
  static ({StudyPlan updatedPlan, CareerProgress updatedProgress}) applyQuizOutcome({
    required StudyPlan plan,
    required CareerProgress progress,
    required String topic,
    required double scorePercentage,
    required List<StudyTask> remedialTasks,
    String? sourceTaskId,
  }) {
    final passed = scorePercentage >= quizPassThreshold;
    final normalizedTopic = topic.trim();

    final weakTopics = List<String>.from(progress.weakTopics);
    final masteredTopics = List<String>.from(progress.masteredTopics);

    if (passed) {
      weakTopics.removeWhere(
        (t) => t.toLowerCase() == normalizedTopic.toLowerCase(),
      );
      if (!masteredTopics.any(
        (t) => t.toLowerCase() == normalizedTopic.toLowerCase(),
      )) {
        masteredTopics.add(normalizedTopic);
      }
    } else {
      masteredTopics.removeWhere(
        (t) => t.toLowerCase() == normalizedTopic.toLowerCase(),
      );
      if (!weakTopics.any(
        (t) => t.toLowerCase() == normalizedTopic.toLowerCase(),
      )) {
        weakTopics.add(normalizedTopic);
      }
    }

    var updatedTasks = plan.tasks.map((t) {
      if (sourceTaskId != null && t.id == sourceTaskId) {
        return t.copyWith(quizPassed: passed);
      }
      if (t.topic.toLowerCase() == normalizedTopic.toLowerCase() &&
          t.quizPassed == null) {
        return t.copyWith(quizPassed: passed);
      }
      return t;
    }).toList();

    if (!passed && remedialTasks.isNotEmpty) {
      final insertIdx = sourceTaskId != null
          ? updatedTasks.indexWhere((t) => t.id == sourceTaskId)
          : -1;
      if (insertIdx >= 0) {
        updatedTasks.insertAll(insertIdx + 1, remedialTasks);
      } else {
        updatedTasks = [...remedialTasks, ...updatedTasks];
      }
    }

    final completedCount = updatedTasks.where((t) => t.isCompleted).length;
    final newScore = computeReadinessScore(
      currentScore: progress.readinessScore,
      completedTasks: completedCount,
      totalTasks: updatedTasks.length,
      weakTopicsCount: weakTopics.length,
      latestQuizScore: scorePercentage,
    );

    final updatedPlan = plan.copyWith(tasks: updatedTasks);
    final updatedProgress = progress.copyWith(
      readinessScore: newScore,
      weakTopics: weakTopics,
      masteredTopics: masteredTopics,
      completedTasksCount: completedCount,
      totalTasksCount: updatedTasks.length,
      quizzesTaken: progress.quizzesTaken + 1,
      quizzesPassed: progress.quizzesPassed + (passed ? 1 : 0),
    );

    return (updatedPlan: updatedPlan, updatedProgress: updatedProgress);
  }
}
