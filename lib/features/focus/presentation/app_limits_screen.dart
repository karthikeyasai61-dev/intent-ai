import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';
import 'package:regain_ai/core/widgets/state_views.dart';
import 'package:regain_ai/features/focus/domain/blocking_service.dart';
import 'package:regain_ai/features/focus/presentation/app_limits_controller.dart';

class AppLimitsScreen extends ConsumerStatefulWidget {
  const AppLimitsScreen({super.key});

  @override
  ConsumerState<AppLimitsScreen> createState() => _AppLimitsScreenState();
}

class _AppLimitsScreenState extends ConsumerState<AppLimitsScreen>
    with WidgetsBindingObserver {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(appLimitsControllerProvider.notifier).refresh();
    }
  }

  Future<void> _pickLimit(
    InstalledAppInfo app,
    int currentLimit,
  ) async {
    const options = [
      (0, 'Focus only (no daily cap)'),
      (15, '15 min / day'),
      (30, '30 min / day'),
      (45, '45 min / day'),
      (60, '60 min / day'),
    ];
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'Daily Limit for ${app.appName}',
                style: AppTextStyles.title,
              ),
            ),
            const Divider(),
            ...options.map(
              (opt) => ListTile(
                title: Text(opt.$2),
                trailing: currentLimit == opt.$1
                    ? const Icon(Icons.check_rounded, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.pop(ctx, opt.$1),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) {
      await ref
          .read(appLimitsControllerProvider.notifier)
          .setDailyLimit(app, picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appLimitsControllerProvider);
    final controller = ref.read(appLimitsControllerProvider.notifier);
    final service = ref.read(blockingServiceProvider);

    final filteredApps = state.installedApps.where((app) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return app.appName.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Social App Limits'),
        actions: [
          IconButton(
            tooltip: 'Refresh usage',
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: state.isLoading
          ? const AppLoadingView(message: 'Loading installed apps & usage...')
          : state.error != null
              ? AppErrorView(
                  message: state.error!,
                  onRetry: controller.refresh,
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    // Permissions Card
                    if (!state.hasUsagePermission ||
                        !state.hasOverlayPermission) ...[
                      AppCard(
                        borderColor: AppColors.warning.withValues(alpha: 0.45),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: AppColors.warning,
                                  size: 20,
                                ),
                                SizedBox(width: AppSpacing.xs),
                                Text(
                                  'Permissions Required for Blocking',
                                  style: AppTextStyles.title,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            const Text(
                              'Regain AI only reads app foreground time to enforce your limits. It never reads or stores content inside other apps.',
                              style: AppTextStyles.bodyMuted,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (!state.hasUsagePermission) ...[
                              OutlinedButton.icon(
                                onPressed: service.openUsageStatsSettings,
                                icon: const Icon(Icons.bar_chart_rounded, size: 18),
                                label: const Text('Grant Usage Access'),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                            ],
                            if (!state.hasOverlayPermission)
                              FilledButton.icon(
                                onPressed: service.openOverlaySettings,
                                icon: const Icon(Icons.layers_outlined, size: 18),
                                label: const Text('Allow Display Over Other Apps'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search installed apps (e.g. Instagram)...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const SectionHeader(title: 'Select Apps to Limit & Block'),
                    const SizedBox(height: AppSpacing.xs),

                    if (filteredApps.isEmpty)
                      const AppCard(
                        child: Text(
                          'No matching apps found on this device.',
                          style: AppTextStyles.bodyMuted,
                        ),
                      )
                    else
                      ...filteredApps.map((app) {
                        final rule = state.rules[app.packageName];
                        final isEnabled = rule != null;
                        final usedMins = state.usageMinutes[app.packageName] ?? 0;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              app.appName,
                                              style: AppTextStyles.title,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (app.isSuggestedSocial) ...[
                                            const SizedBox(width: 6),
                                            const StatusBadge(
                                              label: 'Social',
                                              color: AppColors.info,
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.hasUsagePermission
                                            ? 'Used today: ${usedMins}m${isEnabled ? (rule.dailyLimitMinutes > 0 ? ' • Limit: ${rule.dailyLimitMinutes}m' : ' • Focus block') : ''}'
                                            : app.packageName,
                                        style: AppTextStyles.bodyMuted,
                                      ),
                                    ],
                                  ),
                                ),
                                if (isEnabled)
                                  TextButton(
                                    onPressed: () => _pickLimit(
                                      app,
                                      rule.dailyLimitMinutes,
                                    ),
                                    child: Text(
                                      rule.dailyLimitMinutes > 0
                                          ? '${rule.dailyLimitMinutes}m'
                                          : 'Focus',
                                    ),
                                  ),
                                Switch(
                                  value: isEnabled,
                                  onChanged: (v) =>
                                      controller.toggleAppRule(app, v),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
    );
  }
}
