import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/focus/domain/focus_session.dart';
import 'package:regain_ai/features/focus/presentation/app_limits_controller.dart';
import 'package:regain_ai/features/focus/presentation/app_limits_screen.dart';
import 'package:regain_ai/features/focus/presentation/focus_controller.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:regain_ai/features/planner/presentation/planner_controller.dart';
import 'package:regain_ai/features/planner/presentation/quiz_screen.dart';

class FocusScreen extends ConsumerWidget {
  const FocusScreen({super.key});

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _pickCustomMinutes(
    BuildContext context,
    WidgetRef ref,
    int currentMinutes,
  ) async {
    var selected = currentMinutes;
    final confirmed = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Custom Focus Duration'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$selected minutes', style: AppTextStyles.headline),
              const SizedBox(height: AppSpacing.md),
              Slider(
                min: 1,
                max: 120,
                divisions: 119,
                value: selected.toDouble(),
                onChanged: (v) => setState(() => selected = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Set'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != null) {
      ref
          .read(focusControllerProvider.notifier)
          .selectMode(FocusMode.custom, customMinutes: confirmed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(focusControllerProvider);
    final controller = ref.read(focusControllerProvider.notifier);
    final sessionsAsync = ref.watch(focusSessionsProvider);
    final plan = ref.watch(activeStudyPlanProvider).value;
    final limitsState = ref.watch(appLimitsControllerProvider);

    final phaseLabel = switch (timer.phase) {
      FocusTimerPhase.idle => 'READY',
      FocusTimerPhase.running => 'FOCUSING',
      FocusTimerPhase.paused => 'PAUSED',
      FocusTimerPhase.complete => 'COMPLETE',
    };

    final ringColor = switch (timer.phase) {
      FocusTimerPhase.idle => AppColors.textMuted,
      FocusTimerPhase.running => AppColors.accent,
      FocusTimerPhase.paused => AppColors.warning,
      FocusTimerPhase.complete => AppColors.success,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AppLimitsScreen(),
              ),
            ),
            icon: const Icon(Icons.shield_outlined, size: 18),
            label: Text(
              limitsState.activeRulesCount > 0
                  ? 'Shield (${limitsState.activeRulesCount})'
                  : 'App Limits',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Linked Task Pill
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: timer.linkedTask != null
                        ? AppColors.accent
                        : AppColors.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('LINKED TASK', style: AppTextStyles.label),
                      const SizedBox(height: 2),
                      Text(
                        timer.linkedTask?.title ?? 'Free Focus (no task linked)',
                        style: AppTextStyles.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (plan != null &&
                    plan.tasks.isNotEmpty &&
                    timer.phase == FocusTimerPhase.idle)
                  PopupMenuButton<StudyTask?>(
                    tooltip: 'Select planner task',
                    icon: const Icon(
                      Icons.unfold_more_rounded,
                      color: AppColors.textSecondary,
                    ),
                    onSelected: controller.bindTask,
                    itemBuilder: (_) => [
                      const PopupMenuItem<StudyTask?>(
                        value: null,
                        child: Text('Free Focus (no task)'),
                      ),
                      ...plan.tasks.take(10).map(
                            (t) => PopupMenuItem<StudyTask?>(
                              value: t,
                              child: Text(
                                'Day ${t.dayNumber}: ${t.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Mode Selector
          SegmentedButton<FocusMode>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment<FocusMode>(
                value: FocusMode.pomodoro,
                label: Text('25m'),
                icon: Icon(Icons.bolt_rounded, size: 16),
              ),
              const ButtonSegment<FocusMode>(
                value: FocusMode.deepWork,
                label: Text('50m'),
                icon: Icon(Icons.psychology_outlined, size: 16),
              ),
              ButtonSegment<FocusMode>(
                value: FocusMode.custom,
                label: Text(
                  timer.mode == FocusMode.custom
                      ? '${timer.plannedMinutes}m'
                      : 'Custom',
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
              ),
            ],
            selected: {timer.mode},
            onSelectionChanged: timer.phase == FocusTimerPhase.idle
                ? (selected) {
                    final mode = selected.first;
                    if (mode == FocusMode.custom) {
                      _pickCustomMinutes(
                        context,
                        ref,
                        timer.plannedMinutes,
                      );
                    } else {
                      controller.selectMode(mode);
                    }
                  }
                : null,
          ),
          const SizedBox(height: AppSpacing.xl),

          // Responsive Dial Progress Ring with subtle tick marks
          LayoutBuilder(
            builder: (context, constraints) {
              final ringSize =
                  (constraints.maxWidth * 0.68).clamp(210.0, 264.0);
              final targetProgress = timer.phase == FocusTimerPhase.complete
                  ? 1.0
                  : timer.progress;
              return Center(
                child: SizedBox(
                  width: ringSize,
                  height: ringSize,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: targetProgress),
                    duration: const Duration(milliseconds: 220),
                    builder: (context, animatedProgress, child) {
                      return CustomPaint(
                        painter: _FocusRingPainter(
                          progress: animatedProgress,
                          activeColor: ringColor,
                          isActive: timer.phase == FocusTimerPhase.running,
                        ),
                        child: child,
                      );
                    },
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(label: phaseLabel, color: ringColor),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _formatClock(timer.remainingSeconds),
                            style: AppTextStyles.timer,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            '${timer.plannedMinutes} min session',
                            style: AppTextStyles.bodyMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),

          if (timer.errorMessage != null) ...[
            AppCard(
              borderColor: AppColors.error.withValues(alpha: 0.5),
              child: Text(
                timer.errorMessage!,
                style: const TextStyle(color: AppColors.error),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // Controls
          if (timer.phase == FocusTimerPhase.idle)
            FilledButton.icon(
              onPressed: controller.start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Start Focus'),
            )
          else if (timer.phase == FocusTimerPhase.running)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: controller.pause,
                    icon: const Icon(Icons.pause_rounded),
                    label: const Text('Pause'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: controller.completeNow,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Complete'),
                  ),
                ),
              ],
            )
          else if (timer.phase == FocusTimerPhase.paused)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: controller.start,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Resume'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: controller.endEarly,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('End'),
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (timer.linkedTask != null) ...[
                  FilledButton.icon(
                    onPressed: () {
                      final task = timer.linkedTask!;
                      controller.reset();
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
                    icon: const Icon(Icons.quiz_rounded),
                    label: Text('Take Quiz: ${timer.linkedTask!.topic}'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                OutlinedButton.icon(
                  onPressed: controller.reset,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('New Session'),
                ),
              ],
            ),

          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'History & Analytics'),
          const SizedBox(height: AppSpacing.xs),

          sessionsAsync.when(
            loading: () => const AppLoadingView(message: 'Loading history...'),
            error: (e, _) => AppErrorView(
              message: e.toString(),
              onRetry: () => ref.invalidate(focusSessionsProvider),
            ),
            data: (sessions) {
              if (sessions.isEmpty) {
                return const AppCard(
                  child: Text(
                    'No focus sessions recorded yet. Complete a session to track your deep-work minutes.',
                    style: AppTextStyles.bodyMuted,
                  ),
                );
              }
              final totalMins = sessions.fold<int>(
                0,
                (sum, s) => sum + s.actualMinutes,
              );
              return Column(
                children: [
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                      horizontal: AppSpacing.sm,
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$totalMins m',
                                  style: AppTextStyles.headline,
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'TOTAL FOCUS',
                                  style: AppTextStyles.label,
                                ),
                              ],
                            ),
                          ),
                          const VerticalDivider(),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${sessions.length}',
                                  style: AppTextStyles.headline,
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'SESSIONS',
                                  style: AppTextStyles.label,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0;
                            i < math.min(sessions.length, 8);
                            i++) ...[
                          if (i > 0) const Divider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm + 2,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  sessions[i].status ==
                                          FocusSessionStatus.completed
                                      ? Icons.check_circle_rounded
                                      : Icons.timelapse_rounded,
                                  color: sessions[i].status ==
                                          FocusSessionStatus.completed
                                      ? AppColors.success
                                      : AppColors.warning,
                                  size: 18,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sessions[i].taskTitle ?? 'Free Focus',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        DateFormat('MMM d • h:mm a')
                                            .format(sessions[i].completedAt),
                                        style: AppTextStyles.bodyMuted,
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge(
                                  label: '${sessions[i].actualMinutes}m',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  _FocusRingPainter({
    required this.progress,
    required this.activeColor,
    required this.isActive,
  });

  final double progress;
  final Color activeColor;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 14;
    const strokeWidth = 10.0;

    // Subtle 60-tick dial ring outside the main track
    final tickPaint = Paint()
      ..color = AppColors.borderSubtle
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 60; i++) {
      final angle = (i / 60) * 2 * math.pi - math.pi / 2;
      final isMajor = i % 5 == 0;
      final inner = radius + 8;
      final outer = radius + (isMajor ? 14 : 11);
      canvas.drawLine(
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Offset(
          center.dx + outer * math.cos(angle),
          center.dy + outer * math.sin(angle),
        ),
        tickPaint,
      );
    }

    // Track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.surfaceElevated
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    // Active progress arc
    if (progress > 0 || isActive) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * (progress > 0 ? progress : 0.015),
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.isActive != isActive;
  }
}
