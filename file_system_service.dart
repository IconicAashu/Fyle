import 'dart:io';

import '../../domain/models/browse_options.dart';
import '../../domain/models/file_entry.dart';
import '../../domain/models/storage_info.dart';

class FileSystemService {
  const FileSystemService();

  static String joinPath(String parent, String child) {
    final sep = parent.contains('\\') && !parent.contains('/') ? '\\' : '/';
    final cleanParent = (parent.endsWith('/') || parent.endsWith('\\')) &&
            parent.length > 1
        ? parent.substring(0, parent.length - 1)
        : parent;
    return '$cleanParent$sep$child';
  }

  static String baseName(String path) {
    final trimmed = (path.endsWith('/') || path.endsWith('\\')) &&
            path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final slash = trimmed.lastIndexOf('/');
    final backslash = trimmed.lastIndexOf('\\');
    final idx = slash > backslash ? slash : backslash;
    if (idx < 0) return trimmed;
    return trimmed.substring(idx + 1);
  }

  Future<List<FileEntry>> listDirectory(
    String path, {
    bool showHidden = false,
  }) async {
    final dir = Directory(path);
    if (!await dir.exists()) return const [];

    final entries = <FileEntry>[];
    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = baseName(entity.path);
        if (!showHidden && name.startsWith('.')) continue;

        final stat = await entity.stat();
        final isDir = stat.type == FileSystemEntityType.directory;
        entries.add(
          FileEntry(
            path: entity.path,
            name: name,
            sizeBytes: isDir ? 0 : stat.size,
            modifiedAt: stat.modified,
            isDirectory: isDir,
          ),
        );
      }
    } on FileSystemException {
      // Unreadable directories (e.g. Android/data on strict scopes) return partial or empty.
    }
    return entries;
  }

  Future<List<FileEntry>> searchInDirectory(
    String rootPath,
    String query, {
    bool showHidden = false,
    int limit = 200,
  }) async {
    final lowerQuery = query.trim().toLowerCase();
    if (lowerQuery.isEmpty) return const [];

    final results = <FileEntry>[];
    final queue = <Directory>[Directory(rootPath)];
    var scanned = 0;
    const maxScanned = 12000;

    while (queue.isNotEmpty && results.length < limit && scanned < maxScanned) {
      final current = queue.removeAt(0);
      try {
        await for (final entity in current.list(followLinks: false)) {
          scanned++;
          if (scanned > maxScanned || results.length >= limit) break;
          final name = baseName(entity.path);
          if (!showHidden && name.startsWith('.')) continue;

          final stat = await entity.stat();
          final isDir = stat.type == FileSystemEntityType.directory;
          if (name.toLowerCase().contains(lowerQuery)) {
            results.add(
              FileEntry(
                path: entity.path,
                name: name,
                sizeBytes: isDir ? 0 : stat.size,
                modifiedAt: stat.modified,
                isDirectory: isDir,
              ),
            );
          }
          if (isDir) {
            queue.add(Directory(entity.path));
          }
        }
      } on FileSystemException {
        continue;
      }
    }
    return results;
  }

  List<FileEntry> sortEntries(
    List<FileEntry> entries, {
    required SortField field,
    required SortDirection direction,
  }) {
    final sorted = List<FileEntry>.of(entries);
    sorted.sort((a, b) {
      // Directories always come first in Browse.
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      int cmp;
      switch (field) {
        case SortField.name:
          cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case SortField.date:
          cmp = a.modifiedAt.compareTo(b.modifiedAt);
        case SortField.size:
          cmp = a.sizeBytes.compareTo(b.sizeBytes);
        case SortField.type:
          final extCmp = a.extension.compareTo(b.extension);
          cmp = extCmp != 0
              ? extCmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
      return direction == SortDirection.ascending ? cmp : -cmp;
    });
    return sorted;
  }

  Future<FileEntry?> createFolder(String parentPath, String folderName) async {
    final trimmed = folderName.trim();
    if (trimmed.isEmpty || trimmed.contains('/')) {
      throw const FileSystemException('Invalid folder name');
    }
    final targetPath = joinPath(parentPath, trimmed);
    final dir = Directory(targetPath);
    if (await dir.exists()) {
      throw const FileSystemException('A folder with this name already exists');
    }
    await dir.create(recursive: true);
    final stat = await dir.stat();
    return FileEntry(
      path: dir.path,
      name: trimmed,
      sizeBytes: 0,
      modifiedAt: stat.modified,
      isDirectory: true,
    );
  }

  Future<FileEntry> renameEntry(FileEntry entry, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed.contains('/')) {
      throw const FileSystemException('Invalid name');
    }
    final targetPath = joinPath(entry.parentPath, trimmed);
    if (targetPath == entry.path) return entry;

    if (await FileSystemEntity.type(targetPath, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FileSystemException('An item with this name already exists');
    }

    final renamed = entry.isDirectory
        ? await Directory(entry.path).rename(targetPath)
        : await File(entry.path).rename(targetPath);
    final stat = await renamed.stat();
    return FileEntry(
      path: renamed.path,
      name: trimmed,
      sizeBytes: entry.isDirectory ? 0 : stat.size,
      modifiedAt: stat.modified,
      isDirectory: entry.isDirectory,
      mimeType: entry.mimeType,
    );
  }

  Future<OperationResult> deleteEntries(List<FileEntry> entries) async {
    var success = 0;
    var failed = 0;
    String? lastError;
    final affected = <String>[];

    for (final entry in entries) {
      try {
        if (entry.isDirectory) {
          await Directory(entry.path).delete(recursive: true);
        } else {
          await File(entry.path).delete();
        }
        affected.add(entry.path);
        success++;
      } on FileSystemException catch (e) {
        failed++;
        lastError = e.message;
      }
    }
    return OperationResult(
      successCount: success,
      failureCount: failed,
      errorMessage: lastError,
      affectedPaths: affected,
    );
  }

  Future<OperationResult> copyEntries(
    List<FileEntry> entries,
    String destinationDir,
  ) async {
    var success = 0;
    var failed = 0;
    String? lastError;
    final affected = <String>[];

    for (final entry in entries) {
      try {
        final destPath = await resolveConflictPath(
          joinPath(destinationDir, entry.name),
          isDirectory: entry.isDirectory,
        );
        if (entry.isDirectory) {
          if (_isSameOrSubdirectory(entry.path, destinationDir)) {
            failed++;
            lastError = 'Cannot copy a folder into itself';
            continue;
          }
          await _copyDirectoryRecursive(Directory(entry.path), Directory(destPath));
        } else {
          await File(entry.path).copy(destPath);
        }
        affected.add(destPath);
        success++;
      } on FileSystemException catch (e) {
        failed++;
        lastError = e.message;
      }
    }
    return OperationResult(
      successCount: success,
      failureCount: failed,
      errorMessage: lastError,
      affectedPaths: affected,
    );
  }

  Future<OperationResult> moveEntries(
    List<FileEntry> entries,
    String destinationDir,
  ) async {
    var success = 0;
    var failed = 0;
    String? lastError;
    final affected = <String>[];

    for (final entry in entries) {
      try {
        if (entry.parentPath == destinationDir) {
          continue;
        }
        if (entry.isDirectory && _isSameOrSubdirectory(entry.path, destinationDir)) {
          failed++;
          lastError = 'Cannot move a folder into itself';
          continue;
        }
        final destPath = await resolveConflictPath(
          joinPath(destinationDir, entry.name),
          isDirectory: entry.isDirectory,
        );
        try {
          if (entry.isDirectory) {
            await Directory(entry.path).rename(destPath);
          } else {
            await File(entry.path).rename(destPath);
          }
        } on FileSystemException {
          // Cross-volume fallback: copy then delete.
          if (entry.isDirectory) {
            await _copyDirectoryRecursive(Directory(entry.path), Directory(destPath));
            await Directory(entry.path).delete(recursive: true);
          } else {
            await File(entry.path).copy(destPath);
            await File(entry.path).delete();
          }
        }
        affected.add(entry.path);
        affected.add(destPath);
        success++;
      } on FileSystemException catch (e) {
        failed++;
        lastError = e.message;
      }
    }
    return OperationResult(
      successCount: success,
      failureCount: failed,
      errorMessage: lastError,
      affectedPaths: affected,
    );
  }

  Future<DirectoryStats> computeDirectoryStats(String path) async {
    var files = 0;
    var folders = 0;
    var totalBytes = 0;
    final queue = <Directory>[Directory(path)];

    while (queue.isNotEmpty) {
      final dir = queue.removeAt(0);
      try {
        await for (final entity in dir.list(followLinks: false)) {
          final stat = await entity.stat();
          if (stat.type == FileSystemEntityType.directory) {
            folders++;
            queue.add(Directory(entity.path));
          } else if (stat.type == FileSystemEntityType.file) {
            files++;
            totalBytes += stat.size;
          }
        }
      } on FileSystemException {
        continue;
      }
    }
    return DirectoryStats(
      fileCount: files,
      folderCount: folders,
      totalBytes: totalBytes,
    );
  }

  Future<String> resolveConflictPath(
    String candidatePath, {
    required bool isDirectory,
  }) async {
    if (await FileSystemEntity.type(candidatePath, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return candidatePath;
    }
    final name = baseName(candidatePath);
    final slash = candidatePath.lastIndexOf('/');
    final backslash = candidatePath.lastIndexOf('\\');
    final sepIdx = slash > backslash ? slash : backslash;
    final parent = sepIdx <= 0 ? '/' : candidatePath.substring(0, sepIdx);
    final dot = isDirectory ? -1 : name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';

    var counter = 1;
    while (counter < 1000) {
      final next = joinPath(parent, '$stem ($counter)$ext');
      if (await FileSystemEntity.type(next, followLinks: false) ==
          FileSystemEntityType.notFound) {
        return next;
      }
      counter++;
    }
    return joinPath(parent, '${stem}_${DateTime.now().millisecondsSinceEpoch}$ext');
  }

  bool _isSameOrSubdirectory(String sourceDir, String destDir) {
    final src = sourceDir.endsWith('/') ? sourceDir : '$sourceDir/';
    final dst = destDir.endsWith('/') ? destDir : '$destDir/';
    return dst.startsWith(src);
  }

  Future<void> _copyDirectoryRecursive(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final nextPath = joinPath(target.path, baseName(entity.path));
      if (entity is Directory) {
        await _copyDirectoryRecursive(entity, Directory(nextPath));
      } else if (entity is File) {
        await entity.copy(nextPath);
      }
    }
  }
}
