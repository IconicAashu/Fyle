class ZipEntryInfo {
  const ZipEntryInfo({
    required this.name,
    required this.sizeBytes,
    required this.compressedBytes,
    required this.isDirectory,
    required this.modifiedAt,
  });

  factory ZipEntryInfo.fromMap(Map<Object?, Object?> map) {
    final name = (map['name'] as String?) ?? '';
    final size = (map['sizeBytes'] as num?)?.toInt() ?? 0;
    final comp = (map['compressedBytes'] as num?)?.toInt() ?? 0;
    final isDir = (map['isDirectory'] as bool?) ?? false;
    final modMs = (map['modifiedMs'] as num?)?.toInt() ?? 0;
    return ZipEntryInfo(
      name: name,
      sizeBytes: size,
      compressedBytes: comp,
      isDirectory: isDir,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(modMs),
    );
  }

  final String name;
  final int sizeBytes;
  final int compressedBytes;
  final bool isDirectory;
  final DateTime modifiedAt;

  String get displayName {
    final trimmed = name.endsWith('/') && name.length > 1
        ? name.substring(0, name.length - 1)
        : name;
    final idx = trimmed.lastIndexOf('/');
    return idx >= 0 ? trimmed.substring(idx + 1) : trimmed;
  }

  int get depth {
    final trimmed = name.endsWith('/') && name.length > 1
        ? name.substring(0, name.length - 1)
        : name;
    return '/'.allMatches(trimmed).length;
  }
}

class ArchiveProgress {
  const ArchiveProgress({
    required this.operation,
    required this.currentName,
    required this.processed,
    required this.total,
    required this.bytesProcessed,
    required this.totalBytes,
  });

  factory ArchiveProgress.fromMap(Map<Object?, Object?> map) {
    return ArchiveProgress(
      operation: (map['operation'] as String?) ?? 'zip',
      currentName: (map['currentName'] as String?) ?? '',
      processed: (map['processed'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? 0,
      bytesProcessed: (map['bytesProcessed'] as num?)?.toInt() ?? 0,
      totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
    );
  }

  final String operation;
  final String currentName;
  final int processed;
  final int total;
  final int bytesProcessed;
  final int totalBytes;

  double get fraction {
    if (totalBytes > 0) {
      return (bytesProcessed / totalBytes).clamp(0.0, 1.0);
    }
    if (total > 0) {
      return (processed / total).clamp(0.0, 1.0);
    }
    return 0.0;
  }
}

class ZipOperationResult {
  const ZipOperationResult({
    required this.path,
    required this.entryCount,
    required this.sizeBytes,
  });

  final String path;
  final int entryCount;
  final int sizeBytes;
}

class UnzipOperationResult {
  const UnzipOperationResult({
    required this.destDir,
    required this.extractedCount,
  });

  final String destDir;
  final int extractedCount;
}
