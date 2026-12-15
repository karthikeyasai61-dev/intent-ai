import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(studentProfileProvider);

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
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(
                'Welcome, ${profile.name.isNotEmpty ? profile.name : 'Student'}',
                style: AppTextStyles.headline,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Target: ${profile.targetRole}',
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: AppSpacing.md),
              const AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Getting Started', style: AppTextStyles.title),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      'Upload your PDF résumé in the Career tab to compute your skill gaps and readiness score.',
                      style: AppTextStyles.bodyMuted,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
