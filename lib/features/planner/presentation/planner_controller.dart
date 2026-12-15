import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';
import 'package:regain_ai/features/planner/data/planner_repository.dart';
import 'package:regain_ai/features/planner/domain/study_plan.dart';

final plannerRepositoryProvider = Provider<PlannerRepository>((ref) {
  return PlannerRepository();
});

final activeStudyPlanProvider = StreamProvider<StudyPlan?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(plannerRepositoryProvider).watchActivePlan(user.uid);
});

class PlannerController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> generatePlan(int durationDays) async {
    final profile = ref.read(studentProfileProvider).value;
    if (profile == null) {
      state = AsyncValue.error('Student profile not found.', StackTrace.current);
      return false;
    }
    final progress = ref.read(careerProgressProvider).value;

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await ref.read(plannerRepositoryProvider).generateStudyPlan(
            profile: profile,
            progress: progress,
            durationDays: durationDays,
          );
    });
    return !state.hasError;
  }

  Future<void> toggleTask(StudyPlan plan, String taskId) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final progress = ref.read(careerProgressProvider).value;

    await ref.read(plannerRepositoryProvider).toggleTaskCompletion(
          uid: user.uid,
          plan: plan,
          taskId: taskId,
          progress: progress,
        );
  }
}

final plannerControllerProvider =
    NotifierProvider<PlannerController, AsyncValue<void>>(
  PlannerController.new,
);
