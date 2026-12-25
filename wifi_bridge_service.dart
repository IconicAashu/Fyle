import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../domain/models/file_entry.dart';
import '../../domain/models/transfer_item.dart';
import 'file_system_service.dart';
import 'native_platform_service.dart';
import 'thumbnail_cache_service.dart';
import 'wifi_bridge_web_ui.dart';

class BridgeTransferStats {
  const BridgeTransferStats({
    this.uploadsCount = 0,
    this.downloadsCount = 0,
    this.bytesUploaded = 0,
    this.bytesDownloaded = 0,
  });

  final int uploadsCount;
  final int downloadsCount;
  final int bytesUploaded;
  final int bytesDownloaded;

  int get totalBytes => bytesUploaded + bytesDownloaded;
}

class WifiBridgeService {
  WifiBridgeService({
    required this._nativeService,
    FileSystemService? fileSystemService,
    this._thumbnailCache,
    this.onStatsChanged,
    this.onTransferUpdated,
    this.onSharedQueueChanged,
    this.onFilesMutated,
  }) : _fs = fileSystemService ?? const FileSystemService();

  final NativePlatformService _nativeService;
  final FileSystemService _fs;
  final ThumbnailCacheService? _thumbnailCache;
  final void Function(BridgeTransferStats stats)? onStatsChanged;
  final void Function(TransferItem item)? onTransferUpdated;
  final void Function(List<SharedQueueItem> items)? onSharedQueueChanged;
  final void Function()? onFilesMutated;

  HttpServer? _server;
  String _rootPath = '';
  String _ipAddress = '';
  int _port = 8080;
  bool _pinEnabled = false;
  String _pinCode = '4821';
  final Set<String> _validSessions = {};
  final List<SharedQueueItem> _sharedQueue = [];

  int _uploadsCount = 0;
  int _downloadsCount = 0;
  int _bytesUploaded = 0;
  int _bytesDownloaded = 0;
  int _transferSeq = 0;
  int _sharedSeq = 0;

  static const int _throttleMs = 120;

  bool get isRunning => _server != null;
  String get ipAddress => _ipAddress;
  int get port => _port;
  String get url => isRunning ? 'http://$_ipAddress:$_port' : '';
  bool get pinEnabled => _pinEnabled;
  String get pinCode => _pinCode;
  List<SharedQueueItem> get sharedQueue => List.unmodifiable(_sharedQueue);

  BridgeTransferStats get stats => BridgeTransferStats(
        uploadsCount: _uploadsCount,
        downloadsCount: _downloadsCount,
        bytesUploaded: _bytesUploaded,
        bytesDownloaded: _bytesDownloaded,
      );

  static String generateRandomPin() {
    final rng = Random.secure();
    return (1000 + rng.nextInt(9000)).toString();
  }

  void configurePin({required bool enabled, required String code}) {
    _pinEnabled = enabled;
    if (RegExp(r'^\d{4}$').hasMatch(code)) {
      _pinCode = code;
    }
    _validSessions.clear();
  }

  List<SharedQueueItem> addSharedEntries(List<FileEntry> entries) {
    final added = <SharedQueueItem>[];
    final now = DateTime.now();
    for (final entry in entries) {
      if (entry.isDirectory) continue;
      final existingIdx =
          _sharedQueue.indexWhere((q) => q.filePath == entry.path);
      if (existingIdx >= 0) {
        final refreshed = _sharedQueue[existingIdx].copyWith(
          status: SharedQueueStatus.ready,
          bytesTransferred: 0,
          speedBytesPerSec: 0,
          sizeBytes: entry.sizeBytes,
        );
        _sharedQueue[existingIdx] = refreshed;
        added.add(refreshed);
        continue;
      }
      final item = SharedQueueItem(
        id: 'sh_${++_sharedSeq}_${now.microsecondsSinceEpoch}',
        fileName: entry.name,
        filePath: entry.path,
        sizeBytes: entry.sizeBytes,
        addedAt: now,
        mimeType: entry.mimeType,
      );
      _sharedQueue.insert(0, item);
      added.add(item);
    }
    if (added.isNotEmpty) {
      onSharedQueueChanged?.call(List.unmodifiable(_sharedQueue));
    }
    return added;
  }

  void removeSharedItem(String id) {
    final before = _sharedQueue.length;
    _sharedQueue.removeWhere((q) => q.id == id);
    if (_sharedQueue.length != before) {
      onSharedQueueChanged?.call(List.unmodifiable(_sharedQueue));
    }
  }

  void clearSharedQueue() {
    if (_sharedQueue.isEmpty) return;
    _sharedQueue.clear();
    onSharedQueueChanged?.call(const []);
  }

  void _updateSharedItem(SharedQueueItem updated) {
    final idx = _sharedQueue.indexWhere((q) => q.id == updated.id);
    if (idx < 0) return;
    _sharedQueue[idx] = updated;
    onSharedQueueChanged?.call(List.unmodifiable(_sharedQueue));
  }

  Future<String> start({
    required String rootPath,
    int preferredPort = 8080,
    bool pinEnabled = false,
    String? pinCode,
  }) async {
    if (_server != null) return url;

    _rootPath = _normalizeRoot(rootPath);
    _pinEnabled = pinEnabled;
    if (pinCode != null && RegExp(r'^\d{4}$').hasMatch(pinCode)) {
      _pinCode = pinCode;
    }
    _validSessions.clear();

    final wifiIp = await _nativeService.getWifiIpAddress();
    _ipAddress = (wifiIp != null && wifiIp.isNotEmpty) ? wifiIp : '127.0.0.1';

    final server = await _bindWithFallback(preferredPort);
    _server = server;
    _port = server.port;

    server.listen(
      _handleRequest,
      onError: (_) {},
      cancelOnError: false,
    );

    final activeUrl = 'http://$_ipAddress:$_port';
    await _nativeService.startBridgeService(activeUrl);
    return activeUrl;
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    _validSessions.clear();
    if (server != null) {
      await server.close(force: true);
    }
    await _nativeService.stopBridgeService();
  }

  Future<HttpServer> _bindWithFallback(int preferredPort) async {
    for (var p = preferredPort; p < preferredPort + 20; p++) {
      try {
        return await HttpServer.bind(InternetAddress.anyIPv4, p);
      } on SocketException {
        continue;
      }
    }
    return HttpServer.bind(InternetAddress.anyIPv4, 0);
  }

  Future<void> _handleRequest(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (path == '/' || path == '/index.html') {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..headers.set('Cache-Control', 'no-store')
          ..write(wifiBridgeWebUiHtml);
        await req.response.close();
        return;
      }

      if (path == '/api/auth' && req.method == 'POST') {
        await _handleAuth(req);
        return;
      }

      if (_pinEnabled && !_isAuthorized(req)) {
        _sendJson(req.response, HttpStatus.unauthorized, {'error': 'PIN required'});
        return;
      }

      switch (path) {
        case '/api/list':
          await _handleList(req);
        case '/api/shared':
          _handleSharedList(req);
        case '/api/thumb':
          await _handleThumb(req);
        case '/api/download':
          await _handleDownload(req);
        case '/api/upload':
          if (req.method == 'POST') {
            await _handleUpload(req);
          } else {
            _sendJson(req.response, HttpStatus.methodNotAllowed, {'error': 'Method not allowed'});
          }
        case '/api/mkdir':
          if (req.method == 'POST') {
            await _handleMkdir(req);
          } else {
            _sendJson(req.response, HttpStatus.methodNotAllowed, {'error': 'Method not allowed'});
          }
        case '/api/delete':
          if (req.method == 'POST') {
            await _handleDelete(req);
          } else {
            _sendJson(req.response, HttpStatus.methodNotAllowed, {'error': 'Method not allowed'});
          }
        default:
          _sendJson(req.response, HttpStatus.notFound, {'error': 'Not found'});
      }
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      } catch (_) {}
    }
  }

  bool _isAuthorized(HttpRequest req) {
    final pinHeader = req.headers.value('x-fyle-pin');
    if (pinHeader != null && pinHeader == _pinCode) return true;
    for (final cookie in req.cookies) {
      if (cookie.name == 'fyle_session' && _validSessions.contains(cookie.value)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _handleAuth(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final json = jsonDecode(body) as Map<String, dynamic>?;
    final supplied = (json?['pin'] as String?)?.trim() ?? '';
    if (!_pinEnabled || supplied == _pinCode) {
      final token = _generateToken();
      _validSessions.add(token);
      req.response.cookies.add(
        Cookie('fyle_session', token)
          ..httpOnly = true
          ..path = '/',
      );
      _sendJson(req.response, HttpStatus.ok, {'ok': true});
    } else {
      _sendJson(req.response, HttpStatus.unauthorized, {'error': 'Invalid PIN'});
    }
  }

  void _handleSharedList(HttpRequest req) {
    _sendJson(req.response, HttpStatus.ok, {
      'items': _sharedQueue.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> _handleThumb(HttpRequest req) async {
    final sharedId = req.uri.queryParameters['sharedId'];
    final rel = req.uri.queryParameters['path'] ?? '';

    FileEntry? entry;
    if (sharedId != null && sharedId.isNotEmpty) {
      final match = _sharedQueue.where((q) => q.id == sharedId).firstOrNull;
      if (match != null) {
        entry = match.toFileEntry();
      }
    } else {
      final targetPath = _resolveSafePath(rel);
      if (targetPath != null) {
        final file = File(targetPath);
        if (await file.exists()) {
          final stat = await file.stat();
          entry = FileEntry(
            path: targetPath,
            name: FileSystemService.baseName(targetPath),
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
            isDirectory: false,
          );
        }
      }
    }

    if (entry == null || entry.thumbnailKind == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }

    final cache = _thumbnailCache;
    if (cache == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }

    final bytes = await cache.getThumbnail(entry, size: 192);
    if (bytes == null || bytes.isEmpty) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }

    req.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = _detectImageContentType(bytes)
      ..headers.set('Cache-Control', 'public, max-age=3600')
      ..headers.contentLength = bytes.length
      ..add(bytes);
    await req.response.close();
  }

  ContentType _detectImageContentType(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return ContentType('image', 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return ContentType('image', 'webp');
    }
    return ContentType('image', 'jpeg');
  }

  Future<void> _handleList(HttpRequest req) async {
    final rel = req.uri.queryParameters['path'] ?? '';
    final targetPath = _resolveSafePath(rel);
    if (targetPath == null) {
      _sendJson(req.response, HttpStatus.forbidden, {'error': 'Invalid path'});
      return;
    }

    final raw = await _fs.listDirectory(targetPath, showHidden: false);
    final entries = raw.toList()
      ..sort((a, b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final payload = entries
        .map((e) => {
              'name': e.name,
              'relativePath': _toRelative(e.path),
              'sizeBytes': e.sizeBytes,
              'modifiedMs': e.modifiedAt.millisecondsSinceEpoch,
              'isDirectory': e.isDirectory,
              'hasThumbnail': !e.isDirectory && e.thumbnailKind != null,
            })
        .toList();

    final currentRel = _toRelative(targetPath);
    _sendJson(req.response, HttpStatus.ok, {
      'path': currentRel,
      'relativePath': currentRel,
      'entries': payload,
    });
  }

  Future<void> _handleDownload(HttpRequest req) async {
    final sharedId = req.uri.queryParameters['sharedId'];
    final rel = req.uri.queryParameters['path'] ?? '';

    SharedQueueItem? sharedItem;
    String? targetPath;
    if (sharedId != null && sharedId.isNotEmpty) {
      sharedItem = _sharedQueue.where((q) => q.id == sharedId).firstOrNull;
      if (sharedItem == null) {
        _sendJson(req.response, HttpStatus.notFound, {'error': 'Shared item not found'});
        return;
      }
      targetPath = sharedItem.filePath;
    } else {
      targetPath = _resolveSafePath(rel);
    }

    if (targetPath == null) {
      _sendJson(req.response, HttpStatus.forbidden, {'error': 'Invalid path'});
      return;
    }
    final file = File(targetPath);
    if (!await file.exists()) {
      _sendJson(req.response, HttpStatus.notFound, {'error': 'File not found'});
      return;
    }

    final length = await file.length();
    final name = sharedItem?.fileName ?? FileSystemService.baseName(targetPath);
    final encodedName = Uri.encodeComponent(name);
    final res = req.response;
    res.headers
      ..set(HttpHeaders.acceptRangesHeader, 'bytes')
      ..set('Content-Disposition', "attachment; filename*=UTF-8''$encodedName")
      ..contentType = ContentType.binary;

    final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
    int start = 0;
    int end = length - 1;
    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final parts = rangeHeader.substring(6).split('-');
      if (parts.length == 2) {
        start = int.tryParse(parts[0]) ?? 0;
        end = int.tryParse(parts[1]) ?? (length - 1);
        start = start.clamp(0, length > 0 ? length - 1 : 0);
        end = end.clamp(start, length > 0 ? length - 1 : 0);
        res.statusCode = HttpStatus.partialContent;
        res.headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$length');
      }
    } else {
      res.statusCode = HttpStatus.ok;
    }

    final bytesToSend = length == 0 ? 0 : (end - start + 1);
    res.headers.contentLength = bytesToSend;

    final transferId = 'tx_${++_transferSeq}_${DateTime.now().microsecondsSinceEpoch}';
    var item = TransferItem(
      id: transferId,
      fileName: name,
      filePath: targetPath,
      direction: TransferDirection.outgoing,
      bytesTransferred: 0,
      totalBytes: bytesToSend,
      speedBytesPerSec: 0,
      status: TransferStatus.active,
      timestamp: DateTime.now(),
    );
    onTransferUpdated?.call(item);

    if (sharedItem != null) {
      sharedItem = sharedItem.copyWith(
        status: SharedQueueStatus.sending,
        sizeBytes: bytesToSend > 0 ? bytesToSend : sharedItem.sizeBytes,
        bytesTransferred: 0,
        speedBytesPerSec: 0,
      );
      _updateSharedItem(sharedItem);
    }

    final sw = Stopwatch()..start();
    var lastEmitMs = 0;
    var sent = 0;

    try {
      final stream = length == 0
          ? const Stream<List<int>>.empty()
          : file.openRead(start, end + 1);
      await for (final chunk in stream) {
        res.add(chunk);
        sent += chunk.length;
        _bytesDownloaded += chunk.length;

        final nowMs = sw.elapsedMilliseconds;
        if (nowMs - lastEmitMs >= _throttleMs) {
          lastEmitMs = nowMs;
          final speed = nowMs > 0 ? (sent * 1000.0 / nowMs) : 0.0;
          item = item.copyWith(
            bytesTransferred: sent,
            speedBytesPerSec: speed,
          );
          onTransferUpdated?.call(item);
          if (sharedItem != null) {
            sharedItem = sharedItem.copyWith(
              status: SharedQueueStatus.sending,
              bytesTransferred: sent,
              speedBytesPerSec: speed,
            );
            _updateSharedItem(sharedItem);
          }
        }
      }
      _downloadsCount++;
      await res.close();

      final totalMs = sw.elapsedMilliseconds.clamp(1, 1 << 30);
      final finalSpeed = sent * 1000.0 / totalMs;
      onTransferUpdated?.call(
        item.copyWith(
          bytesTransferred: sent,
          totalBytes: sent > 0 ? sent : bytesToSend,
          speedBytesPerSec: finalSpeed,
          status: TransferStatus.completed,
        ),
      );
      if (sharedItem != null) {
        sharedItem = sharedItem.copyWith(
          status: SharedQueueStatus.sent,
          bytesTransferred: sent,
          sizeBytes: sent > 0 ? sent : sharedItem.sizeBytes,
          speedBytesPerSec: finalSpeed,
        );
        _updateSharedItem(sharedItem);
      }
      onStatsChanged?.call(stats);
    } catch (_) {
      onTransferUpdated?.call(
        item.copyWith(
          bytesTransferred: sent,
          speedBytesPerSec: 0,
          status: TransferStatus.failed,
        ),
      );
      if (sharedItem != null) {
        sharedItem = sharedItem.copyWith(
          status: SharedQueueStatus.failed,
          bytesTransferred: sent,
          speedBytesPerSec: 0,
        );
        _updateSharedItem(sharedItem);
      }
    } finally {
      sw.stop();
    }
  }

  Future<void> _handleUpload(HttpRequest req) async {
    final dirRel = req.uri.queryParameters['dir'] ?? '';
    final rawName = req.uri.queryParameters['name'] ?? 'upload.bin';
    final safeName = FileSystemService.baseName(rawName)
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    if (safeName.isEmpty) {
      _sendJson(req.response, HttpStatus.badRequest, {'error': 'Invalid filename'});
      return;
    }

    final targetDir = _resolveSafePath(dirRel);
    if (targetDir == null) {
      _sendJson(req.response, HttpStatus.forbidden, {'error': 'Invalid directory'});
      return;
    }

    final candidate = FileSystemService.joinPath(targetDir, safeName);
    final destPath = await _fs.resolveConflictPath(candidate, isDirectory: false);
    final finalName = FileSystemService.baseName(destPath);
    final file = File(destPath);
    await file.parent.create(recursive: true);

    final totalBytes = req.contentLength > 0 ? req.contentLength : 0;
    final transferId = 'tx_${++_transferSeq}_${DateTime.now().microsecondsSinceEpoch}';
    var item = TransferItem(
      id: transferId,
      fileName: finalName,
      filePath: destPath,
      direction: TransferDirection.incoming,
      bytesTransferred: 0,
      totalBytes: totalBytes,
      speedBytesPerSec: 0,
      status: TransferStatus.active,
      timestamp: DateTime.now(),
    );
    onTransferUpdated?.call(item);

    final sink = file.openWrite();
    final sw = Stopwatch()..start();
    var lastEmitMs = 0;
    var written = 0;

    try {
      await for (final chunk in req) {
        sink.add(chunk);
        written += chunk.length;
        _bytesUploaded += chunk.length;

        final nowMs = sw.elapsedMilliseconds;
        if (nowMs - lastEmitMs >= _throttleMs) {
          lastEmitMs = nowMs;
          final speed = nowMs > 0 ? (written * 1000.0 / nowMs) : 0.0;
          item = item.copyWith(
            bytesTransferred: written,
            totalBytes: totalBytes > 0 ? totalBytes : written,
            speedBytesPerSec: speed,
          );
          onTransferUpdated?.call(item);
        }
      }
      await sink.flush();
      await sink.close();

      _uploadsCount++;
      await _nativeService.notifyMediaScan([destPath]);

      final totalMs = sw.elapsedMilliseconds.clamp(1, 1 << 30);
      onTransferUpdated?.call(
        item.copyWith(
          bytesTransferred: written,
          totalBytes: written,
          speedBytesPerSec: written * 1000.0 / totalMs,
          status: TransferStatus.completed,
        ),
      );
      onStatsChanged?.call(stats);
      onFilesMutated?.call();

      _sendJson(req.response, HttpStatus.ok, {
        'ok': true,
        'name': finalName,
        'sizeBytes': written,
      });
    } catch (_) {
      await sink.close();
      onTransferUpdated?.call(
        item.copyWith(
          bytesTransferred: written,
          speedBytesPerSec: 0,
          status: TransferStatus.failed,
        ),
      );
      rethrow;
    } finally {
      sw.stop();
    }
  }

  Future<void> _handleMkdir(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final json = jsonDecode(body) as Map<String, dynamic>?;
    final parentRel = (json?['parent'] as String?) ?? '';
    final name = ((json?['name'] as String?) ?? '').trim();
    if (name.isEmpty || name.contains('/') || name.contains('\\')) {
      _sendJson(req.response, HttpStatus.badRequest, {'error': 'Invalid folder name'});
      return;
    }
    final parentPath = _resolveSafePath(parentRel);
    if (parentPath == null) {
      _sendJson(req.response, HttpStatus.forbidden, {'error': 'Invalid parent path'});
      return;
    }
    await _fs.createFolder(parentPath, name);
    await _nativeService.notifyMediaScan([FileSystemService.joinPath(parentPath, name)]);
    onFilesMutated?.call();
    _sendJson(req.response, HttpStatus.ok, {'ok': true});
  }

  Future<void> _handleDelete(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final json = jsonDecode(body) as Map<String, dynamic>?;
    final rel = (json?['path'] as String?) ?? '';
    final targetPath = _resolveSafePath(rel);
    if (targetPath == null || targetPath == _rootPath) {
      _sendJson(req.response, HttpStatus.forbidden, {'error': 'Cannot delete path'});
      return;
    }
    final type = await FileSystemEntity.type(targetPath, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(targetPath).delete(recursive: true);
    } else if (type == FileSystemEntityType.file) {
      await File(targetPath).delete();
    } else {
      _sendJson(req.response, HttpStatus.notFound, {'error': 'Not found'});
      return;
    }
    await _nativeService.notifyMediaScan([targetPath]);
    onFilesMutated?.call();
    _sendJson(req.response, HttpStatus.ok, {'ok': true});
  }

  String? _resolveSafePath(String relativePath) {
    final rootSegments = _rootPath.split('/').where((s) => s.isNotEmpty).toList();
    final relNormalized = relativePath.replaceAll('\\', '/');
    final combined = List<String>.of(rootSegments);

    for (final seg in relNormalized.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (combined.length <= rootSegments.length) return null;
        combined.removeLast();
      } else {
        combined.add(seg);
      }
    }
    return '/${combined.join('/')}';
  }

  String _toRelative(String fullPath) {
    if (fullPath == _rootPath) return '';
    if (fullPath.startsWith('$_rootPath/')) {
      return fullPath.substring(_rootPath.length + 1);
    }
    return '';
  }

  String _normalizeRoot(String path) {
    final clean = path.replaceAll('\\', '/');
    if (clean.endsWith('/') && clean.length > 1) {
      return clean.substring(0, clean.length - 1);
    }
    return clean;
  }

  String _generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  void _sendJson(HttpResponse res, int status, Map<String, Object?> payload) {
    res
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..headers.set('Cache-Control', 'no-store')
      ..write(jsonEncode(payload))
      ..close();
  }
}
