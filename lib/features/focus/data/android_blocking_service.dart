import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:regain_ai/features/focus/domain/blocking_service.dart';

class AndroidBlockingService implements BlockingService {
  static const _channel = MethodChannel('com.regainai.regain_ai/blocker');

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> hasUsageStatsPermission() async {
    if (!_isAndroid) return false;
    return await _channel.invokeMethod<bool>('hasUsageStatsPermission') ??
        false;
  }

  @override
  Future<void> openUsageStatsSettings() async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<void>('openUsageStatsSettings');
  }

  @override
  Future<bool> hasOverlayPermission() async {
    if (!_isAndroid) return false;
    return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
  }

  @override
  Future<void> openOverlaySettings() async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<void>('openOverlaySettings');
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledLaunchableApps() async {
    if (!_isAndroid) return const [];
    final raw = await _channel
            .invokeListMethod<Map<dynamic, dynamic>>('getInstalledLaunchableApps') ??
        const [];
    return raw
        .map((m) => InstalledAppInfo.fromMap(Map<String, dynamic>.from(m)))
        .where((app) => app.packageName.isNotEmpty)
        .toList();
  }

  @override
  Future<Map<String, int>> getTodayUsageMinutes() async {
    if (!_isAndroid) return const {};
    final raw = await _channel
            .invokeMapMethod<String, dynamic>('getTodayUsageMinutes') ??
        const {};
    return raw.map((k, v) => MapEntry(k, (v as num).toInt()));
  }

  @override
  Future<void> updateBlockingConfig({
    required List<String> blockedPackages,
    required Map<String, int> dailyLimits,
    required bool focusActive,
  }) async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<void>('updateBlockingConfig', {
      'blockedPackages': blockedPackages,
      'dailyLimits': dailyLimits,
      'focusActive': focusActive,
    });
  }

  @override
  Future<bool> isBlockerRunning() async {
    if (!_isAndroid) return false;
    return await _channel.invokeMethod<bool>('isBlockerRunning') ?? false;
  }
}
