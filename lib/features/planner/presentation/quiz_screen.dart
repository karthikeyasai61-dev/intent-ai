import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/career/domain/career_progress.dart';
import 'package:regain_ai/features/career/presentation/career_controller.dart';
import 'package:regain_ai/features/planner/data/quiz_repository.dart';
import 'package:regain_ai/features/planner/domain/quiz_models.dart';
import 'package:regain_ai/features/planner/presentation/planner_controller.dart';

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  return QuizRepository();
});

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.topic,
    required this.targetDayNumber,
    this.sourceTaskId,
  });

  final String topic;
  final int targetDayNumber;
  final String? sourceTaskId;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  GeneratedQuiz? _quiz;
  List<int?> _answers = List.filled(5, null);
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;
  QuizSubmissionResult? _result;

  @override
  void initState() {
    super.initState();
    _loadQuiz();
  }

  Future<void> _loadQuiz() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = ref.read(studentProfileProvider).value;
      final quiz = await ref.read(quizRepositoryProvider).generateQuiz(
            topic: widget.topic,
            targetRole: profile?.targetRole ?? 'Software Engineer',
          );
      if (mounted) {
        setState(() {
          _quiz = quiz;
          _answers = List.filled(quiz.questions.length, null);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_quiz == null || _answers.any((a) => a == null)) return;
    final user = ref.read(authStateProvider).value;
    final plan = ref.read(activeStudyPlanProvider).value;
    final profile = ref.read(studentProfileProvider).value;
    if (user == null || plan == null) return;

    final progress = ref.read(careerProgressProvider).value ??
        CareerProgress.initial(
          uid: user.uid,
          targetRole: profile?.targetRole ?? plan.targetRole,
        );

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final res = await ref.read(quizRepositoryProvider).submitQuiz(
            uid: user.uid,
            quiz: _quiz!,
            selectedAnswers: _answers.cast<int>(),
            plan: plan,
            progress: progress,
            targetDayNumber: widget.targetDayNumber,
            sourceTaskId: widget.sourceTaskId,
          );
      if (mounted) {
        setState(() {
          _result = res;
          _isSubmitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Quiz: ${widget.topic}')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const AppLoadingView(message: 'Generating 5-question AI quiz...');
    }
    if (_error != null && _quiz == null) {
      return AppErrorView(message: _error!, onRetry: _loadQuiz);
    }
    if (_result != null) {
      return _QuizResultView(
        result: _result!,
        onDone: () => Navigator.of(context).pop(),
      );
    }

    final quiz = _quiz!;
    final allAnswered = !_answers.any((a) => a == null);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (_error != null) ...[
              AppCard(
                borderColor: AppColors.error.withValues(alpha: 0.5),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            for (var qIdx = 0; qIdx < quiz.questions.length; qIdx++) ...[
              _QuestionCard(
                index: qIdx,
                question: quiz.questions[qIdx],
                selectedOption: _answers[qIdx],
                onSelect: (optIdx) => setState(() => _answers[qIdx] = optIdx),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            FilledButton(
              onPressed: (!allAnswered || _isSubmitting) ? null : _submit,
              child: const Text('Submit Quiz'),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
        if (_isSubmitting)
          Container(
            color: AppColors.background.withValues(alpha: 0.85),
            child: const AppLoadingView(
              message: 'Evaluating quiz & updating roadmap...',
            ),
          ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.selectedOption,
    required this.onSelect,
  });

  final int index;
  final QuizQuestion question;
  final int? selectedOption;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Question ${index + 1} of 5', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Text(question.question, style: AppTextStyles.title),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadii.md),
                onTap: () => onSelect(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: selectedOption == i
                        ? AppColors.accentSubtle
                        : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: selectedOption == i
                          ? AppColors.accent
                          : AppColors.borderSubtle,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selectedOption == i
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 20,
                        color: selectedOption == i
                            ? AppColors.accent
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          question.options[i],
                          style: AppTextStyles.body,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuizResultView extends StatelessWidget {
  const _QuizResultView({
    required this.result,
    required this.onDone,
  });

  final QuizSubmissionResult result;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final assessment = result.assessment;
    final passed = assessment.passed;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          borderColor: passed
              ? AppColors.success.withValues(alpha: 0.5)
              : AppColors.error.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    passed ? 'Quiz Passed' : 'Needs Review',
                    style: AppTextStyles.headline,
                  ),
                  StatusBadge(
                    label: '${assessment.scorePercentage.round()}%',
                    color: passed ? AppColors.success : AppColors.error,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(assessment.feedback, style: AppTextStyles.body),
              const SizedBox(height: AppSpacing.md),
              if (!passed) ...[
                StatusBadge(
                  label:
                      'Weak topic flagged • ${assessment.remedialTasksAdded} remedial task(s) added',
                  color: AppColors.warning,
                  icon: Icons.warning_amber_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(
                'Updated Readiness Score: ${result.updatedProgress.readinessScore.round()} / 100',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onDone,
                  child: const Text('Back to Roadmap'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text('Answer Review', style: AppTextStyles.title),
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < assessment.questions.length; i++) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Q${i + 1}: ${assessment.questions[i].question}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your answer: ${assessment.questions[i].options[assessment.selectedAnswers[i]]}',
                  style: TextStyle(
                    color: assessment.selectedAnswers[i] ==
                            assessment.questions[i].correctIndex
                        ? AppColors.success
                        : AppColors.error,
                  ),
                ),
                Text(
                  'Correct: ${assessment.questions[i].options[assessment.questions[i].correctIndex]}',
                  style: const TextStyle(color: AppColors.success),
                ),
                const SizedBox(height: 4),
                Text(
                  assessment.questions[i].explanation,
                  style: AppTextStyles.bodyMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
