import '../../domain/models/browse_options.dart';
import '../../domain/models/file_category.dart';
import '../../domain/models/file_entry.dart';
import '../../domain/models/storage_info.dart';
import '../services/file_system_service.dart';
import '../services/native_platform_service.dart';

class StorageRepository {
  StorageRepository({
    required this._nativeService,
    FileSystemService? fileSystemService,
  }) : _fs = fileSystemService ?? const FileSystemService();

  final NativePlatformService _nativeService;
  final FileSystemService _fs;

  Future<EnvironmentPaths?> getEnvironmentPaths() =>
      _nativeService.getEnvironmentPaths();

  Future<StorageVolumeInfo> getStorageStats() =>
      _nativeService.getStorageStats();

  Future<List<CategorySummary>> getCategorySummaries() =>
      _nativeService.getCategorySummaries();

  Future<List<FileEntry>> getRecentFiles({int limit = 15}) =>
      _nativeService.getRecentFiles(limit: limit);

  Future<List<FileEntry>> getFilesByCategory(FileCategory category) =>
      _nativeService.getFilesByCategory(category);

  Future<List<FileEntry>> listDirectory(
    String path, {
    required bool showHidden,
    required SortField sortField,
    required SortDirection sortDirection,
  }) async {
    final raw = await _fs.listDirectory(path, showHidden: showHidden);
    return _fs.sortEntries(raw, field: sortField, direction: sortDirection);
  }

  List<FileEntry> sortEntries(
    List<FileEntry> entries, {
    required SortField sortField,
    required SortDirection sortDirection,
  }) {
    return _fs.sortEntries(entries, field: sortField, direction: sortDirection);
  }

  Future<List<FileEntry>> search(
    String query, {
    required String currentDirectory,
    required bool isGlobal,
    required bool showHidden,
    required SortField sortField,
    required SortDirection sortDirection,
  }) async {
    final raw = isGlobal
        ? await _nativeService.searchFilesGlobal(query, showHidden: showHidden)
        : await _fs.searchInDirectory(
            currentDirectory,
            query,
            showHidden: showHidden,
          );
    return _fs.sortEntries(raw, field: sortField, direction: sortDirection);
  }

  Future<FileEntry?> createFolder(String parentPath, String name) async {
    final created = await _fs.createFolder(parentPath, name);
    if (created != null) {
      await _nativeService.notifyMediaScan([created.path]);
    }
    return created;
  }

  Future<FileEntry> renameEntry(FileEntry entry, String newName) async {
    final renamed = await _fs.renameEntry(entry, newName);
    await _nativeService.notifyMediaScan([entry.path, renamed.path]);
    return renamed;
  }

  Future<OperationResult> deleteEntries(List<FileEntry> entries) async {
    final result = await _fs.deleteEntries(entries);
    if (result.affectedPaths.isNotEmpty) {
      await _nativeService.notifyMediaScan(result.affectedPaths);
    }
    return result;
  }

  Future<OperationResult> copyEntries(
    List<FileEntry> entries,
    String destinationDir,
  ) async {
    final result = await _fs.copyEntries(entries, destinationDir);
    if (result.affectedPaths.isNotEmpty) {
      await _nativeService.notifyMediaScan(result.affectedPaths);
    }
    return result;
  }

  Future<OperationResult> moveEntries(
    List<FileEntry> entries,
    String destinationDir,
  ) async {
    final result = await _fs.moveEntries(entries, destinationDir);
    if (result.affectedPaths.isNotEmpty) {
      await _nativeService.notifyMediaScan(result.affectedPaths);
    }
    return result;
  }

  Future<DirectoryStats> computeDirectoryStats(String path) =>
      _fs.computeDirectoryStats(path);

  Future<bool> openFile(String path) => _nativeService.openFile(path);

  Future<bool> shareFiles(List<FileEntry> entries) {
    final filePaths =
        entries.where((e) => !e.isDirectory).map((e) => e.path).toList();
    if (filePaths.isEmpty) return Future.value(false);
    return _nativeService.shareFiles(filePaths);
  }
}
