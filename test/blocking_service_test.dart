import 'package:flutter_test/flutter_test.dart';
import 'package:regain_ai/features/focus/domain/blocking_service.dart';

void main() {
  test('AppBlockRule serializes and deserializes cleanly', () {
    const rule = AppBlockRule(
      packageName: 'com.instagram.android',
      appName: 'Instagram',
      blockDuringFocus: true,
      dailyLimitMinutes: 30,
    );

    final map = rule.toMap();
    final parsed = AppBlockRule.fromMap(map);

    expect(parsed.packageName, 'com.instagram.android');
    expect(parsed.appName, 'Instagram');
    expect(parsed.blockDuringFocus, isTrue);
    expect(parsed.dailyLimitMinutes, 30);
  });

  test('InstalledAppInfo parses suggested social flag', () {
    final app = InstalledAppInfo.fromMap({
      'packageName': 'com.instagram.android',
      'appName': 'Instagram',
      'isSuggestedSocial': true,
    });

    expect(app.packageName, 'com.instagram.android');
    expect(app.isSuggestedSocial, isTrue);
  });
}
