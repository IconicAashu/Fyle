import 'package:flutter/foundation.dart';

import '../data/repositories/permission_repository.dart';
import '../data/repositories/storage_repository.dart';
import '../data/services/preferences_service.dart';
import '../data/services/thumbnail_cache_service.dart';
import '../domain/models/app_preferences.dart';
import '../domain/models/browse_options.dart';
import '../domain/models/file_entry.dart';
import '../ui/core/utils/fyle_haptics.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.permissionRepository,
    required this.storageRepository,
    required this.thumbnailCache,
    required this.preferencesService,
  });

  final PermissionRepository permissionRepository;
  final StorageRepository storageRepository;
  final ThumbnailCacheService thumbnailCache;
  final PreferencesService preferencesService;

  bool _isBootstrapping = true;
  bool get isBootstrapping => _isBootstrapping;

  bool _hasPermission = false;
  bool get hasPermission => _hasPermission;

  bool _awaitingSettingsReturn = false;
  bool get awaitingSettingsReturn => _awaitingSettingsReturn;

  int _activeTab = 0;
  int get activeTab => _activeTab;

  String _rootPath = '/storage/emulated/0';
  String get rootPath => _rootPath;

  String _filesDir = '';
  String get filesDir => _filesDir;

  String _cacheDir = '';
  String get cacheDir => _cacheDir;

  AppPreferences _preferences = const AppPreferences();
  AppPreferences get preferences => _preferences;

  ClipboardState? _clipboard;
  ClipboardState? get clipboard => _clipboard;

  int _storageRevision = 0;
  int get storageRevision => _storageRevision;

  Future<void> initialize() async {
    final paths = await storageRepository.getEnvironmentPaths();
    if (paths != null) {
      _rootPath = paths.rootPath;
      _filesDir = paths.filesDir;
      _cacheDir = paths.cacheDir;
      thumbnailCache.configureDiskCache(paths.cacheDir);
      preferencesService.configure(paths.filesDir);
    }

    _preferences = await preferencesService.load();
    FyleHaptics.enabled = _preferences.hapticsEnabled;
    _hasPermission = await permissionRepository.hasAllFilesAccess();
    _isBootstrapping = false;
    notifyListeners();
  }

  Future<void> refreshPermission() async {
    final granted = await permissionRepository.hasAllFilesAccess();
    final changed = granted != _hasPermission;
    _hasPermission = granted;
    if (granted) {
      _awaitingSettingsReturn = false;
    }
    if (changed || granted) {
      if (changed && granted) {
        _storageRevision++;
      }
      notifyListeners();
    }
  }

  Future<bool> requestPermission() async {
    _awaitingSettingsReturn = true;
    notifyListeners();
    final granted = await permissionRepository.requestAllFilesAccess();
    if (granted) {
      _hasPermission = true;
      _awaitingSettingsReturn = false;
      _storageRevision++;
      notifyListeners();
    }
    return granted;
  }

  Future<void> openAppSettings() => permissionRepository.openAppSettings();

  void setActiveTab(int index) {
    if (index == _activeTab) return;
    _activeTab = index;
    notifyListeners();
  }

  void updatePreferences(AppPreferences next) {
    if (_preferences.viewMode == next.viewMode &&
        _preferences.sortField == next.sortField &&
        _preferences.sortDirection == next.sortDirection &&
        _preferences.showHidden == next.showHidden &&
        _preferences.themePreference == next.themePreference &&
        _preferences.hapticsEnabled == next.hapticsEnabled &&
        _preferences.lastUpdateCheckMs == next.lastUpdateCheckMs &&
        _preferences.skippedVersion == next.skippedVersion &&
        _preferences.displayName == next.displayName) {
      return;
    }
    _preferences = next;
    FyleHaptics.enabled = next.hapticsEnabled;
    preferencesService.save(next);
    notifyListeners();
  }

  void setClipboard(List<FileEntry> entries, ClipboardOperation operation) {
    if (entries.isEmpty) {
      _clipboard = null;
    } else {
      _clipboard = ClipboardState(
        entries: List<FileEntry>.unmodifiable(entries),
        operation: operation,
      );
    }
    notifyListeners();
  }

  void clearClipboard() {
    if (_clipboard == null) return;
    _clipboard = null;
    notifyListeners();
  }

  void bumpStorageRevision() {
    _storageRevision++;
    notifyListeners();
  }
}
