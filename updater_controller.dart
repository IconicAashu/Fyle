import 'package:flutter/foundation.dart';

import '../data/services/native_platform_service.dart';
import '../data/services/updater_service.dart';
import 'app_controller.dart';

class UpdaterController extends ChangeNotifier {
  UpdaterController({
    required this._appController,
    required this._nativeService,
    UpdaterService? updaterService,
  }) : _updater = updaterService ?? const UpdaterService();

  final AppController _appController;
  final NativePlatformService _nativeService;
  final UpdaterService _updater;

  bool _isChecking = false;
  bool get isChecking => _isChecking;

  bool _isDownloading = false;
  bool get isDownloading => _isDownloading;

  double _downloadProgress = 0.0;
  double get downloadProgress => _downloadProgress;

  UpdateInfo? _availableUpdate;
  UpdateInfo? get availableUpdate => _availableUpdate;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  static const int _oneDayMs = 24 * 60 * 60 * 1000;

  Future<UpdateInfo?> checkPeriodically() async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = _appController.preferences.lastUpdateCheckMs;
    if (nowMs - lastMs < _oneDayMs) return null;

    final info = await checkNow(respectSkipped: true);
    return info;
  }

  Future<UpdateInfo?> checkNow({bool respectSkipped = false}) async {
    if (_isChecking) return null;
    _isChecking = true;
    _statusMessage = null;
    notifyListeners();

    try {
      final info = await _updater.checkForUpdate();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      _appController.updatePreferences(
        _appController.preferences.copyWith(lastUpdateCheckMs: nowMs),
      );

      if (info == null) {
        _availableUpdate = null;
        _statusMessage = "You're on the latest version (v${UpdaterService.currentVersion})";
        return null;
      }

      if (respectSkipped &&
          info.version == _appController.preferences.skippedVersion) {
        _availableUpdate = null;
        return null;
      }

      _availableUpdate = info;
      return info;
    } finally {
      _isChecking = false;
      notifyListeners();
    }
  }

  void skipVersion(String version) {
    _appController.updatePreferences(
      _appController.preferences.copyWith(skippedVersion: version),
    );
    _availableUpdate = null;
    notifyListeners();
  }

  Future<bool> downloadAndInstall(UpdateInfo info) async {
    final apkUrl = info.apkDownloadUrl;
    if (apkUrl == null || apkUrl.isEmpty) {
      return _nativeService.openUrl(info.htmlUrl);
    }

    _isDownloading = true;
    _downloadProgress = 0.0;
    notifyListeners();

    try {
      final path = await _updater.downloadApk(
        url: apkUrl,
        cacheDir: _appController.cacheDir,
        version: info.version,
        onProgress: (received, total) {
          if (total > 0) {
            _downloadProgress = (received / total).clamp(0.0, 1.0);
            notifyListeners();
          }
        },
      );
      return await _nativeService.installApk(path);
    } catch (_) {
      return _nativeService.openUrl(info.htmlUrl);
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }
}
