class InstalledAppInfo {
  const InstalledAppInfo({
    required this.packageName,
    required this.appName,
    required this.isSuggestedSocial,
  });

  final String packageName;
  final String appName;
  final bool isSuggestedSocial;

  factory InstalledAppInfo.fromMap(Map<String, dynamic> map) {
    return InstalledAppInfo(
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? '',
      isSuggestedSocial: (map['isSuggestedSocial'] as bool?) ?? false,
    );
  }
}

class AppBlockRule {
  const AppBlockRule({
    required this.packageName,
    required this.appName,
    this.blockDuringFocus = true,
    this.dailyLimitMinutes = 0,
  });

  final String packageName;
  final String appName;
  final bool blockDuringFocus;

  /// 0 means "Focus-only" (no daily time cap); > 0 blocks when today's usage >= limit.
  final int dailyLimitMinutes;

  factory AppBlockRule.fromMap(Map<String, dynamic> map) {
    return AppBlockRule(
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? '',
      blockDuringFocus: (map['blockDuringFocus'] as bool?) ?? true,
      dailyLimitMinutes: (map['dailyLimitMinutes'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'packageName': packageName,
        'appName': appName,
        'blockDuringFocus': blockDuringFocus,
        'dailyLimitMinutes': dailyLimitMinutes,
      };

  AppBlockRule copyWith({
    bool? blockDuringFocus,
    int? dailyLimitMinutes,
  }) {
    return AppBlockRule(
      packageName: packageName,
      appName: appName,
      blockDuringFocus: blockDuringFocus ?? this.blockDuringFocus,
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
    );
  }
}

/// Extensible interface for usage monitoring and app-blocking mechanisms.
abstract interface class BlockingService {
  Future<bool> hasUsageStatsPermission();
  Future<void> openUsageStatsSettings();
  Future<bool> hasOverlayPermission();
  Future<void> openOverlaySettings();
  Future<List<InstalledAppInfo>> getInstalledLaunchableApps();
  Future<Map<String, int>> getTodayUsageMinutes();
  Future<void> updateBlockingConfig({
    required List<String> blockedPackages,
    required Map<String, int> dailyLimits,
    required bool focusActive,
  });
  Future<bool> isBlockerRunning();
}
