import 'file_category.dart';

class StorageVolumeInfo {
  const StorageVolumeInfo({
    required this.totalBytes,
    required this.usedBytes,
    required this.freeBytes,
  });

  const StorageVolumeInfo.empty()
      : totalBytes = 0,
        usedBytes = 0,
        freeBytes = 0;

  factory StorageVolumeInfo.fromMap(Map<Object?, Object?> map) {
    final total = (map['totalBytes'] as num?)?.toInt() ?? 0;
    final free = (map['freeBytes'] as num?)?.toInt() ?? 0;
    final used = (map['usedBytes'] as num?)?.toInt() ?? (total - free).clamp(0, total);
    return StorageVolumeInfo(
      totalBytes: total,
      usedBytes: used,
      freeBytes: free,
    );
  }

  final int totalBytes;
  final int usedBytes;
  final int freeBytes;

  double get usedFraction {
    if (totalBytes <= 0) return 0;
    return (usedBytes / totalBytes).clamp(0.0, 1.0);
  }
}

class CategorySummary {
  const CategorySummary({
    required this.category,
    required this.count,
    required this.totalBytes,
  });

  final FileCategory category;
  final int count;
  final int totalBytes;
}

class DirectoryStats {
  const DirectoryStats({
    required this.fileCount,
    required this.folderCount,
    required this.totalBytes,
  });

  final int fileCount;
  final int folderCount;
  final int totalBytes;
}
