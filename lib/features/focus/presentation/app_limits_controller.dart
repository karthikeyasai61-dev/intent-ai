import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/focus/data/android_blocking_service.dart';
import 'package:regain_ai/features/focus/domain/blocking_service.dart';

class AppLimitsState {
  const AppLimitsState({
    this.isLoading = true,
    this.hasUsagePermission = false,
    this.hasOverlayPermission = false,
    this.installedApps = const [],
    this.usageMinutes = const {},
    this.rules = const {},
    this.error,
  });

  final bool isLoading;
  final bool hasUsagePermission;
  final bool hasOverlayPermission;
  final List<InstalledAppInfo> installedApps;
  final Map<String, int> usageMinutes;
  final Map<String, AppBlockRule> rules;
  final String? error;

  int get activeRulesCount => rules.values
      .where((r) => r.blockDuringFocus || r.dailyLimitMinutes > 0)
      .length;

  AppLimitsState copyWith({
    bool? isLoading,
    bool? hasUsagePermission,
    bool? hasOverlayPermission,
    List<InstalledAppInfo>? installedApps,
    Map<String, int>? usageMinutes,
    Map<String, AppBlockRule>? rules,
    String? error,
    bool clearError = false,
  }) {
    return AppLimitsState(
      isLoading: isLoading ?? this.isLoading,
      hasUsagePermission: hasUsagePermission ?? this.hasUsagePermission,
      hasOverlayPermission: hasOverlayPermission ?? this.hasOverlayPermission,
      installedApps: installedApps ?? this.installedApps,
      usageMinutes: usageMinutes ?? this.usageMinutes,
      rules: rules ?? this.rules,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final blockingServiceProvider = Provider<BlockingService>((ref) {
  return AndroidBlockingService();
});

class AppLimitsController extends Notifier<AppLimitsState> {
  BlockingService get _service => ref.read(blockingServiceProvider);

  @override
  AppLimitsState build() {
    Future.microtask(refresh);
    return const AppLimitsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final hasUsage = await _service.hasUsageStatsPermission();
      final hasOverlay = await _service.hasOverlayPermission();
      final apps = await _service.getInstalledLaunchableApps();
      final usage =
          hasUsage ? await _service.getTodayUsageMinutes() : <String, int>{};

      final user = ref.read(authStateProvider).value;
      var rules = Map<String, AppBlockRule>.from(state.rules);
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('careerProgress')
            .doc('appLimits')
            .get();
        if (doc.exists) {
          final rawRules = doc.data()?['rules'] as List<dynamic>? ?? const [];
          rules = {
            for (final item in rawRules)
              if (item is Map)
                (item['packageName'] as String? ?? ''): AppBlockRule.fromMap(
                  Map<String, dynamic>.from(item),
                ),
          }..remove('');
        }
      }

      state = state.copyWith(
        isLoading: false,
        hasUsagePermission: hasUsage,
        hasOverlayPermission: hasOverlay,
        installedApps: apps,
        usageMinutes: usage,
        rules: rules,
      );
      await syncNativeConfig(focusActive: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> toggleAppRule(InstalledAppInfo app, bool enabled) async {
    final updated = Map<String, AppBlockRule>.from(state.rules);
    if (enabled) {
      updated[app.packageName] = AppBlockRule(
        packageName: app.packageName,
        appName: app.appName,
        blockDuringFocus: true,
        dailyLimitMinutes: updated[app.packageName]?.dailyLimitMinutes ?? 30,
      );
    } else {
      updated.remove(app.packageName);
    }
    state = state.copyWith(rules: updated);
    await _persistAndSync(updated);
  }

  Future<void> setDailyLimit(InstalledAppInfo app, int minutes) async {
    final updated = Map<String, AppBlockRule>.from(state.rules);
    final existing = updated[app.packageName] ??
        AppBlockRule(packageName: app.packageName, appName: app.appName);
    updated[app.packageName] = existing.copyWith(
      blockDuringFocus: true,
      dailyLimitMinutes: minutes,
    );
    state = state.copyWith(rules: updated);
    await _persistAndSync(updated);
  }

  Future<void> _persistAndSync(Map<String, AppBlockRule> rules) async {
    final user = ref.read(authStateProvider).value;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('careerProgress')
          .doc('appLimits')
          .set({
        'uid': user.uid,
        'rules': rules.values.map((r) => r.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await syncNativeConfig(focusActive: false);
  }

  Future<void> syncNativeConfig({required bool focusActive}) async {
    final blocked = state.rules.values
        .where((r) => r.blockDuringFocus || r.dailyLimitMinutes > 0)
        .map((r) => r.packageName)
        .toList();
    final limits = {
      for (final r in state.rules.values)
        if (r.dailyLimitMinutes > 0) r.packageName: r.dailyLimitMinutes,
    };
    await _service.updateBlockingConfig(
      blockedPackages: blocked,
      dailyLimits: limits,
      focusActive: focusActive,
    );
  }
}

final appLimitsControllerProvider =
    NotifierProvider<AppLimitsController, AppLimitsState>(
  AppLimitsController.new,
);
