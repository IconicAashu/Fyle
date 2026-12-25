import 'browse_options.dart';

enum AppThemePreference {
  system('System'),
  dark('AMOLED Dark'),
  light('Light');

  const AppThemePreference(this.label);
  final String label;
}

class AppPreferences {
  const AppPreferences({
    this.viewMode = ViewMode.list,
    this.sortField = SortField.name,
    this.sortDirection = SortDirection.ascending,
    this.showHidden = false,
    this.themePreference = AppThemePreference.system,
    this.hapticsEnabled = true,
    this.lastUpdateCheckMs = 0,
    this.skippedVersion = '',
    this.displayName = 'Fyle',
  });

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final viewName = json['viewMode'] as String?;
    final sortName = json['sortField'] as String?;
    final dirName = json['sortDirection'] as String?;
    final hidden = json['showHidden'] as bool? ?? false;
    final themeName = json['themePreference'] as String?;
    final haptics = json['hapticsEnabled'] as bool? ?? true;
    final lastCheck = (json['lastUpdateCheckMs'] as num?)?.toInt() ?? 0;
    final skipped = (json['skippedVersion'] as String?) ?? '';
    final rawName = (json['displayName'] as String?)?.trim() ?? '';

    return AppPreferences(
      viewMode: ViewMode.values.firstWhere(
        (v) => v.name == viewName,
        orElse: () => ViewMode.list,
      ),
      sortField: SortField.values.firstWhere(
        (s) => s.name == sortName,
        orElse: () => SortField.name,
      ),
      sortDirection: SortDirection.values.firstWhere(
        (d) => d.name == dirName,
        orElse: () => SortDirection.ascending,
      ),
      showHidden: hidden,
      themePreference: AppThemePreference.values.firstWhere(
        (t) => t.name == themeName,
        orElse: () => AppThemePreference.system,
      ),
      hapticsEnabled: haptics,
      lastUpdateCheckMs: lastCheck,
      skippedVersion: skipped,
      displayName: rawName.isEmpty ? 'Fyle' : rawName,
    );
  }

  final ViewMode viewMode;
  final SortField sortField;
  final SortDirection sortDirection;
  final bool showHidden;
  final AppThemePreference themePreference;
  final bool hapticsEnabled;
  final int lastUpdateCheckMs;
  final String skippedVersion;
  final String displayName;

  AppPreferences copyWith({
    ViewMode? viewMode,
    SortField? sortField,
    SortDirection? sortDirection,
    bool? showHidden,
    AppThemePreference? themePreference,
    bool? hapticsEnabled,
    int? lastUpdateCheckMs,
    String? skippedVersion,
    String? displayName,
  }) {
    return AppPreferences(
      viewMode: viewMode ?? this.viewMode,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
      showHidden: showHidden ?? this.showHidden,
      themePreference: themePreference ?? this.themePreference,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      lastUpdateCheckMs: lastUpdateCheckMs ?? this.lastUpdateCheckMs,
      skippedVersion: skippedVersion ?? this.skippedVersion,
      displayName: displayName ?? this.displayName,
    );
  }

  Map<String, dynamic> toJson() => {
        'viewMode': viewMode.name,
        'sortField': sortField.name,
        'sortDirection': sortDirection.name,
        'showHidden': showHidden,
        'themePreference': themePreference.name,
        'hapticsEnabled': hapticsEnabled,
        'lastUpdateCheckMs': lastUpdateCheckMs,
        'skippedVersion': skippedVersion,
        'displayName': displayName,
      };
}
