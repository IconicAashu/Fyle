import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/trash_service.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/domain/models/trash_models.dart';

class _NoOpNative extends NativePlatformService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TrashItem JSON roundtrip and 30-day retention math', () {
    final deletedAt = DateTime(2026, 12, 1, 10, 0);
    final item = TrashItem(
      id: 'id1',
      storedName: 'tr_abc',
      originalName: 'notes.txt',
      originalPath: '/storage/emulated/0/Documents/notes.txt',
      isDirectory: false,
      sizeBytes: 1024,
      mimeType: 'text/plain',
      deletedAt: deletedAt,
    );

    final decoded = TrashItem.fromJson(item.toJson());
    expect(decoded.id, 'id1');
    expect(decoded.originalName, 'notes.txt');
    expect(decoded.originalParentPath, '/storage/emulated/0/Documents');
    expect(decoded.sizeBytes, 1024);
    expect(decoded.isExpiredAt(deletedAt.add(const Duration(days: 10))), isFalse);
    expect(decoded.daysRemainingAt(deletedAt.add(const Duration(days: 10))), 20);
    expect(decoded.isExpiredAt(deletedAt.add(const Duration(days: 30))), isTrue);
    expect(decoded.daysRemainingAt(deletedAt.add(const Duration(days: 35))), 0);
  });

  test('TrashService moves, restores, auto-purges expired items, and empties bin',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('fyle_trash_test_');
    addTearDown(() async {
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });

    final filesDir = Directory('${tempRoot.path}/files')..createSync();
    final docsDir = Directory('${tempRoot.path}/docs')..createSync();
    final sampleFile = File('${docsDir.path}/hello.txt')
      ..writeAsStringSync('hello trash');

    final service = TrashService(nativeService: _NoOpNative())
      ..configure(filesDir: filesDir.path);

    final entry = FileEntry(
      path: sampleFile.path,
      name: 'hello.txt',
      sizeBytes: await sampleFile.length(),
      modifiedAt: DateTime.now(),
      isDirectory: false,
    );

    final baseTime = DateTime(2026, 12, 1);
    final moveResult = await service.moveToTrash([entry], now: baseTime);
    expect(moveResult.successCount, 1);
    expect(await sampleFile.exists(), isFalse);

    var items = await service.loadManifest(now: baseTime);
    expect(items.length, 1);
    expect(items.first.originalName, 'hello.txt');

    // Restore back to original path
    final restoredPath = await service.restoreItem(
      items.first,
      fallbackRootPath: docsDir.path,
    );
    expect(
      restoredPath?.replaceAll('\\', '/'),
      sampleFile.path.replaceAll('\\', '/'),
    );
    expect(await sampleFile.exists(), isTrue);
    expect(await sampleFile.readAsString(), 'hello trash');
    expect(await service.loadManifest(now: baseTime), isEmpty);

    // Move again and verify 30-day auto-purge
    await service.moveToTrash([entry], now: baseTime);
    items = await service.loadManifest(now: baseTime.add(const Duration(days: 29)));
    expect(items.length, 1);
    items = await service.loadManifest(now: baseTime.add(const Duration(days: 31)));
    expect(items, isEmpty);

    // Empty bin
    final second = File('${docsDir.path}/second.txt')..writeAsStringSync('bye');
    await service.moveToTrash([
      FileEntry(
        path: second.path,
        name: 'second.txt',
        sizeBytes: 3,
        modifiedAt: baseTime,
        isDirectory: false,
      ),
    ]);
    expect(await service.emptyBin(), 1);
    expect(await service.loadManifest(), isEmpty);
  });
}
