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
      appBar: AppBar(
        title: const Text('Regain AI'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: StatusBadge(
                label: '${profileAsync.value?.dailyStudyMinutes ?? 60}m/day',
              ),
            ),
          ),
        ],
      ),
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
                'Hi, ${profile.name.isNotEmpty ? profile.name : 'Student'}',
                style: AppTextStyles.display,
              ),
              const SizedBox(height: 4),
              Text(
                profile.targetRole,
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Readiness Hero Card
              AppCard(
                onTap: () => context.go(AppRoutes.career),
                child: progress == null
                    ? Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.accentSubtle,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            child: const Icon(
                              Icons.upload_file_rounded,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Analyze Your Résumé',
                                  style: AppTextStyles.title,
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Upload a PDF in Career to compute your skill gaps & readiness.',
                                  style: AppTextStyles.bodyMuted,
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textMuted,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          ScoreRing(score: progress.readinessScore, size: 72),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Readiness Score',
                                  style: AppTextStyles.title,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${progress.missingSkills.length} skill gaps • '
                                  '${progress.weakTopics.length} weak topics',
                                  style: AppTextStyles.bodyMuted,
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  SkillGapAnalysis.defaultDisclaimer,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textMuted,
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Unified 3-metric bar (real data only)
              AppCard(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.md,
                  horizontal: AppSpacing.sm,
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      _MetricCell(
                        label: 'FOCUS',
                        value: '${totalFocusMins}m',
                      ),
                      const VerticalDivider(),
                      _MetricCell(
                        label: 'TASKS',
                        value: plan == null
                            ? '0/0'
                            : '${plan.completedCount}/${plan.tasks.length}',
                      ),
                      const VerticalDivider(),
                      _MetricCell(
                        label: 'QUIZZES',
                        value:
                            '${progress?.quizzesPassed ?? 0}/${progress?.quizzesTaken ?? 0}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              if (progress != null && progress.weakTopics.isNotEmpty) ...[
                const SectionHeader(title: 'Needs Attention'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  borderColor: AppColors.warning.withValues(alpha: 0.4),
                  child: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: progress.weakTopics
                        .map(
                          (t) => StatusBadge(
                            label: t,
                            color: AppColors.warning,
                            icon: Icons.warning_amber_rounded,
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              const SectionHeader(title: 'Up Next'),
              const SizedBox(height: AppSpacing.xs),
              if (plan == null)
                AppCard(
                  onTap: () => context.go(AppRoutes.planner),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.accentSubtle,
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: const Icon(
                          Icons.route_rounded,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Generate Your Roadmap',
                              style: AppTextStyles.title,
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Build a 30, 60, or 90-day AI study plan in Planner.',
                              style: AppTextStyles.bodyMuted,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                )
              else if (nextTask != null)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(
                            label: 'Day ${nextTask.dayNumber}',
                            color: AppColors.info,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              nextTask.topic,
                              style: AppTextStyles.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${nextTask.estimatedMinutes}m',
                            style: AppTextStyles.label,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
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
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: const Text('Focus'),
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

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTextStyles.headline),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.label),
        ],
      ),
    );
  }
}
