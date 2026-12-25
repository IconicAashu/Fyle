import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/domain/models/app_preferences.dart';
import 'package:fyle/domain/models/browse_options.dart';
import 'package:fyle/domain/models/file_category.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/ui/core/utils/formatters.dart';

void main() {
  test('FileCategory classifies common extensions accurately', () {
    expect(FileCategory.fromExtensionAndMime('jpg', ''), FileCategory.images);
    expect(FileCategory.fromExtensionAndMime('mp4', ''), FileCategory.videos);
    expect(FileCategory.fromExtensionAndMime('flac', ''), FileCategory.audio);
    expect(FileCategory.fromExtensionAndMime('pdf', ''), FileCategory.documents);
    expect(FileCategory.fromExtensionAndMime('apk', ''), FileCategory.apks);
    expect(FileCategory.fromExtensionAndMime('zip', ''), FileCategory.archives);
    expect(FileCategory.fromExtensionAndMime('bin', ''), isNull);
  });

  test('FileEntry thumbnailKind identifies images, videos, and APKs', () {
    final now = DateTime.now();
    expect(
      FileEntry(path: '/a.jpg', name: 'a.jpg', sizeBytes: 10, modifiedAt: now, isDirectory: false).thumbnailKind,
      'image',
    );
    expect(
      FileEntry(path: '/a.mp4', name: 'a.mp4', sizeBytes: 10, modifiedAt: now, isDirectory: false).thumbnailKind,
      'video',
    );
    expect(
      FileEntry(path: '/a.apk', name: 'a.apk', sizeBytes: 10, modifiedAt: now, isDirectory: false).thumbnailKind,
      'apk',
    );
    expect(
      FileEntry(path: '/a.pdf', name: 'a.pdf', sizeBytes: 10, modifiedAt: now, isDirectory: false).thumbnailKind,
      isNull,
    );
  });

  test('AppPreferences round-trips through JSON', () {
    const original = AppPreferences(
      viewMode: ViewMode.grid,
      sortField: SortField.size,
      sortDirection: SortDirection.descending,
      showHidden: true,
    );
    final decoded = AppPreferences.fromJson(original.toJson());
    expect(decoded.viewMode, ViewMode.grid);
    expect(decoded.sortField, SortField.size);
    expect(decoded.sortDirection, SortDirection.descending);
    expect(decoded.showHidden, isTrue);
  });

  test('FyleFormatters formats bytes and counts cleanly', () {
    expect(FyleFormatters.formatBytes(0), '0 B');
    expect(FyleFormatters.formatBytes(512), '512 B');
    expect(FyleFormatters.formatBytes(1500), '1.5 KB');
    expect(FyleFormatters.formatBytes(2500000000), '2.5 GB');
    expect(FyleFormatters.formatCount(1, 'item'), '1 item');
    expect(FyleFormatters.formatCount(4, 'item'), '4 items');
  });
}
