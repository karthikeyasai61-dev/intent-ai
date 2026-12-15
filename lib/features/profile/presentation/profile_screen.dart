import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/auth/presentation/onboarding_screen.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(studentProfileProvider);
    final progress = ref.watch(careerProgressProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const OnboardingScreen(isEditing: true),
              ),
            ),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const AppLoadingView(message: 'Loading profile...'),
        error: (e, _) => AppErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(studentProfileProvider),
        ),
        data: (profile) {
          if (profile == null) {
            return const AppEmptyView(
              icon: Icons.person_outline_rounded,
              title: 'No Profile',
              subtitle: 'Sign in to view your student profile.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.name, style: AppTextStyles.headline),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(profile.email, style: AppTextStyles.bodyMuted),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '${profile.college} • ${profile.branch} (${profile.year})',
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Target Role: ${profile.targetRole}',
                      style: AppTextStyles.bodyMuted,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Daily Study Target: ${profile.dailyStudyMinutes} min/day',
                      style: AppTextStyles.bodyMuted,
                    ),
                    if (profile.existingSkills.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const Text('Reported Skills', style: AppTextStyles.label),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: profile.existingSkills
                            .map((s) => Chip(label: Text(s)))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              if (progress != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Career Progress', style: AppTextStyles.title),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Readiness Score: ${progress.readinessScore.round()} / 100',
                        style: AppTextStyles.body,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Focus Logged: ${progress.totalFocusMinutes} min • '
                        'Tasks: ${progress.completedTasksCount}/${progress.totalTasksCount}',
                        style: AppTextStyles.bodyMuted,
                      ),
                      if (progress.masteredTopics.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        const Text('Mastered Topics', style: AppTextStyles.label),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: progress.masteredTopics
                              .map(
                                (t) => StatusBadge(
                                  label: t,
                                  color: AppColors.success,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign Out'),
              ),
            ],
          );
        },
      ),
    );
  }
}
