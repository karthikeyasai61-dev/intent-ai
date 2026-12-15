import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/career/data/career_repository.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/career/domain/resume_analysis.dart';

final careerRepositoryProvider = Provider<CareerRepository>((ref) {
  return CareerRepository();
});

final careerProgressProvider = StreamProvider<CareerProgress?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(careerRepositoryProvider).watchCareerProgress(user.uid);
});

final latestResumeProvider = StreamProvider<ResumeAnalysis?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(careerRepositoryProvider).watchLatestResume(user.uid);
});

class CareerController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> uploadAndAnalyzeResume({
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final profile = ref.read(studentProfileProvider).value;
    if (profile == null) {
      state = AsyncValue.error(
        'Student profile not loaded.',
        StackTrace.current,
      );
      return false;
    }

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await ref.read(careerRepositoryProvider).uploadAndAnalyzeResume(
            profile: profile,
            fileName: fileName,
            fileBytes: fileBytes,
          );
    });
    return !state.hasError;
  }
}

final careerControllerProvider =
    NotifierProvider<CareerController, AsyncValue<void>>(CareerController.new);
