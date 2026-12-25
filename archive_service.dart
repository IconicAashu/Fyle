import '../../domain/models/archive_models.dart';
import 'file_system_service.dart';
import 'native_platform_service.dart';

class ArchiveService {
  ArchiveService({
    required this._nativeService,
    FileSystemService? fileSystemService,
  }) : _fs = fileSystemService ?? const FileSystemService();

  final NativePlatformService _nativeService;
  final FileSystemService _fs;

  Stream<ArchiveProgress> get progressStream => _nativeService.zipProgressStream;

  static bool isZipFileName(String name) =>
      name.toLowerCase().endsWith('.zip');

  static String normalizeZipName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return 'Archive.zip';
    return trimmed.toLowerCase().endsWith('.zip') ? trimmed : '$trimmed.zip';
  }

  static String extractionFolderName(String zipFileName) {
    if (zipFileName.toLowerCase().endsWith('.zip') && zipFileName.length > 4) {
      return zipFileName.substring(0, zipFileName.length - 4);
    }
    return '${zipFileName}_extracted';
  }

  /// Validates that [entryName] cannot escape [destRoot] (Zip-Slip protection).
  static bool isSafeZipEntryPath(String destRoot, String entryName) {
    if (entryName.isEmpty) return false;
    final normalizedEntry = entryName.replaceAll('\\', '/');
    if (normalizedEntry.startsWith('/') ||
        RegExp(r'^[a-zA-Z]:').hasMatch(normalizedEntry)) {
      return false;
    }
    final stack = <String>[];
    for (final segment in normalizedEntry.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (stack.isEmpty) return false;
        stack.removeLast();
      } else {
        stack.add(segment);
      }
    }
    return stack.isNotEmpty || destRoot.isNotEmpty;
  }

  Future<List<ZipEntryInfo>> listContents(String zipPath) {
    return _nativeService.listZipEntries(zipPath);
  }

  Future<ZipOperationResult> compress({
    required List<String> sourcePaths,
    required String destinationDir,
    required String archiveName,
  }) async {
    final safeName = normalizeZipName(archiveName);
    final candidate = FileSystemService.joinPath(destinationDir, safeName);
    final destZipPath = await _fs.resolveConflictPath(
      candidate,
      isDirectory: false,
    );
    return _nativeService.zipEntries(
      sourcePaths: sourcePaths,
      destZipPath: destZipPath,
    );
  }

  Future<UnzipOperationResult> extractHere({
    required String zipPath,
    required String parentDir,
  }) {
    return _nativeService.unzipArchive(
      zipPath: zipPath,
      destDir: parentDir,
    );
  }

  Future<UnzipOperationResult> extractToFolder({
    required String zipPath,
    required String parentDir,
    required String zipFileName,
  }) async {
    final folderName = extractionFolderName(zipFileName);
    final candidate = FileSystemService.joinPath(parentDir, folderName);
    final destDir = await _fs.resolveConflictPath(
      candidate,
      isDirectory: true,
    );
    return _nativeService.unzipArchive(
      zipPath: zipPath,
      destDir: destDir,
    );
  }
}
