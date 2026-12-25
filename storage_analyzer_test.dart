import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/file_system_service.dart';
import 'package:fyle/data/services/sha256_helper.dart';
import 'package:fyle/data/services/storage_analyzer_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fyle_analyzer_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Sha256 matches FIPS 180-4 test vectors', () {
    expect(
      Sha256.hashBytes(utf8.encode('')),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      Sha256.hashBytes(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('scanDirect detects exact duplicates, large files, and empty folders safely',
      () async {
    final dupA = File(FileSystemService.joinPath(tempDir.path, 'copy1.bin'));
    final dupB = File(FileSystemService.joinPath(tempDir.path, 'copy2.bin'));
    final sameSizeDiff = File(FileSystemService.joinPath(tempDir.path, 'unique.bin'));

    await dupA.writeAsString('HelloDuplicatePayload12345');
    await dupB.writeAsString('HelloDuplicatePayload12345');
    await sameSizeDiff.writeAsString('DifferentPayloadValue99999');

    final big1 = File(FileSystemService.joinPath(tempDir.path, 'big1.dat'));
    final big2 = File(FileSystemService.joinPath(tempDir.path, 'big2.dat'));
    await big1.writeAsBytes(List<int>.filled(4096, 1));
    await big2.writeAsBytes(List<int>.filled(8192, 2));

    final emptyDir = Directory(FileSystemService.joinPath(tempDir.path, 'empty_dir'));
    await emptyDir.create();

    final protectedEmpty = Directory(
      FileSystemService.joinPath(tempDir.path, 'Android/data/com.example/cache'),
    );
    await protectedEmpty.create(recursive: true);

    final result = await StorageAnalyzerService.scanDirect(
      rootPath: tempDir.path,
      largeThresholdBytes: 4000,
    );

    // Large files sorted descending.
    expect(result.largeFiles.map((f) => f.name).toList(), ['big2.dat', 'big1.dat']);

    // Duplicate group finds ONLY the two exact SHA-256 matches, NOT sameSizeDiff.
    expect(result.duplicateGroups.length, 1);
    final group = result.duplicateGroups.first;
    expect(group.files.map((f) => f.name).toSet(), {'copy1.bin', 'copy2.bin'});
    expect(group.wastedBytes, 26);

    // Empty folder detection finds empty_dir and skips Android/data.
    final emptyNames = result.emptyFolders.map((d) => d.name).toSet();
    expect(emptyNames.contains('empty_dir'), isTrue);
    expect(emptyNames.contains('cache'), isFalse);
  });
}
