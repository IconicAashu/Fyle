import '../../data/services/file_system_service.dart';
import 'file_entry.dart';

class TrashItem {
  const TrashItem({
    required this.id,
    required this.storedName,
    required this.originalName,
    required this.originalPath,
    required this.isDirectory,
    required this.sizeBytes,
    required this.mimeType,
    required this.deletedAt,
  });

  static const Duration retentionPeriod = Duration(days: 30);

  factory TrashItem.fromJson(Map<String, dynamic> json) {
    final deletedMs = (json['deletedAtMs'] as num?)?.toInt() ?? 0;
    return TrashItem(
      id: (json['id'] as String?) ?? '',
      storedName: (json['storedName'] as String?) ?? '',
      originalName: (json['originalName'] as String?) ?? 'Item',
      originalPath: (json['originalPath'] as String?) ?? '',
      isDirectory: (json['isDirectory'] as bool?) ?? false,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      mimeType: (json['mimeType'] as String?) ?? '',
      deletedAt: DateTime.fromMillisecondsSinceEpoch(deletedMs),
    );
  }

  final String id;
  final String storedName;
  final String originalName;
  final String originalPath;
  final bool isDirectory;
  final int sizeBytes;
  final String mimeType;
  final DateTime deletedAt;

  String get originalParentPath {
    final normalized = originalPath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '';
    return normalized.substring(0, idx);
  }

  bool isExpiredAt(DateTime now) =>
      now.difference(deletedAt) >= retentionPeriod;

  int daysRemainingAt(DateTime now) {
    final remaining = retentionPeriod - now.difference(deletedAt);
    if (remaining.isNegative) return 0;
    return remaining.inDays.clamp(0, 30);
  }

  FileEntry toFileEntry(String storedPath) => FileEntry(
        path: storedPath,
        name: originalName,
        sizeBytes: sizeBytes,
        modifiedAt: deletedAt,
        isDirectory: isDirectory,
        mimeType: mimeType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'storedName': storedName,
        'originalName': originalName,
        'originalPath': originalPath,
        'isDirectory': isDirectory,
        'sizeBytes': sizeBytes,
        'mimeType': mimeType,
        'deletedAtMs': deletedAt.millisecondsSinceEpoch,
      };

  String resolveStoredPath(String trashDirPath) =>
      FileSystemService.joinPath(trashDirPath, storedName);
}
