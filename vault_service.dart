import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../domain/models/file_entry.dart';
import '../../domain/models/vault_models.dart';
import 'file_system_service.dart';
import 'native_platform_service.dart';
import 'sha256_helper.dart';

class VaultService {
  VaultService({
    required this._nativeService,
    FileSystemService? fileSystemService,
  }) : _fs = fileSystemService ?? const FileSystemService();

  final NativePlatformService _nativeService;
  final FileSystemService _fs;

  Directory? _vaultDir;
  Directory? _previewDir;
  File? _configFile;
  File? _manifestFile;

  void configure({required String filesDir, required String cacheDir}) {
    if (filesDir.isNotEmpty) {
      final dir = Directory(FileSystemService.joinPath(filesDir, 'vault'));
      _vaultDir = dir;
      _configFile = File(FileSystemService.joinPath(dir.path, 'vault_config.json'));
      _manifestFile = File(FileSystemService.joinPath(dir.path, 'manifest.json'));
    }
    if (cacheDir.isNotEmpty) {
      _previewDir = Directory(FileSystemService.joinPath(cacheDir, 'vault_preview'));
    }
  }

  /// Generates a salted SHA-256 hash formatted as `saltHex:hashHex`.
  static String hashPin(String pin, {String? saltHex}) {
    final salt = saltHex ?? _randomHex(16);
    final digest = Sha256.hashBytes(utf8.encode('$salt:$pin'));
    return '$salt:$digest';
  }

  /// Verifies a PIN against a stored `saltHex:hashHex` string using constant-time compare.
  static bool verifyPin(String pin, String? storedHash) {
    if (storedHash == null || !storedHash.contains(':')) return false;
    final parts = storedHash.split(':');
    if (parts.length != 2) return false;
    final salt = parts[0];
    final expected = parts[1];
    final actual = Sha256.hashBytes(utf8.encode('$salt:$pin'));
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String _randomHex(int byteLength) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _ensureVaultDir() async {
    final dir = _vaultDir;
    if (dir == null) return;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final nomedia = File(FileSystemService.joinPath(dir.path, '.nomedia'));
    if (!await nomedia.exists()) {
      await nomedia.create();
    }
  }

  Future<VaultConfig> loadConfig() async {
    final file = _configFile;
    if (file == null || !await file.exists()) {
      return const VaultConfig();
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return VaultConfig.fromJson(decoded);
      }
    } catch (_) {
      return const VaultConfig();
    }
    return const VaultConfig();
  }

  Future<void> saveConfig(VaultConfig config) async {
    await _ensureVaultDir();
    final file = _configFile;
    if (file == null) return;
    await file.writeAsString(jsonEncode(config.toJson()), flush: true);
  }

  Future<List<VaultItem>> loadManifest() async {
    final file = _manifestFile;
    if (file == null || !await file.exists()) return const [];
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(VaultItem.fromJson)
            .toList()
          ..sort((a, b) => b.lockedAt.compareTo(a.lockedAt));
      }
    } catch (_) {
      return const [];
    }
    return const [];
  }

  Future<void> saveManifest(List<VaultItem> items) async {
    await _ensureVaultDir();
    final file = _manifestFile;
    if (file == null) return;
    await file.writeAsString(
      jsonEncode(items.map((e) => e.toJson()).toList()),
      flush: true,
    );
  }

  Future<List<VaultItem>> lockFiles(List<FileEntry> entries) async {
    await _ensureVaultDir();
    final dir = _vaultDir;
    if (dir == null) return const [];

    final current = List<VaultItem>.of(await loadManifest());
    final added = <VaultItem>[];
    final removedPaths = <String>[];

    for (final entry in entries) {
      if (entry.isDirectory) continue;
      final source = File(entry.path);
      if (!await source.exists()) continue;

      final id = _randomHex(8);
      final obfName = 'vlt_${_randomHex(16)}';
      final destPath = FileSystemService.joinPath(dir.path, obfName);

      // Copy into app-private vault directory, then remove original cleanly.
      await source.copy(destPath);
      final size = await File(destPath).length();
      await source.delete();
      removedPaths.add(entry.path);

      final item = VaultItem(
        id: id,
        obfuscatedName: obfName,
        originalName: entry.name,
        originalPath: entry.path,
        mimeType: entry.mimeType,
        sizeBytes: size,
        lockedAt: DateTime.now(),
      );
      current.insert(0, item);
      added.add(item);
    }

    await saveManifest(current);
    if (removedPaths.isNotEmpty) {
      await _nativeService.notifyMediaScan(removedPaths);
    }
    return added;
  }

  Future<String?> restoreItem(
    VaultItem item, {
    required String fallbackRootPath,
  }) async {
    final dir = _vaultDir;
    if (dir == null) return null;
    final storedFile = File(FileSystemService.joinPath(dir.path, item.obfuscatedName));
    if (!await storedFile.exists()) return null;

    var targetDir = item.originalParentPath;
    if (targetDir.isEmpty || !await Directory(targetDir).exists()) {
      targetDir = fallbackRootPath;
    }
    final candidate = FileSystemService.joinPath(targetDir, item.originalName);
    final destPath = await _fs.resolveConflictPath(candidate, isDirectory: false);

    await storedFile.copy(destPath);
    await storedFile.delete();

    final current = List<VaultItem>.of(await loadManifest())
      ..removeWhere((e) => e.id == item.id);
    await saveManifest(current);
    await _nativeService.notifyMediaScan([destPath]);
    return destPath;
  }

  Future<void> deleteItemPermanently(VaultItem item) async {
    final dir = _vaultDir;
    if (dir != null) {
      final stored = File(FileSystemService.joinPath(dir.path, item.obfuscatedName));
      if (await stored.exists()) {
        await stored.delete();
      }
    }
    final current = List<VaultItem>.of(await loadManifest())
      ..removeWhere((e) => e.id == item.id);
    await saveManifest(current);
  }

  /// Copies a locked file to a temporary preview path for viewing via FileProvider.
  Future<String?> createTempPreview(VaultItem item) async {
    final vaultDir = _vaultDir;
    final previewDir = _previewDir;
    if (vaultDir == null || previewDir == null) return null;

    final stored = File(FileSystemService.joinPath(vaultDir.path, item.obfuscatedName));
    if (!await stored.exists()) return null;

    if (!await previewDir.exists()) {
      await previewDir.create(recursive: true);
    }
    final safeName = FileSystemService.baseName(item.originalName);
    final targetPath = FileSystemService.joinPath(previewDir.path, safeName);
    await stored.copy(targetPath);
    return targetPath;
  }

  Future<void> cleanupTempPreviews() async {
    final previewDir = _previewDir;
    if (previewDir == null) return;
    try {
      if (await previewDir.exists()) {
        await previewDir.delete(recursive: true);
      }
    } catch (_) {
      // Non-fatal cleanup error.
    }
  }
}
