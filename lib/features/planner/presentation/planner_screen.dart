import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regain_ai/core/router/app_router.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';
import 'package:regain_ai/features/focus/presentation/focus_controller.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:regain_ai/features/planner/presentation/planner_controller.dart';
import 'package:regain_ai/features/planner/presentation/quiz_screen.dart';

enum _TaskFilter { all, pending, remedial }

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  int _selectedDuration = 60;
  _TaskFilter _filter = _TaskFilter.all;

  Future<void> _generate() async {
    final ok = await ref
        .read(plannerControllerProvider.notifier)
        .generatePlan(_selectedDuration);
    if (mounted && ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$_selectedDuration-day study roadmap generated.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(activeStudyPlanProvider);
    final progress = ref.watch(careerProgressProvider).value;
    final actionState = ref.watch(plannerControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Planner'),
        actions: [
          if (planAsync.value != null)
            TextButton.icon(
              onPressed: actionState.isLoading ? null : _generate,
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: const Text('Regenerate'),
            ),
        ],
      ),
      body: Stack(
        children: [
          planAsync.when(
            loading: () =>
                const AppLoadingView(message: 'Loading study roadmap...'),
            error: (e, _) => AppErrorView(
              message: e.toString(),
              onRetry: () => ref.invalidate(activeStudyPlanProvider),
            ),
            data: (plan) {
              if (plan == null) {
                return _EmptyPlannerView(
                  selectedDuration: _selectedDuration,
                  hasResumeAnalysis: progress != null,
                  onSelectDuration: (d) =>
                      setState(() => _selectedDuration = d),
                  onGenerate: actionState.isLoading ? null : _generate,
                  errorText:
                      actionState.hasError ? actionState.error.toString() : null,
                );
              }

              final filteredTasks = switch (_filter) {
                _TaskFilter.all => plan.tasks,
                _TaskFilter.pending =>
                  plan.tasks.where((t) => !t.isCompleted).toList(),
                _TaskFilter.remedial =>
                  plan.tasks.where((t) => t.isRemedial).toList(),
              };

              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  if (actionState.hasError) ...[
                    AppCard(
                      borderColor: AppColors.error.withValues(alpha: 0.5),
                      backgroundColor: AppColors.error.withValues(alpha: 0.08),
                      child: Text(
                        actionState.error.toString(),
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${plan.durationDays}-Day Roadmap',
                              style: AppTextStyles.title,
                            ),
                            StatusBadge(
                              label:
                                  '${plan.completedCount}/${plan.tasks.length} done',
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(plan.summary, style: AppTextStyles.bodyMuted),
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          child: LinearProgressIndicator(
                            value: plan.tasks.isEmpty
                                ? 0
                                : plan.completedCount / plan.tasks.length,
                            minHeight: 6,
                            backgroundColor: AppColors.surfaceElevated,
                          ),
                        ),
                        if (plan.remedialCount > 0) ...[
                          const SizedBox(height: AppSpacing.sm),
                          StatusBadge(
                            label: '${plan.remedialCount} remedial task(s) added',
                            color: AppColors.warning,
                            icon: Icons.warning_amber_rounded,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: Text('All (${plan.tasks.length})'),
                          selected: _filter == _TaskFilter.all,
                          onSelected: (_) =>
                              setState(() => _filter = _TaskFilter.all),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        ChoiceChip(
                          label: const Text('Pending'),
                          selected: _filter == _TaskFilter.pending,
                          onSelected: (_) =>
                              setState(() => _filter = _TaskFilter.pending),
                        ),
                        if (plan.remedialCount > 0) ...[
                          const SizedBox(width: AppSpacing.xs),
                          ChoiceChip(
                            label: Text('Remedial (${plan.remedialCount})'),
                            selected: _filter == _TaskFilter.remedial,
                            onSelected: (_) =>
                                setState(() => _filter = _TaskFilter.remedial),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...filteredTasks.map(
                    (task) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _TaskCard(
                        task: task,
                        onToggle: () => ref
                            .read(plannerControllerProvider.notifier)
                            .toggleTask(plan, task.id),
                        onStartFocus: () {
                          ref
                              .read(focusControllerProvider.notifier)
                              .bindTask(task);
                          context.go(AppRoutes.focus);
                        },
                        onTakeQuiz: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => QuizScreen(
                                topic: task.topic,
                                sourceTaskId: task.id,
                                targetDayNumber: task.dayNumber,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              );
            },
          ),
          if (actionState.isLoading)
            Container(
              color: AppColors.background.withValues(alpha: 0.85),
              child: AppLoadingView(
                message: 'Generating $_selectedDuration-day AI roadmap...',
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyPlannerView extends StatelessWidget {
  const _EmptyPlannerView({
    required this.selectedDuration,
    required this.hasResumeAnalysis,
    required this.onSelectDuration,
    required this.onGenerate,
    this.errorText,
  });

  final int selectedDuration;
  final bool hasResumeAnalysis;
  final ValueChanged<int> onSelectDuration;
  final VoidCallback? onGenerate;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Generate AI Study Roadmap',
              style: AppTextStyles.headline,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              hasResumeAnalysis
                  ? 'Built directly from your skill gaps and daily study budget.'
                  : 'Tip: Upload your résumé in Career first for skill-gap targeted tasks, or generate a role-based plan now.',
              style: AppTextStyles.bodyMuted,
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text('DURATION', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 30, label: Text('30 Days')),
                ButtonSegment(value: 60, label: Text('60 Days')),
                ButtonSegment(value: 90, label: Text('90 Days')),
              ],
              selected: {selectedDuration},
              onSelectionChanged: (s) => onSelectDuration(s.first),
            ),
            if (errorText != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                errorText!,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onGenerate,
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text('Generate $selectedDuration-Day Roadmap'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onStartFocus,
    required this.onTakeQuiz,
  });

  final StudyTask task;
  final VoidCallback onToggle;
  final VoidCallback onStartFocus;
  final VoidCallback onTakeQuiz;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      borderColor: task.isRemedial
          ? AppColors.warning.withValues(alpha: 0.45)
          : AppColors.borderSubtle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: Checkbox(
                  value: task.isCompleted,
                  onChanged: (_) => onToggle(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'DAY ${task.dayNumber} • ${task.topic.toUpperCase()}',
                          style: AppTextStyles.label,
                        ),
                        const Spacer(),
                        if (task.isRemedial)
                          const StatusBadge(
                            label: 'Remedial',
                            color: AppColors.warning,
                          )
                        else if (task.quizPassed == false)
                          const StatusBadge(
                            label: 'Review',
                            color: AppColors.error,
                          )
                        else if (task.quizPassed == true)
                          const StatusBadge(
                            label: 'Passed',
                            color: AppColors.success,
                          )
                        else
                          Text(
                            '${task.estimatedMinutes}m',
                            style: AppTextStyles.label,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      task.title,
                      style: AppTextStyles.title.copyWith(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      task.description,
                      style: AppTextStyles.bodyMuted,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const SizedBox(width: 36),
              Expanded(
                child: Text(
                  task.resourceTitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: onStartFocus,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Focus'),
              ),
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: onTakeQuiz,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.quiz_outlined, size: 15),
                label: const Text('Quiz'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
