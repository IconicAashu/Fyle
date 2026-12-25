class InstalledAppInfo {
  const InstalledAppInfo({
    required this.packageName,
    required this.appName,
    required this.versionName,
    required this.versionCode,
    required this.sourceDir,
    required this.apkSizeBytes,
    this.isSystemApp = false,
  });

  factory InstalledAppInfo.fromMap(Map<Object?, Object?> map) {
    return InstalledAppInfo(
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? 'App',
      versionName: (map['versionName'] as String?) ?? '1.0',
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 1,
      sourceDir: (map['sourceDir'] as String?) ?? '',
      apkSizeBytes: (map['apkSizeBytes'] as num?)?.toInt() ?? 0,
      isSystemApp: (map['isSystemApp'] as bool?) ?? false,
    );
  }

  final String packageName;
  final String appName;
  final String versionName;
  final int versionCode;
  final String sourceDir;
  final int apkSizeBytes;
  final bool isSystemApp;

  String get suggestedFileName {
    final safeApp = appName
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final safeVer = versionName
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final base = safeApp.isEmpty ? packageName : safeApp;
    final ver = safeVer.isEmpty ? '$versionCode' : safeVer;
    return '${base}_v$ver.apk';
  }

  Map<String, Object?> toMap() => {
        'packageName': packageName,
        'appName': appName,
        'versionName': versionName,
        'versionCode': versionCode,
        'sourceDir': sourceDir,
        'apkSizeBytes': apkSizeBytes,
        'isSystemApp': isSystemApp,
      };
}
