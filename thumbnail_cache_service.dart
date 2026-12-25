import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/file_entry.dart';
import 'native_platform_service.dart';

class ThumbnailCacheService {
  ThumbnailCacheService({
    required this._nativeService,
    this.maxMemoryEntries = 200,
    this.maxConcurrentRequests = 4,
  });

  final NativePlatformService _nativeService;
  final int maxMemoryEntries;
  final int maxConcurrentRequests;

  final LinkedHashMap<String, Uint8List> _memoryCache = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _inFlight = {};
  final Queue<Completer<void>> _waitQueue = Queue();

  Directory? _diskCacheDir;
  int _activeRequests = 0;

  void configureDiskCache(String cacheDirPath) {
    if (cacheDirPath.isEmpty) return;
    _diskCacheDir = Directory('$cacheDirPath/fyle_thumbs');
  }

  Uint8List? getCachedMemory(FileEntry entry, {int size = 256}) {
    final key = _hashKey('v2_${entry.thumbnailCacheKey}_$size');
    final value = _memoryCache.remove(key);
    if (value != null) {
      _memoryCache[key] = value;
    }
    return value;
  }

  Future<Uint8List?> getThumbnail(FileEntry entry, {int size = 256}) {
    final kind = entry.thumbnailKind;
    if (kind == null) return Future.value(null);

    final key = _hashKey('v2_${entry.thumbnailCacheKey}_$size');
    final memHit = _memoryCache.remove(key);
    if (memHit != null) {
      _memoryCache[key] = memHit;
      return Future.value(memHit);
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _loadWithThrottle(entry, kind, key, size).whenComplete(() {
      _inFlight.remove(key);
    });
    _inFlight[key] = future;
    return future;
  }

  Future<Uint8List?> _loadWithThrottle(
    FileEntry entry,
    String kind,
    String key,
    int size,
  ) async {
    final diskBytes = await _readFromDisk(key);
    if (diskBytes != null && diskBytes.isNotEmpty) {
      _putMemory(key, diskBytes);
      return diskBytes;
    }

    await _acquireSlot();
    try {
      final bytes = await _nativeService.getThumbnail(
        path: entry.path,
        kind: kind,
        size: size,
      );
      if (bytes != null && bytes.isNotEmpty) {
        _putMemory(key, bytes);
        _writeToDisk(key, bytes);
      }
      return bytes;
    } finally {
      _releaseSlot();
    }
  }

  Future<void> _acquireSlot() async {
    while (_activeRequests >= maxConcurrentRequests) {
      final completer = Completer<void>();
      _waitQueue.add(completer);
      await completer.future;
    }
    _activeRequests++;
  }

  void _releaseSlot() {
    _activeRequests = (_activeRequests - 1).clamp(0, maxConcurrentRequests);
    if (_waitQueue.isNotEmpty) {
      final next = _waitQueue.removeFirst();
      if (!next.isCompleted) next.complete();
    }
  }

  void _putMemory(String key, Uint8List bytes) {
    _memoryCache.remove(key);
    _memoryCache[key] = bytes;
    while (_memoryCache.length > maxMemoryEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  Future<Uint8List?> _readFromDisk(String key) async {
    final dir = _diskCacheDir;
    if (dir == null) return null;
    try {
      final file = File('${dir.path}/$key.thumb');
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } on FileSystemException {
      return null;
    }
    return null;
  }

  void _writeToDisk(String key, Uint8List bytes) {
    final dir = _diskCacheDir;
    if (dir == null) return;
    Future<void>(() async {
      try {
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final file = File('${dir.path}/$key.thumb');
        await file.writeAsBytes(bytes, flush: false);
      } on FileSystemException {
        // Non-fatal cache write failure.
      }
    });
  }

  void clearMemory() => _memoryCache.clear();

  Future<int> getDiskCacheSizeBytes() async {
    final dir = _diskCacheDir;
    if (dir == null || !await dir.exists()) return 0;
    var total = 0;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    } on FileSystemException {
      return total;
    }
    return total;
  }

  Future<void> clearAllCache() async {
    _memoryCache.clear();
    final dir = _diskCacheDir;
    if (dir == null) return;
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } on FileSystemException {
      // Ignore cleanup errors.
    }
  }

  /// Deterministic FNV-1a 64-bit hex digest for safe filenames without extra packages.
  String _hashKey(String input) {
    var hash = 0xcbf29ce484222325;
    const prime = 0x100000001b3;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * prime) & 0xffffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
