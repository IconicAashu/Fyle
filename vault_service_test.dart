import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/file_system_service.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/vault_service.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/domain/models/vault_models.dart';

class _NoOpNative extends NativePlatformService {
  @override
  Future<void> notifyMediaScan(List<String> paths) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Directory filesDir;
  late Directory cacheDir;
  late VaultService vault;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fyle_vault_test_');
    filesDir = await Directory(FileSystemService.joinPath(tempDir.path, 'files')).create();
    cacheDir = await Directory(FileSystemService.joinPath(tempDir.path, 'cache')).create();
    vault = VaultService(nativeService: _NoOpNative())
      ..configure(filesDir: filesDir.path, cacheDir: cacheDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Salted SHA-256 PIN hashing is salted and verifies accurately', () {
    final hash1 = VaultService.hashPin('2468');
    final hash2 = VaultService.hashPin('2468');

    expect(hash1, contains(':'));
    expect(hash1, isNot(hash2)); // Random salt per hash.
    expect(hash1.contains('2468'), isFalse); // Never plaintext.

    expect(VaultService.verifyPin('2468', hash1), isTrue);
    expect(VaultService.verifyPin('2468', hash2), isTrue);
    expect(VaultService.verifyPin('1357', hash1), isFalse);
    expect(VaultService.verifyPin('2468', 'malformed'), isFalse);
  });

  test('Vault locks files with .nomedia and obfuscated name, restores with conflict safety, and deletes',
      () async {
    final srcDir = await Directory(FileSystemService.joinPath(tempDir.path, 'DCIM')).create();
    final original = File(FileSystemService.joinPath(srcDir.path, 'secret.jpg'));
    await original.writeAsString('TOP_SECRET_IMAGE_BYTES');

    await vault.saveConfig(VaultConfig(pinHash: VaultService.hashPin('1234')));
    final loadedConfig = await vault.loadConfig();
    expect(loadedConfig.isSetup, isTrue);

    final entry = FileEntry(
      path: original.path,
      name: 'secret.jpg',
      sizeBytes: 22,
      modifiedAt: DateTime.now(),
      isDirectory: false,
      mimeType: 'image/jpeg',
    );

    final locked = await vault.lockFiles([entry]);
    expect(locked.length, 1);
    expect(await original.exists(), isFalse); // Original removed.

    final vaultDir = Directory(FileSystemService.joinPath(filesDir.path, 'vault'));
    expect(await File(FileSystemService.joinPath(vaultDir.path, '.nomedia')).exists(), isTrue);
    expect(locked.first.obfuscatedName.startsWith('vlt_'), isTrue);
    expect(locked.first.obfuscatedName.contains('secret'), isFalse);

    final manifest = await vault.loadManifest();
    expect(manifest.length, 1);
    expect(manifest.first.originalName, 'secret.jpg');

    // Create a temp preview and ensure cleanup deletes it.
    final previewPath = await vault.createTempPreview(manifest.first);
    expect(previewPath, isNotNull);
    expect(await File(previewPath!).exists(), isTrue);
    await vault.cleanupTempPreviews();
    expect(await File(previewPath).exists(), isFalse);

    // Restore back to original location (even if another file now shares the name).
    await original.writeAsString('NEW_FILE');
    final restoredPath = await vault.restoreItem(
      manifest.first,
      fallbackRootPath: tempDir.path,
    );
    expect(restoredPath, isNotNull);
    expect(await File(restoredPath!).readAsString(), 'TOP_SECRET_IMAGE_BYTES');
    expect(await vault.loadManifest(), isEmpty);
  });
}
