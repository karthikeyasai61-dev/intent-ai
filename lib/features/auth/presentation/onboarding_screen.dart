import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/features/auth/domain/student_profile.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isEditing = false});

  final bool isEditing;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _collegeCtrl = TextEditingController();
  final _branchCtrl = TextEditingController();
  final _targetRoleCtrl = TextEditingController();
  final _skillCtrl = TextEditingController();

  String _selectedYear = '3rd Year';
  int _dailyStudyMinutes = 60;
  final List<String> _skills = [];

  static const _years = [
    '1st Year',
    '2nd Year',
    '3rd Year',
    '4th Year',
    'Graduate',
  ];

  static const _suggestedRoles = [
    'Software Engineer Intern',
    'Flutter Developer',
    'Backend Developer',
    'Data Analyst',
    'ML Engineer Intern',
  ];

  static const _studyOptions = [30, 45, 60, 90, 120];

  @override
  void initState() {
    super.initState();
    final existing = ref.read(studentProfileProvider).value;
    if (existing != null) {
      _nameCtrl.text = existing.name;
      _collegeCtrl.text = existing.college;
      _branchCtrl.text = existing.branch;
      _targetRoleCtrl.text = existing.targetRole;
      if (_years.contains(existing.year)) {
        _selectedYear = existing.year;
      }
      _dailyStudyMinutes = existing.dailyStudyMinutes;
      _skills.addAll(existing.existingSkills);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _collegeCtrl.dispose();
    _branchCtrl.dispose();
    _targetRoleCtrl.dispose();
    _skillCtrl.dispose();
    super.dispose();
  }

  void _addSkill() {
    final skill = _skillCtrl.text.trim();
    if (skill.isEmpty) return;
    if (!_skills.any((s) => s.toLowerCase() == skill.toLowerCase())) {
      setState(() {
        _skills.add(skill);
        _skillCtrl.clear();
      });
    } else {
      _skillCtrl.clear();
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;

    final profile = StudentProfile(
      uid: user.uid,
      email: user.email ?? '',
      name: _nameCtrl.text.trim(),
      college: _collegeCtrl.text.trim(),
      branch: _branchCtrl.text.trim(),
      year: _selectedYear,
      targetRole: _targetRoleCtrl.text.trim(),
      existingSkills: List<String>.unmodifiable(_skills),
      dailyStudyMinutes: _dailyStudyMinutes,
      onboardingComplete: true,
    );

    final ok = await ref.read(authControllerProvider.notifier).saveOnboarding(profile);
    if (ok && mounted && widget.isEditing) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Setup'),
        actions: [
          TextButton(
            onPressed: isLoading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Personalize your roadmap',
                  style: AppTextStyles.headline,
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Your target role and daily study budget shape your AI skill-gap plan.',
                  style: AppTextStyles.bodyMuted,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          hintText: 'Aarav Sharma',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _collegeCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'College / University',
                          hintText: 'NIT Warangal',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'College is required'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _branchCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Branch / Major',
                                hintText: 'CSE',
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Branch is required'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedYear,
                              decoration: const InputDecoration(labelText: 'Year'),
                              items: _years
                                  .map(
                                    (y) => DropdownMenuItem(
                                      value: y,
                                      child: Text(y),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _selectedYear = v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _targetRoleCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Target Role',
                          hintText: 'e.g. Software Engineer Intern',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Target role is required'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: _suggestedRoles
                            .map(
                              (role) => ActionChip(
                                label: Text(role),
                                onPressed: () =>
                                    setState(() => _targetRoleCtrl.text = role),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _skillCtrl,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _addSkill(),
                              decoration: const InputDecoration(
                                labelText: 'Existing Skills',
                                hintText: 'Add a skill (e.g. Python, SQL)',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          IconButton.filled(
                            onPressed: _addSkill,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                      if (_skills.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: _skills
                              .map(
                                (s) => InputChip(
                                  label: Text(s),
                                  onDeleted: () =>
                                      setState(() => _skills.remove(s)),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Daily Study Commitment',
                        style: AppTextStyles.label,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        children: _studyOptions
                            .map(
                              (mins) => ChoiceChip(
                                label: Text('$mins min'),
                                selected: _dailyStudyMinutes == mins,
                                onSelected: (_) =>
                                    setState(() => _dailyStudyMinutes = mins),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
                if (authState.hasError) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    formatAuthError(authState.error!),
                    style: const TextStyle(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: isLoading ? null : _submit,
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF032219),
                          ),
                        )
                      : const Text('Complete Setup'),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
