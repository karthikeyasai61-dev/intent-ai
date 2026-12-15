import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regain_ai/core/router/app_router.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';
import 'package:regain_ai/features/focus/presentation/focus_controller.dart';
import 'package:regain_ai/features/planner/presentation/planner_controller.dart';
import 'package:regain_ai/features/planner/presentation/quiz_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(studentProfileProvider);
    final progressAsync = ref.watch(careerProgressProvider);
    final planAsync = ref.watch(activeStudyPlanProvider);
    final sessionsAsync = ref.watch(focusSessionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Regain AI')),
      body: profileAsync.when(
        loading: () => const AppLoadingView(message: 'Loading dashboard...'),
        error: (e, _) => AppErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(studentProfileProvider),
        ),
        data: (profile) {
          if (profile == null) {
            return const AppEmptyView(
              icon: Icons.person_outline_rounded,
              title: 'Profile not found',
              subtitle: 'Please complete your student profile.',
            );
          }

          final progress = progressAsync.value;
          final plan = planAsync.value;
          final sessions = sessionsAsync.value ?? const [];
          final totalFocusMins = progress?.totalFocusMinutes ??
              sessions.fold<int>(0, (sum, s) => sum + s.actualMinutes);

          final nextTask = plan?.tasks
              .where((t) => !t.isCompleted)
              .cast<dynamic>()
              .firstOrNull;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(
                'Welcome, ${profile.name.isNotEmpty ? profile.name : 'Student'}',
                style: AppTextStyles.headline,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Target: ${profile.targetRole} • ${profile.dailyStudyMinutes} min/day',
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: AppSpacing.md),

              // Readiness Score Card
              AppCard(
                onTap: () => context.go(AppRoutes.career),
                child: progress == null
                    ? Row(
                        children: [
                          const Icon(
                            Icons.upload_file_rounded,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Analyze Your Résumé',
                                  style: AppTextStyles.title,
                                ),
                                Text(
                                  'Upload a PDF in Career to calculate your readiness score.',
                                  style: AppTextStyles.bodyMuted,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Readiness Score',
                                style: AppTextStyles.title,
                              ),
                              StatusBadge(
                                label: '${progress.readinessScore.round()} / 100',
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            child: LinearProgressIndicator(
                              value:
                                  (progress.readinessScore / 100).clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: AppColors.surfaceElevated,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          const Text(
                            SkillGapAnalysis.defaultDisclaimer,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Real Stats Row
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Focus', style: AppTextStyles.label),
                          const SizedBox(height: 4),
                          Text('$totalFocusMins m', style: AppTextStyles.title),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Tasks', style: AppTextStyles.label),
                          const SizedBox(height: 4),
                          Text(
                            plan == null
                                ? '0/0'
                                : '${plan.completedCount}/${plan.tasks.length}',
                            style: AppTextStyles.title,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Quizzes', style: AppTextStyles.label),
                          const SizedBox(height: 4),
                          Text(
                            '${progress?.quizzesPassed ?? 0}/${progress?.quizzesTaken ?? 0}',
                            style: AppTextStyles.title,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Weak topics alert
              if (progress != null && progress.weakTopics.isNotEmpty) ...[
                AppCard(
                  borderColor: AppColors.warning.withValues(alpha: 0.5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.warning,
                            size: 20,
                          ),
                          SizedBox(width: AppSpacing.xs),
                          Text('Weak Topics Flagged', style: AppTextStyles.title),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: progress.weakTopics
                            .map(
                              (t) => StatusBadge(
                                label: t,
                                color: AppColors.warning,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Next Task Card
              if (plan == null)
                AppCard(
                  onTap: () => context.go(AppRoutes.planner),
                  child: const Row(
                    children: [
                      Icon(Icons.route_rounded, color: AppColors.accent),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Generate Your Roadmap',
                              style: AppTextStyles.title,
                            ),
                            Text(
                              'Create a 30, 60, or 90-day AI study plan in Planner.',
                              style: AppTextStyles.bodyMuted,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                )
              else if (nextTask != null)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Next Task", style: AppTextStyles.label),
                          StatusBadge(label: 'Day ${nextTask.dayNumber}'),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(nextTask.title, style: AppTextStyles.title),
                      const SizedBox(height: 4),
                      Text(nextTask.description, style: AppTextStyles.bodyMuted),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                ref
                                    .read(focusControllerProvider.notifier)
                                    .bindTask(nextTask);
                                context.go(AppRoutes.focus);
                              },
                              icon: const Icon(Icons.timer_outlined, size: 18),
                              label: const Text('Start Focus'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => QuizScreen(
                                      topic: nextTask.topic,
                                      sourceTaskId: nextTask.id,
                                      targetDayNumber: nextTask.dayNumber,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.quiz_outlined, size: 18),
                              label: const Text('Quiz'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                const AppCard(
                  child: Text(
                    'All tasks in your current roadmap are completed!',
                    style: AppTextStyles.title,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
