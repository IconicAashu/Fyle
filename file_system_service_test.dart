import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/file_system_service.dart';
import 'package:fyle/domain/models/browse_options.dart';
import 'package:fyle/domain/models/file_entry.dart';

void main() {
  const fs = FileSystemService();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fyle_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('createFolder, listDirectory, hidden filter, and rename', () async {
    final created = await fs.createFolder(tempDir.path, 'Docs');
    expect(created, isNotNull);
    expect(created!.isDirectory, isTrue);

    await File(FileSystemService.joinPath(tempDir.path, 'alpha.txt'))
        .writeAsString('hello');
    await File(FileSystemService.joinPath(tempDir.path, '.secret'))
        .writeAsString('hidden');

    final visible = await fs.listDirectory(tempDir.path, showHidden: false);
    expect(visible.map((e) => e.name).toSet(), {'Docs', 'alpha.txt'});

    final withHidden = await fs.listDirectory(tempDir.path, showHidden: true);
    expect(withHidden.map((e) => e.name).toSet(), {'Docs', 'alpha.txt', '.secret'});

    final fileEntry = visible.firstWhere((e) => e.name == 'alpha.txt');
    final renamed = await fs.renameEntry(fileEntry, 'beta.txt');
    expect(renamed.name, 'beta.txt');
    expect(await File(renamed.path).exists(), isTrue);
  });

  test('copy, move with conflict resolution, and delete', () async {
    final srcDir = await Directory(FileSystemService.joinPath(tempDir.path, 'src')).create();
    final dstDir = await Directory(FileSystemService.joinPath(tempDir.path, 'dst')).create();
    final file = await File(FileSystemService.joinPath(srcDir.path, 'note.txt'))
        .writeAsString('content');

    final entry = FileEntry(
      path: file.path,
      name: 'note.txt',
      sizeBytes: 7,
      modifiedAt: DateTime.now(),
      isDirectory: false,
    );

    final copy1 = await fs.copyEntries([entry], dstDir.path);
    expect(copy1.successCount, 1);
    final copy2 = await fs.copyEntries([entry], dstDir.path);
    expect(copy2.successCount, 1);

    final dstItems = await fs.listDirectory(dstDir.path);
    expect(dstItems.map((e) => e.name).toSet(), {'note.txt', 'note (1).txt'});

    final moveRes = await fs.moveEntries([entry], dstDir.path);
    expect(moveRes.successCount, 1);
    expect(await file.exists(), isFalse);

    final afterMove = await fs.listDirectory(dstDir.path);
    expect(afterMove.length, 3);

    final delRes = await fs.deleteEntries(afterMove);
    expect(delRes.successCount, 3);
    expect(delRes.failureCount, 0);
  });

  test('sortEntries keeps directories first and sorts by size/name', () {
    final now = DateTime.now();
    final entries = [
      FileEntry(path: '/a/z.txt', name: 'z.txt', sizeBytes: 100, modifiedAt: now, isDirectory: false),
      FileEntry(path: '/a/b.png', name: 'b.png', sizeBytes: 500, modifiedAt: now, isDirectory: false),
      FileEntry(path: '/a/folder', name: 'folder', sizeBytes: 0, modifiedAt: now, isDirectory: true),
    ];

    final byName = fs.sortEntries(
      entries,
      field: SortField.name,
      direction: SortDirection.ascending,
    );
    expect(byName.map((e) => e.name).toList(), ['folder', 'b.png', 'z.txt']);

    final bySizeDesc = fs.sortEntries(
      entries,
      field: SortField.size,
      direction: SortDirection.descending,
    );
    expect(bySizeDesc.map((e) => e.name).toList(), ['folder', 'b.png', 'z.txt']);
  });
}
