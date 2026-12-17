import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';
import 'package:regain_ai/features/focus/data/focus_repository.dart';
import 'package:regain_ai/features/focus/domain/focus_session.dart';
import 'package:regain_ai/features/focus/presentation/app_limits_controller.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';
import 'package:regain_ai/features/planner/presentation/planner_controller.dart';

enum FocusTimerPhase { idle, running, paused, complete }

class FocusTimerState {
  const FocusTimerState({
    this.phase = FocusTimerPhase.idle,
    this.mode = FocusMode.pomodoro,
    this.plannedMinutes = 25,
    this.remainingSeconds = 25 * 60,
    this.linkedTask,
    this.startedAt,
    this.isSaving = false,
    this.errorMessage,
  });

  final FocusTimerPhase phase;
  final FocusMode mode;
  final int plannedMinutes;
  final int remainingSeconds;
  final StudyTask? linkedTask;
  final DateTime? startedAt;
  final bool isSaving;
  final String? errorMessage;

  int get totalSeconds => plannedMinutes * 60;

  double get progress {
    if (totalSeconds <= 0) return 0;
    return ((totalSeconds - remainingSeconds) / totalSeconds).clamp(0.0, 1.0);
  }

  FocusTimerState copyWith({
    FocusTimerPhase? phase,
    FocusMode? mode,
    int? plannedMinutes,
    int? remainingSeconds,
    StudyTask? linkedTask,
    bool clearTask = false,
    DateTime? startedAt,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FocusTimerState(
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      plannedMinutes: plannedMinutes ?? this.plannedMinutes,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      linkedTask: clearTask ? null : (linkedTask ?? this.linkedTask),
      startedAt: startedAt ?? this.startedAt,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final focusRepositoryProvider = Provider<FocusRepository>((ref) {
  return FocusRepository();
});

final focusSessionsProvider = StreamProvider<List<FocusSession>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(focusRepositoryProvider).watchSessions(user.uid);
});

class FocusController extends Notifier<FocusTimerState> {
  Timer? _ticker;

  @override
  FocusTimerState build() {
    ref.onDispose(() => _ticker?.cancel());
    return const FocusTimerState();
  }

  void bindTask(StudyTask? task) {
    if (state.phase == FocusTimerPhase.running ||
        state.phase == FocusTimerPhase.paused) {
      return;
    }
    state = state.copyWith(
      linkedTask: task,
      clearTask: task == null,
      clearError: true,
    );
  }

  void selectMode(FocusMode mode, {int? customMinutes}) {
    if (state.phase == FocusTimerPhase.running ||
        state.phase == FocusTimerPhase.paused) {
      return;
    }
    final mins = switch (mode) {
      FocusMode.pomodoro => 25,
      FocusMode.deepWork => 50,
      FocusMode.custom => (customMinutes ?? 15).clamp(1, 120),
    };
    state = state.copyWith(
      phase: FocusTimerPhase.idle,
      mode: mode,
      plannedMinutes: mins,
      remainingSeconds: mins * 60,
      clearError: true,
    );
  }

  void start() {
    if (state.phase == FocusTimerPhase.running) return;
    HapticFeedback.mediumImpact();
    _ticker?.cancel();
    state = state.copyWith(
      phase: FocusTimerPhase.running,
      startedAt: state.startedAt ?? DateTime.now(),
      clearError: true,
    );
    unawaited(
      ref.read(appLimitsControllerProvider.notifier).syncNativeConfig(
            focusActive: true,
          ),
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void pause() {
    if (state.phase != FocusTimerPhase.running) return;
    _ticker?.cancel();
    state = state.copyWith(phase: FocusTimerPhase.paused);
    unawaited(
      ref.read(appLimitsControllerProvider.notifier).syncNativeConfig(
            focusActive: false,
          ),
    );
  }

  void _onTick() {
    if (state.remainingSeconds <= 1) {
      _ticker?.cancel();
      HapticFeedback.heavyImpact();
      state = state.copyWith(
        phase: FocusTimerPhase.complete,
        remainingSeconds: 0,
      );
      unawaited(
        ref.read(appLimitsControllerProvider.notifier).syncNativeConfig(
              focusActive: false,
            ),
      );
      unawaited(
        _persistSession(
          status: FocusSessionStatus.completed,
          actualMinutes: state.plannedMinutes,
        ),
      );
    } else {
      state = state.copyWith(remainingSeconds: state.remainingSeconds - 1);
    }
  }

  Future<void> completeNow() async {
    _ticker?.cancel();
    HapticFeedback.heavyImpact();
    final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
    final actualMinutes = (elapsedSeconds / 60).ceil().clamp(1, state.plannedMinutes);
    state = state.copyWith(
      phase: FocusTimerPhase.complete,
      remainingSeconds: 0,
    );
    unawaited(
      ref.read(appLimitsControllerProvider.notifier).syncNativeConfig(
            focusActive: false,
          ),
    );
    await _persistSession(
      status: FocusSessionStatus.completed,
      actualMinutes: actualMinutes,
    );
  }

  Future<void> endEarly() async {
    _ticker?.cancel();
    final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
    final actualMinutes = (elapsedSeconds / 60).floor();
    if (actualMinutes >= 1) {
      await _persistSession(
        status: FocusSessionStatus.endedEarly,
        actualMinutes: actualMinutes,
      );
    }
    reset();
  }

  void reset() {
    _ticker?.cancel();
    state = FocusTimerState(
      phase: FocusTimerPhase.idle,
      mode: state.mode,
      plannedMinutes: state.plannedMinutes,
      remainingSeconds: state.plannedMinutes * 60,
      linkedTask: state.linkedTask,
    );
  }

  Future<void> _persistSession({
    required FocusSessionStatus status,
    required int actualMinutes,
  }) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final activePlan = ref.read(activeStudyPlanProvider).value;
    final progress = ref.read(careerProgressProvider).value;

    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref.read(focusRepositoryProvider).saveSession(
            uid: user.uid,
            mode: state.mode,
            plannedMinutes: state.plannedMinutes,
            actualMinutes: actualMinutes,
            status: status,
            startedAt: state.startedAt ?? DateTime.now(),
            completedAt: DateTime.now(),
            linkedTask: state.linkedTask,
            activePlan: activePlan,
            progress: progress,
          );
      state = state.copyWith(isSaving: false);
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Failed to save session: $e',
      );
    }
  }
}

final focusControllerProvider =
    NotifierProvider<FocusController, FocusTimerState>(FocusController.new);
