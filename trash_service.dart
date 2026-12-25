import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../domain/models/browse_options.dart';
import '../../domain/models/file_entry.dart';
import '../../domain/models/trash_models.dart';
import 'file_system_service.dart';
import 'native_platform_service.dart';

class TrashService {
  TrashService({
    required this._nativeService,
    FileSystemService? fileSystemService,
  }) : _fs = fileSystemService ?? const FileSystemService();

  final NativePlatformService _nativeService;
  final FileSystemService _fs;

  Directory? _trashDir;
  File? _manifestFile;

  String get trashDirPath => _trashDir?.path ?? '';

  void configure({required String filesDir}) {
    if (filesDir.isEmpty) return;
    final dir = Directory(FileSystemService.joinPath(filesDir, 'trash'));
    _trashDir = dir;
    _manifestFile = File(FileSystemService.joinPath(dir.path, 'manifest.json'));
  }

  static String _randomHex(int byteLength) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _ensureTrashDir() async {
    final dir = _trashDir;
    if (dir == null) return;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final nomedia = File(FileSystemService.joinPath(dir.path, '.nomedia'));
    if (!await nomedia.exists()) {
      await nomedia.create();
    }
  }

  Future<List<TrashItem>> loadManifest({DateTime? now}) async {
    final file = _manifestFile;
    if (file == null || !await file.exists()) return const [];
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(TrashItem.fromJson)
          .toList();
      final checkTime = now ?? DateTime.now();
      final expired = items.where((i) => i.isExpiredAt(checkTime)).toList();
      if (expired.isNotEmpty) {
        for (final exp in expired) {
          await _deleteStoredPayload(exp);
        }
        items.removeWhere((i) => i.isExpiredAt(checkTime));
        await saveManifest(items);
      }
      items.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveManifest(List<TrashItem> items) async {
    await _ensureTrashDir();
    final file = _manifestFile;
    if (file == null) return;
    await file.writeAsString(
      jsonEncode(items.map((e) => e.toJson()).toList()),
      flush: true,
    );
  }

  Future<OperationResult> moveToTrash(
    List<FileEntry> entries, {
    DateTime? now,
  }) async {
    await _ensureTrashDir();
    final dir = _trashDir;
    if (dir == null) {
      return const OperationResult(
        successCount: 0,
        failureCount: 1,
        errorMessage: 'Recycle Bin storage not ready',
      );
    }

    final current = List<TrashItem>.of(await loadManifest(now: now));
    final removedPaths = <String>[];
    var success = 0;
    var failed = 0;
    String? lastError;
    final deletedAt = now ?? DateTime.now();

    for (final entry in entries) {
      try {
        final id = _randomHex(8);
        final storedName = 'tr_${_randomHex(12)}';
        final destPath = FileSystemService.joinPath(dir.path, storedName);
        var size = entry.sizeBytes;

        if (entry.isDirectory) {
          final srcDir = Directory(entry.path);
          if (!await srcDir.exists()) {
            failed++;
            continue;
          }
          final stats = await _fs.computeDirectoryStats(entry.path);
          size = stats.totalBytes;
          try {
            await srcDir.rename(destPath);
          } on FileSystemException {
            await _copyDirectory(srcDir, Directory(destPath));
            await srcDir.delete(recursive: true);
          }
        } else {
          final srcFile = File(entry.path);
          if (!await srcFile.exists()) {
            failed++;
            continue;
          }
          size = await srcFile.length();
          try {
            await srcFile.rename(destPath);
          } on FileSystemException {
            await srcFile.copy(destPath);
            await srcFile.delete();
          }
        }

        current.insert(
          0,
          TrashItem(
            id: id,
            storedName: storedName,
            originalName: entry.name,
            originalPath: entry.path,
            isDirectory: entry.isDirectory,
            sizeBytes: size,
            mimeType: entry.mimeType,
            deletedAt: deletedAt,
          ),
        );
        removedPaths.add(entry.path);
        success++;
      } on FileSystemException catch (e) {
        failed++;
        lastError = e.message;
      }
    }

    await saveManifest(current);
    if (removedPaths.isNotEmpty) {
      await _nativeService.notifyMediaScan(removedPaths);
    }
    return OperationResult(
      successCount: success,
      failureCount: failed,
      errorMessage: lastError,
      affectedPaths: removedPaths,
    );
  }

  Future<String?> restoreItem(
    TrashItem item, {
    required String fallbackRootPath,
  }) async {
    final dir = _trashDir;
    if (dir == null) return null;
    final storedPath = item.resolveStoredPath(dir.path);
    final storedType = await FileSystemEntity.type(
      storedPath,
      followLinks: false,
    );
    if (storedType == FileSystemEntityType.notFound) {
      await _removeFromManifest(item.id);
      return null;
    }

    var targetDir = item.originalParentPath;
    if (targetDir.isEmpty || !await Directory(targetDir).exists()) {
      targetDir = fallbackRootPath;
    }
    final candidate = FileSystemService.joinPath(targetDir, item.originalName);
    final destPath = await _fs.resolveConflictPath(
      candidate,
      isDirectory: item.isDirectory,
    );

    if (item.isDirectory) {
      final srcDir = Directory(storedPath);
      try {
        await srcDir.rename(destPath);
      } on FileSystemException {
        await _copyDirectory(srcDir, Directory(destPath));
        await srcDir.delete(recursive: true);
      }
    } else {
      final srcFile = File(storedPath);
      try {
        await srcFile.rename(destPath);
      } on FileSystemException {
        await srcFile.copy(destPath);
        await srcFile.delete();
      }
    }

    await _removeFromManifest(item.id);
    await _nativeService.notifyMediaScan([destPath]);
    return destPath;
  }

  Future<void> deletePermanently(TrashItem item) async {
    await _deleteStoredPayload(item);
    await _removeFromManifest(item.id);
  }

  Future<int> emptyBin() async {
    final items = await loadManifest();
    for (final item in items) {
      await _deleteStoredPayload(item);
    }
    await saveManifest(const []);
    return items.length;
  }

  Future<void> _removeFromManifest(String id) async {
    final current = List<TrashItem>.of(await loadManifest())
      ..removeWhere((e) => e.id == id);
    await saveManifest(current);
  }

  Future<void> _deleteStoredPayload(TrashItem item) async {
    final dir = _trashDir;
    if (dir == null) return;
    final storedPath = item.resolveStoredPath(dir.path);
    try {
      if (item.isDirectory) {
        final d = Directory(storedPath);
        if (await d.exists()) await d.delete(recursive: true);
      } else {
        final f = File(storedPath);
        if (await f.exists()) await f.delete();
      }
    } on FileSystemException {
      // Ignore missing payload.
    }
  }

  Future<void> _copyDirectory(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final nextPath = FileSystemService.joinPath(
        target.path,
        FileSystemService.baseName(entity.path),
      );
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(nextPath));
      } else if (entity is File) {
        await entity.copy(nextPath);
      }
    }
  }
}
