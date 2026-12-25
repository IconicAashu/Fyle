import 'package:flutter/foundation.dart';

import '../data/services/native_platform_service.dart';
import '../data/services/vault_service.dart';
import '../domain/models/file_entry.dart';
import '../domain/models/vault_models.dart';
import 'app_controller.dart';

class VaultController extends ChangeNotifier {
  VaultController({
    required this._appController,
    required this._vaultService,
    required this._nativeService,
  });

  final AppController _appController;
  final VaultService _vaultService;
  final NativePlatformService _nativeService;

  VaultConfig _config = const VaultConfig();
  VaultConfig get config => _config;

  bool get isSetup => _config.isSetup;

  bool _isUnlocked = false;
  bool get isUnlocked => _isUnlocked;

  bool _canUseBiometric = false;
  bool get canUseBiometric => _canUseBiometric;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  bool _isGridView = false;
  bool get isGridView => _isGridView;

  List<VaultItem> _items = const [];
  List<VaultItem> get items => _items;

  bool _suppressNextAutoLock = false;

  Future<void> initialize() async {
    _vaultService.configure(
      filesDir: _appController.filesDir,
      cacheDir: _appController.cacheDir,
    );
    _config = await _vaultService.loadConfig();
    _canUseBiometric = await _nativeService.canAuthenticateBiometric();
    await _vaultService.cleanupTempPreviews();
    notifyListeners();
  }

  Future<void> refreshConfig() async {
    _vaultService.configure(
      filesDir: _appController.filesDir,
      cacheDir: _appController.cacheDir,
    );
    _config = await _vaultService.loadConfig();
    _canUseBiometric = await _nativeService.canAuthenticateBiometric();
    notifyListeners();
  }

  Future<void> setupPin(String pin) async {
    final hash = VaultService.hashPin(pin);
    _config = _config.copyWith(pinHash: hash);
    await _vaultService.saveConfig(_config);
    _isUnlocked = true;
    await _loadItems();
    notifyListeners();
  }

  Future<bool> unlockWithPin(String pin) async {
    final ok = VaultService.verifyPin(pin, _config.pinHash);
    if (ok) {
      _isUnlocked = true;
      await _loadItems();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> unlockWithBiometric() async {
    if (!_canUseBiometric || !_config.biometricEnabled) return false;
    _suppressNextAutoLock = true;
    try {
      final ok = await _nativeService.authenticateBiometric(
        reason: 'Authenticate to unlock your Private Vault',
      );
      if (ok) {
        _isUnlocked = true;
        await _loadItems();
        notifyListeners();
      }
      return ok;
    } finally {
      _suppressNextAutoLock = false;
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _config = _config.copyWith(biometricEnabled: enabled);
    await _vaultService.saveConfig(_config);
    notifyListeners();
  }

  Future<void> changePin(String newPin) async {
    final hash = VaultService.hashPin(newPin);
    _config = _config.copyWith(pinHash: hash);
    await _vaultService.saveConfig(_config);
    notifyListeners();
  }

  void lockNow() {
    if (_isUnlocked) {
      _isUnlocked = false;
      _items = const [];
      _vaultService.cleanupTempPreviews();
      notifyListeners();
    }
  }

  /// Auto-locks immediately when the app goes to background or screen turns off.
  void handleAppPaused() {
    if (_suppressNextAutoLock) {
      _suppressNextAutoLock = false;
      return;
    }
    lockNow();
  }

  void handleAppResumed() {
    // Clean up temporary preview copies created for FileProvider viewing.
    if (_isUnlocked) {
      _vaultService.cleanupTempPreviews();
    }
  }

  void toggleViewMode() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  Future<void> _loadItems() async {
    _items = await _vaultService.loadManifest();
  }

  Future<int> moveEntriesToVault(List<FileEntry> entries) async {
    final fileOnly = entries.where((e) => !e.isDirectory).toList();
    if (fileOnly.isEmpty) return 0;
    _isBusy = true;
    notifyListeners();
    try {
      final added = await _vaultService.lockFiles(fileOnly);
      if (_isUnlocked) {
        await _loadItems();
      }
      _appController.bumpStorageRevision();
      return added.length;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> prepareTempPreview(VaultItem item) =>
      _vaultService.createTempPreview(item);

  Future<bool> openItemExternal(VaultItem item) async {
    final tempPath = await _vaultService.createTempPreview(item);
    if (tempPath == null) return false;
    _suppressNextAutoLock = true;
    return _nativeService.openFile(tempPath);
  }

  Future<bool> openItemSafely(VaultItem item) => openItemExternal(item);

  Future<String?> restoreItem(VaultItem item) async {
    _isBusy = true;
    notifyListeners();
    try {
      final path = await _vaultService.restoreItem(
        item,
        fallbackRootPath: _appController.rootPath,
      );
      await _loadItems();
      _appController.bumpStorageRevision();
      return path;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> deleteItemPermanently(VaultItem item) async {
    _isBusy = true;
    notifyListeners();
    try {
      await _vaultService.deleteItemPermanently(item);
      await _loadItems();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
