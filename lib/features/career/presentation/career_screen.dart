import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regain_ai/core/router/app_router.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/career/domain/resume_analysis.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';

class CareerScreen extends ConsumerWidget {
  const CareerScreen({super.key});

  Future<void> _pickAndUploadPdf(BuildContext context, WidgetRef ref) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (files.isEmpty) return;

    final picked = files.first;
    if (picked.path == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read selected PDF path.')),
        );
      }
      return;
    }
    final bytes = await File(picked.path!).readAsBytes();

    final ok = await ref.read(careerControllerProvider.notifier).uploadAndAnalyzeResume(
          fileName: picked.name,
          fileBytes: bytes,
        );
    if (context.mounted && ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Résumé analyzed and skill gaps updated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(careerProgressProvider);
    final resumeAsync = ref.watch(latestResumeProvider);
    final actionState = ref.watch(careerControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Career'),
        actions: [
          TextButton.icon(
            onPressed: actionState.isLoading
                ? null
                : () => _pickAndUploadPdf(context, ref),
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: const Text('Upload PDF'),
          ),
        ],
      ),
      body: Stack(
        children: [
          progressAsync.when(
            loading: () =>
                const AppLoadingView(message: 'Loading career analysis...'),
            error: (e, _) => AppErrorView(
              message: e.toString(),
              onRetry: () {
                ref.invalidate(careerProgressProvider);
                ref.invalidate(latestResumeProvider);
              },
            ),
            data: (progress) {
              final resume = resumeAsync.value;
              if (progress == null && resume == null) {
                return AppEmptyView(
                  icon: Icons.description_outlined,
                  title: 'Upload Your Résumé',
                  subtitle:
                      'Upload a PDF résumé to extract skills, spot skill gaps for your target role, and get an AI readiness estimate.',
                  actionLabel: 'Select PDF Résumé',
                  onAction: actionState.isLoading
                      ? null
                      : () => _pickAndUploadPdf(context, ref),
                );
              }

              return _CareerContent(
                progress: progress,
                resume: resume,
                actionState: actionState,
                onUploadNew: () => _pickAndUploadPdf(context, ref),
              );
            },
          ),
          if (actionState.isLoading)
            Container(
              color: AppColors.background.withValues(alpha: 0.85),
              child: const AppLoadingView(
                message: 'Extracting PDF & analyzing skill gaps...',
              ),
            ),
        ],
      ),
    );
  }
}

class _CareerContent extends StatelessWidget {
  const _CareerContent({
    required this.progress,
    required this.resume,
    required this.actionState,
    required this.onUploadNew,
  });

  final CareerProgress? progress;
  final ResumeAnalysis? resume;
  final AsyncValue<void> actionState;
  final VoidCallback onUploadNew;

  @override
  Widget build(BuildContext context) {
    final score = progress?.readinessScore ?? resume?.readinessScore ?? 0;
    final matched = progress?.matchedSkills ?? const <String>[];
    final missing = progress?.missingSkills ?? const <MissingSkill>[];
    final extracted = resume?.extractedSkills ?? const <String>[];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (actionState.hasError) ...[
          AppCard(
            borderColor: AppColors.error.withValues(alpha: 0.5),
            backgroundColor: AppColors.error.withValues(alpha: 0.08),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    actionState.error.toString(),
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
              ],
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
                  const Text('Readiness Score', style: AppTextStyles.title),
                  StatusBadge(
                    label: '${score.round()} / 100',
                    color: score >= 70
                        ? AppColors.success
                        : score >= 45
                            ? AppColors.warning
                            : AppColors.error,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: LinearProgressIndicator(
                  value: (score / 100).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceElevated,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                SkillGapAnalysis.defaultDisclaimer,
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              if (resume != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'File: ${resume!.fileName}',
                  style: AppTextStyles.bodyMuted,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.go(AppRoutes.planner),
                      icon: const Icon(Icons.route_rounded, size: 18),
                      label: const Text('Build Roadmap'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: actionState.isLoading ? null : onUploadNew,
                    child: const Text('Re-upload'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (extracted.isNotEmpty) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Extracted Skills', style: AppTextStyles.title),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: extracted
                      .map(
                        (s) => Chip(
                          label: Text(s),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
                if (matched.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Matched for Target Role',
                    style: AppTextStyles.label,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: matched
                        .map(
                          (s) => StatusBadge(
                            label: s,
                            color: AppColors.success,
                            icon: Icons.check_rounded,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (missing.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Skill Gaps', style: AppTextStyles.title),
                const SizedBox(height: AppSpacing.sm),
                ...missing.map(
                  (gap) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  gap.skill,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                label: gap.priority.name.toUpperCase(),
                                color: gap.priority == SkillGapPriority.high
                                    ? AppColors.error
                                    : gap.priority == SkillGapPriority.medium
                                        ? AppColors.warning
                                        : AppColors.info,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(gap.reason, style: AppTextStyles.bodyMuted),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}
