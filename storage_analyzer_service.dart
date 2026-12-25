import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../domain/models/analyzer_models.dart';
import '../../domain/models/file_entry.dart';
import 'file_system_service.dart';
import 'sha256_helper.dart';

class StorageAnalyzerService {
  const StorageAnalyzerService();

  static const int minLargeFileThresholdBytes = 50 * 1000 * 1000; // 50 MB

  static bool isProtectedSystemPath(String path) {
    final normalized = path.replaceAll('\\', '/').toLowerCase();
    return normalized.contains('/android/data') ||
        normalized.contains('/android/obb') ||
        normalized.contains('/.trash') ||
        normalized.endsWith('/android');
  }

  /// Runs a full background scan inside a dedicated Dart Isolate.
  Future<StorageScanResult> scanInBackground({
    required String rootPath,
    int largeThresholdBytes = minLargeFileThresholdBytes,
    void Function(StorageScanProgress progress)? onProgress,
  }) async {
    final receivePort = ReceivePort();
    final completer = Completer<StorageScanResult>();

    final sub = receivePort.listen((message) {
      if (message is Map<String, Object?>) {
        final type = message['type'];
        if (type == 'progress') {
          onProgress?.call(
            StorageScanProgress(
              phase: (message['phase'] as String?) ?? 'Scanning…',
              filesScanned: (message['files'] as int?) ?? 0,
              foldersScanned: (message['folders'] as int?) ?? 0,
              currentPath: (message['path'] as String?) ?? '',
            ),
          );
        } else if (type == 'done') {
          completer.complete(message['result'] as StorageScanResult);
        } else if (type == 'error') {
          completer.completeError(
            Exception(message['message'] ?? 'Scan failed'),
          );
        }
      }
    });

    await Isolate.spawn(
      _isolateEntry,
      _ScanParams(
        sendPort: receivePort.sendPort,
        rootPath: rootPath,
        largeThresholdBytes: largeThresholdBytes,
      ),
    );

    try {
      return await completer.future;
    } finally {
      await sub.cancel();
      receivePort.close();
    }
  }

  /// Direct async scan (also used by unit tests and inside the Isolate).
  static Future<StorageScanResult> scanDirect({
    required String rootPath,
    int largeThresholdBytes = minLargeFileThresholdBytes,
    void Function(String phase, int files, int folders, String currentPath)?
        onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final largeFiles = <FileEntry>[];
    final sizeBuckets = <int, List<FileEntry>>{};
    final emptyFolders = <FileEntry>[];

    var filesScanned = 0;
    var foldersScanned = 0;

    final rootNormalized = _normalize(rootPath);

    Future<bool> walk(Directory dir) async {
      final dirPath = _normalize(dir.path);
      if (dirPath != rootNormalized && isProtectedSystemPath(dirPath)) {
        return true; // Treat protected dirs as non-empty so we never touch them.
      }

      foldersScanned++;
      if (foldersScanned % 25 == 0) {
        onProgress?.call('Scanning storage', filesScanned, foldersScanned, dirPath);
      }

      var hasAnyContent = false;
      DateTime? dirModified;

      try {
        final entities = await dir.list(followLinks: false).toList();
        if (entities.isEmpty) {
          if (dirPath != rootNormalized) {
            final stat = await dir.stat();
            emptyFolders.add(
              FileEntry(
                path: dir.path,
                name: FileSystemService.baseName(dir.path),
                sizeBytes: 0,
                modifiedAt: stat.modified,
                isDirectory: true,
              ),
            );
          }
          return false;
        }

        for (final entity in entities) {
          final name = FileSystemService.baseName(entity.path);
          final stat = await entity.stat();
          if (stat.type == FileSystemEntityType.directory) {
            if (isProtectedSystemPath(entity.path)) {
              hasAnyContent = true;
              continue;
            }
            final childHasContent = await walk(Directory(entity.path));
            if (childHasContent) hasAnyContent = true;
          } else if (stat.type == FileSystemEntityType.file) {
            hasAnyContent = true;
            filesScanned++;
            final entry = FileEntry(
              path: entity.path,
              name: name,
              sizeBytes: stat.size,
              modifiedAt: stat.modified,
              isDirectory: false,
            );
            if (stat.size >= largeThresholdBytes) {
              largeFiles.add(entry);
            }
            if (stat.size > 0 && !name.startsWith('.')) {
              sizeBuckets.putIfAbsent(stat.size, () => []).add(entry);
            }
          } else {
            hasAnyContent = true;
          }
        }
        if (!hasAnyContent && dirPath != rootNormalized) {
          dirModified = (await dir.stat()).modified;
          emptyFolders.add(
            FileEntry(
              path: dir.path,
              name: FileSystemService.baseName(dir.path),
              sizeBytes: 0,
              modifiedAt: dirModified,
              isDirectory: true,
            ),
          );
        }
      } on FileSystemException {
        return true; // Unreadable directory — treat safely as non-empty.
      }
      return hasAnyContent;
    }

    final rootDir = Directory(rootPath);
    if (await rootDir.exists()) {
      await walk(rootDir);
    }

    largeFiles.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));

    // Pass 2: Fast 2-stage duplicate detection (partial hash -> full SHA-256).
    final candidateGroups =
        sizeBuckets.values.where((list) => list.length > 1).toList();
    final duplicateGroups = <DuplicateGroup>[];

    var hashedCandidates = 0;
    for (final sizeGroup in candidateGroups) {
      final partialBuckets = <String, List<FileEntry>>{};
      for (final entry in sizeGroup) {
        hashedCandidates++;
        if (hashedCandidates % 15 == 0) {
          onProgress?.call('Comparing duplicates', filesScanned, foldersScanned, entry.name);
        }
        try {
          final partial =
              await Sha256.hashFilePartial(File(entry.path), entry.sizeBytes);
          partialBuckets.putIfAbsent(partial, () => []).add(entry);
        } on FileSystemException {
          continue;
        }
      }

      for (final partialGroup in partialBuckets.values) {
        if (partialGroup.length < 2) continue;
        final fullBuckets = <String, List<FileEntry>>{};
        for (final entry in partialGroup) {
          try {
            final fullHash = await Sha256.hashFileFull(File(entry.path));
            fullBuckets.putIfAbsent(fullHash, () => []).add(entry);
          } on FileSystemException {
            continue;
          }
        }
        for (final kv in fullBuckets.entries) {
          if (kv.value.length > 1) {
            final sorted = List<FileEntry>.of(kv.value)
              ..sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
            duplicateGroups.add(
              DuplicateGroup(
                hash: kv.key,
                fileSizeBytes: sorted.first.sizeBytes,
                files: sorted,
              ),
            );
          }
        }
      }
    }

    duplicateGroups.sort((a, b) => b.wastedBytes.compareTo(a.wastedBytes));
    emptyFolders.sort((a, b) => a.path.compareTo(b.path));
    sw.stop();

    return StorageScanResult(
      largeFiles: largeFiles,
      duplicateGroups: duplicateGroups,
      emptyFolders: emptyFolders,
      filesScanned: filesScanned,
      foldersScanned: foldersScanned,
      elapsed: sw.elapsed,
    );
  }

  static String _normalize(String p) {
    final clean = p.replaceAll('\\', '/');
    return (clean.endsWith('/') && clean.length > 1)
        ? clean.substring(0, clean.length - 1)
        : clean;
  }

  static Future<void> _isolateEntry(_ScanParams params) async {
    try {
      final result = await scanDirect(
        rootPath: params.rootPath,
        largeThresholdBytes: params.largeThresholdBytes,
        onProgress: (phase, files, folders, path) {
          params.sendPort.send({
            'type': 'progress',
            'phase': phase,
            'files': files,
            'folders': folders,
            'path': path,
          });
        },
      );
      params.sendPort.send({
        'type': 'done',
        'result': result,
      });
    } catch (e) {
      params.sendPort.send({
        'type': 'error',
        'message': e.toString(),
      });
    }
  }
}

class _ScanParams {
  const _ScanParams({
    required this.sendPort,
    required this.rootPath,
    required this.largeThresholdBytes,
  });

  final SendPort sendPort;
  final String rootPath;
  final int largeThresholdBytes;
}
