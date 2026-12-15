import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(studentProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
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
                  ],
                ),
              ),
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
