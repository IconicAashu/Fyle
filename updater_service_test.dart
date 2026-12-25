import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/updater_service.dart';
import 'package:fyle/domain/models/app_preferences.dart';

void main() {
  test('UpdaterService.compareSemVer handles prefixes, patch/minor/major, and prereleases', () {
    expect(UpdaterService.compareSemVer('1.0.0', '1.0.0'), 0);
    expect(UpdaterService.compareSemVer('v1.0.1', '1.0.0'), greaterThan(0));
    expect(UpdaterService.compareSemVer('1.2.0', '1.1.9'), greaterThan(0));
    expect(UpdaterService.compareSemVer('2.0.0', '1.9.9'), greaterThan(0));
    expect(UpdaterService.compareSemVer('1.0.0', '1.0.1'), lessThan(0));
    expect(UpdaterService.compareSemVer('1.0.0-beta.1', '1.0.0'), lessThan(0));
    expect(UpdaterService.compareSemVer('1.0.0', '1.0.0-alpha.2'), greaterThan(0));
    expect(UpdaterService.compareSemVer('v1.1.0+12', '1.1.0'), 0);

    expect(UpdaterService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
    expect(UpdaterService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
  });

  test('AppPreferences persists Phase 3 theme, haptics, and updater fields', () {
    const prefs = AppPreferences(
      themePreference: AppThemePreference.dark,
      hapticsEnabled: false,
      lastUpdateCheckMs: 1700000000000,
      skippedVersion: '1.0.1',
    );
    final decoded = AppPreferences.fromJson(prefs.toJson());
    expect(decoded.themePreference, AppThemePreference.dark);
    expect(decoded.hapticsEnabled, isFalse);
    expect(decoded.lastUpdateCheckMs, 1700000000000);
    expect(decoded.skippedVersion, '1.0.1');
  });
}
