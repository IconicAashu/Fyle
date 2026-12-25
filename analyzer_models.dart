import 'file_entry.dart';

class DuplicateGroup {
  const DuplicateGroup({
    required this.hash,
    required this.fileSizeBytes,
    required this.files,
  });

  final String hash;
  final int fileSizeBytes;
  final List<FileEntry> files;

  int get wastedBytes =>
      files.length > 1 ? fileSizeBytes * (files.length - 1) : 0;
}

class StorageScanProgress {
  const StorageScanProgress({
    required this.phase,
    required this.filesScanned,
    required this.foldersScanned,
    this.currentPath = '',
  });

  final String phase;
  final int filesScanned;
  final int foldersScanned;
  final String currentPath;
}

class StorageScanResult {
  const StorageScanResult({
    required this.largeFiles,
    required this.duplicateGroups,
    required this.emptyFolders,
    required this.filesScanned,
    required this.foldersScanned,
    required this.elapsed,
  });

  const StorageScanResult.empty()
      : largeFiles = const [],
        duplicateGroups = const [],
        emptyFolders = const [],
        filesScanned = 0,
        foldersScanned = 0,
        elapsed = Duration.zero;

  final List<FileEntry> largeFiles;
  final List<DuplicateGroup> duplicateGroups;
  final List<FileEntry> emptyFolders;
  final int filesScanned;
  final int foldersScanned;
  final Duration elapsed;

  int get totalDuplicateWastedBytes =>
      duplicateGroups.fold<int>(0, (sum, g) => sum + g.wastedBytes);
}
