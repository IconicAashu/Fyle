import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/archive_service.dart';
import 'package:fyle/domain/models/archive_models.dart';

void main() {
  test('ArchiveService normalizes zip names and extraction folders', () {
    expect(ArchiveService.isZipFileName('backup.ZIP'), isTrue);
    expect(ArchiveService.isZipFileName('photo.jpg'), isFalse);
    expect(ArchiveService.normalizeZipName('photos'), 'photos.zip');
    expect(ArchiveService.normalizeZipName('photos.zip'), 'photos.zip');
    expect(ArchiveService.normalizeZipName('   '), 'Archive.zip');
    expect(ArchiveService.extractionFolderName('docs.zip'), 'docs');
  });

  test('isSafeZipEntryPath blocks Zip-Slip traversal attempts', () {
    const dest = '/storage/emulated/0/Download/out';
    expect(ArchiveService.isSafeZipEntryPath(dest, 'readme.txt'), isTrue);
    expect(ArchiveService.isSafeZipEntryPath(dest, 'nested/dir/file.png'), isTrue);
    expect(ArchiveService.isSafeZipEntryPath(dest, 'a/../b.txt'), isTrue);

    expect(ArchiveService.isSafeZipEntryPath(dest, '../evil.txt'), isFalse);
    expect(ArchiveService.isSafeZipEntryPath(dest, 'nested/../../evil.txt'), isFalse);
    expect(ArchiveService.isSafeZipEntryPath(dest, '/etc/passwd'), isFalse);
    expect(ArchiveService.isSafeZipEntryPath(dest, r'..\..\Windows\System32\x.dll'), isFalse);
    expect(ArchiveService.isSafeZipEntryPath(dest, 'C:/evil.txt'), isFalse);
    expect(ArchiveService.isSafeZipEntryPath(dest, ''), isFalse);
  });

  test('ZipEntryInfo and ArchiveProgress parse and calculate cleanly', () {
    final entry = ZipEntryInfo.fromMap({
      'name': 'folder/sub/report.pdf',
      'sizeBytes': 4096,
      'compressedBytes': 2048,
      'isDirectory': false,
      'modifiedMs': 1700000000000,
    });
    expect(entry.displayName, 'report.pdf');
    expect(entry.depth, 2);

    final progress = ArchiveProgress.fromMap({
      'operation': 'zip',
      'currentName': 'report.pdf',
      'processed': 1,
      'total': 4,
      'bytesProcessed': 500,
      'totalBytes': 1000,
    });
    expect(progress.fraction, closeTo(0.5, 0.001));
  });
}
