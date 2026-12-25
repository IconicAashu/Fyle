import 'dart:async';

import 'package:flutter/services.dart';

import '../../domain/models/apk_models.dart';
import '../../domain/models/archive_models.dart';
import '../../domain/models/file_category.dart';
import '../../domain/models/file_entry.dart';
import '../../domain/models/storage_info.dart';

class EnvironmentPaths {
  const EnvironmentPaths({
    required this.rootPath,
    required this.filesDir,
    required this.cacheDir,
    required this.sdkInt,
  });

  final String rootPath;
  final String filesDir;
  final String cacheDir;
  final int sdkInt;
}

class NativePlatformService {
  NativePlatformService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName) {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  static const String _channelName = 'com.iconicaashu.fyle/native';
  final MethodChannel _channel;

  final StreamController<ArchiveProgress> _zipProgressController =
      StreamController<ArchiveProgress>.broadcast();
  final StreamController<void> _bridgeStoppedController =
      StreamController<void>.broadcast();
  final StreamController<NativeVideoEvent> _videoEventController =
      StreamController<NativeVideoEvent>.broadcast();
  final StreamController<NativeAudioEvent> _audioEventController =
      StreamController<NativeAudioEvent>.broadcast();

  Stream<ArchiveProgress> get zipProgressStream =>
      _zipProgressController.stream;

  Stream<void> get bridgeStoppedFromNotificationStream =>
      _bridgeStoppedController.stream;

  Stream<NativeVideoEvent> get videoEventStream =>
      _videoEventController.stream;

  Stream<NativeAudioEvent> get audioEventStream =>
      _audioEventController.stream;

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    switch (call.method) {
      case 'onZipProgress':
        final args = call.arguments;
        if (args is Map<Object?, Object?>) {
          _zipProgressController.add(ArchiveProgress.fromMap(args));
        }
      case 'onBridgeStoppedFromNotification':
        _bridgeStoppedController.add(null);
      case 'onVideoEvent':
        final args = call.arguments;
        if (args is Map<Object?, Object?>) {
          _videoEventController.add(NativeVideoEvent.fromMap(args));
        }
      case 'onAudioEvent':
        final args = call.arguments;
        if (args is Map<Object?, Object?>) {
          _audioEventController.add(NativeAudioEvent.fromMap(args));
        }
    }
    return null;
  }

  Future<bool> hasStoragePermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('hasStoragePermission');
      return granted ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> requestStoragePermission() async {
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestStoragePermission');
      return granted ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } on PlatformException {
      // Ignored on unsupported platforms.
    } on MissingPluginException {
      // Ignored on unsupported platforms.
    }
  }

  Future<EnvironmentPaths?> getEnvironmentPaths() async {
    try {
      final map = await _channel
          .invokeMapMethod<Object?, Object?>('getEnvironmentPaths');
      if (map == null) return null;
      return EnvironmentPaths(
        rootPath: (map['rootPath'] as String?) ?? '/storage/emulated/0',
        filesDir: (map['filesDir'] as String?) ?? '',
        cacheDir: (map['cacheDir'] as String?) ?? '',
        sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 33,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<StorageVolumeInfo> getStorageStats() async {
    try {
      final map =
          await _channel.invokeMapMethod<Object?, Object?>('getStorageStats');
      if (map == null) return const StorageVolumeInfo.empty();
      return StorageVolumeInfo.fromMap(map);
    } on PlatformException {
      return const StorageVolumeInfo.empty();
    } on MissingPluginException {
      return const StorageVolumeInfo.empty();
    }
  }

  Future<List<CategorySummary>> getCategorySummaries() async {
    try {
      final map = await _channel
          .invokeMapMethod<Object?, Object?>('getCategorySummaries');
      if (map == null) {
        return FileCategory.values
            .map((c) => CategorySummary(category: c, count: 0, totalBytes: 0))
            .toList();
      }
      return FileCategory.values.map((category) {
        final raw = map[category.id];
        if (raw is Map<Object?, Object?>) {
          return CategorySummary(
            category: category,
            count: (raw['count'] as num?)?.toInt() ?? 0,
            totalBytes: (raw['totalBytes'] as num?)?.toInt() ?? 0,
          );
        }
        return CategorySummary(category: category, count: 0, totalBytes: 0);
      }).toList();
    } on PlatformException {
      return FileCategory.values
          .map((c) => CategorySummary(category: c, count: 0, totalBytes: 0))
          .toList();
    } on MissingPluginException {
      return FileCategory.values
          .map((c) => CategorySummary(category: c, count: 0, totalBytes: 0))
          .toList();
    }
  }

  Future<List<FileEntry>> getRecentFiles({int limit = 15}) async {
    try {
      final list = await _channel.invokeListMethod<Object?>(
        'getRecentFiles',
        {'limit': limit},
      );
      if (list == null) return const [];
      return list
          .whereType<Map<Object?, Object?>>()
          .map(FileEntry.fromMap)
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<List<FileEntry>> getFilesByCategory(
    FileCategory category, {
    int limit = 500,
  }) async {
    try {
      final list = await _channel.invokeListMethod<Object?>(
        'getFilesByCategory',
        {'category': category.id, 'limit': limit},
      );
      if (list == null) return const [];
      return list
          .whereType<Map<Object?, Object?>>()
          .map(FileEntry.fromMap)
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<List<FileEntry>> searchFilesGlobal(
    String query, {
    bool showHidden = false,
    int limit = 200,
  }) async {
    try {
      final list = await _channel.invokeListMethod<Object?>(
        'searchFilesGlobal',
        {
          'query': query,
          'showHidden': showHidden,
          'limit': limit,
        },
      );
      if (list == null) return const [];
      return list
          .whereType<Map<Object?, Object?>>()
          .map(FileEntry.fromMap)
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<Uint8List?> getThumbnail({
    required String path,
    required String kind,
    int size = 256,
  }) async {
    try {
      return await _channel.invokeMethod<Uint8List>(
        'getThumbnail',
        {'path': path, 'kind': kind, 'size': size},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> openFile(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openFile', {'path': path});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> shareFiles(List<String> paths) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('shareFiles', {'paths': paths});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> notifyMediaScan(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>('notifyMediaScan', {'paths': paths});
    } on PlatformException {
      // Ignore scan failures.
    } on MissingPluginException {
      // Ignore scan failures.
    }
  }

  // Phase 2: Wi-Fi PC Bridge helpers
  Future<String?> getWifiIpAddress() async {
    try {
      return await _channel.invokeMethod<String>('getWifiIpAddress');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> startBridgeService(String url) async {
    try {
      await _channel.invokeMethod<bool>('startBridgeService', {'url': url});
    } on PlatformException {
      // Non-fatal on unsupported platforms.
    } on MissingPluginException {
      // Non-fatal on unsupported platforms.
    }
  }

  Future<void> stopBridgeService() async {
    try {
      await _channel.invokeMethod<bool>('stopBridgeService');
    } on PlatformException {
      // Non-fatal on unsupported platforms.
    } on MissingPluginException {
      // Non-fatal on unsupported platforms.
    }
  }

  // Phase 2: Native ZIP Archive Manager
  Future<List<ZipEntryInfo>> listZipEntries(String zipPath) async {
    final list = await _channel.invokeListMethod<Object?>(
      'listZipEntries',
      {'zipPath': zipPath},
    );
    if (list == null) return const [];
    return list
        .whereType<Map<Object?, Object?>>()
        .map(ZipEntryInfo.fromMap)
        .toList();
  }

  Future<ZipOperationResult> zipEntries({
    required List<String> sourcePaths,
    required String destZipPath,
  }) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'zipEntries',
      {
        'sourcePaths': sourcePaths,
        'destZipPath': destZipPath,
      },
    );
    return ZipOperationResult(
      path: (map?['path'] as String?) ?? destZipPath,
      entryCount: (map?['entryCount'] as num?)?.toInt() ?? 0,
      sizeBytes: (map?['sizeBytes'] as num?)?.toInt() ?? 0,
    );
  }

  Future<UnzipOperationResult> unzipArchive({
    required String zipPath,
    required String destDir,
  }) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'unzipArchive',
      {
        'zipPath': zipPath,
        'destDir': destDir,
      },
    );
    return UnzipOperationResult(
      destDir: (map?['destDir'] as String?) ?? destDir,
      extractedCount: (map?['extractedCount'] as num?)?.toInt() ?? 0,
    );
  }

  // Phase 3: Biometric Auth & External Intents
  Future<bool> canAuthenticateBiometric() async {
    try {
      final ok = await _channel.invokeMethod<bool>('canAuthenticateBiometric');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> authenticateBiometric({
    String reason = 'Unlock your Private Vault',
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'authenticateBiometric',
        {'reason': reason},
      );
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> installApk(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  // APK Extractor (native PackageManager, zero third-party plugins)
  Future<List<InstalledAppInfo>> listInstalledApps({
    bool includeSystem = false,
  }) async {
    try {
      final list = await _channel.invokeListMethod<Object?>(
        'listInstalledApps',
        {'includeSystem': includeSystem},
      );
      if (list == null) return const [];
      return list
          .whereType<Map<Object?, Object?>>()
          .map(InstalledAppInfo.fromMap)
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<Uint8List?> getAppIcon(String packageName, {int size = 128}) async {
    try {
      return await _channel.invokeMethod<Uint8List>(
        'getAppIcon',
        {'packageName': packageName, 'size': size},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<String?> extractApk({
    required String sourcePath,
    required String fileName,
  }) async {
    try {
      return await _channel.invokeMethod<String>(
        'extractApk',
        {'sourcePath': sourcePath, 'fileName': fileName},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  // Built-in Native Video Player (MediaPlayer + SurfaceTexture)
  Future<int?> videoOpen(String path) async {
    try {
      final id = await _channel.invokeMethod<int>('videoOpen', {'path': path});
      return id;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> videoPlay() async {
    try {
      await _channel.invokeMethod<bool>('videoPlay');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> videoPause() async {
    try {
      await _channel.invokeMethod<bool>('videoPause');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> videoSeek(int positionMs) async {
    try {
      await _channel.invokeMethod<bool>('videoSeek', {'positionMs': positionMs});
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> videoSetSpeed(double speed) async {
    try {
      await _channel.invokeMethod<bool>('videoSetSpeed', {'speed': speed});
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> videoSetMute(bool muted) async {
    try {
      await _channel.invokeMethod<bool>('videoSetMute', {'muted': muted});
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> videoDispose() async {
    try {
      await _channel.invokeMethod<bool>('videoDispose');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  // Built-in Native Audio Player (MediaPlayer + MediaMetadataRetriever)
  Future<NativeAudioMetadata?> audioGetMetadata(String path) async {
    try {
      final map = await _channel
          .invokeMapMethod<Object?, Object?>('audioGetMetadata', {'path': path});
      if (map == null || map.isEmpty) return null;
      return NativeAudioMetadata.fromMap(map);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> audioOpen(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('audioOpen', {'path': path});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> audioPlay() async {
    try {
      await _channel.invokeMethod<bool>('audioPlay');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> audioPause() async {
    try {
      await _channel.invokeMethod<bool>('audioPause');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> audioSeek(int positionMs) async {
    try {
      await _channel.invokeMethod<bool>('audioSeek', {'positionMs': positionMs});
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> audioSetLooping(bool looping) async {
    try {
      await _channel.invokeMethod<bool>('audioSetLooping', {'looping': looping});
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> audioDispose() async {
    try {
      await _channel.invokeMethod<bool>('audioDispose');
    } on PlatformException {
      // Ignore on unsupported platforms.
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  void dispose() {
    _zipProgressController.close();
    _bridgeStoppedController.close();
    _videoEventController.close();
    _audioEventController.close();
  }
}

class NativeVideoEvent {
  const NativeVideoEvent({
    required this.state,
    required this.positionMs,
    required this.durationMs,
    required this.videoWidth,
    required this.videoHeight,
    required this.isPlaying,
    required this.isBuffering,
    required this.completed,
  });

  factory NativeVideoEvent.fromMap(Map<Object?, Object?> map) {
    return NativeVideoEvent(
      state: (map['state'] as String?) ?? 'idle',
      positionMs: (map['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      videoWidth: (map['videoWidth'] as num?)?.toInt() ?? 0,
      videoHeight: (map['videoHeight'] as num?)?.toInt() ?? 0,
      isPlaying: (map['isPlaying'] as bool?) ?? false,
      isBuffering: (map['isBuffering'] as bool?) ?? false,
      completed: (map['completed'] as bool?) ?? false,
    );
  }

  final String state;
  final int positionMs;
  final int durationMs;
  final int videoWidth;
  final int videoHeight;
  final bool isPlaying;
  final bool isBuffering;
  final bool completed;
}

class NativeAudioEvent {
  const NativeAudioEvent({
    required this.state,
    required this.positionMs,
    required this.durationMs,
    required this.isPlaying,
    required this.completed,
  });

  factory NativeAudioEvent.fromMap(Map<Object?, Object?> map) {
    return NativeAudioEvent(
      state: (map['state'] as String?) ?? 'idle',
      positionMs: (map['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      isPlaying: (map['isPlaying'] as bool?) ?? false,
      completed: (map['completed'] as bool?) ?? false,
    );
  }

  final String state;
  final int positionMs;
  final int durationMs;
  final bool isPlaying;
  final bool completed;
}

class NativeAudioMetadata {
  const NativeAudioMetadata({
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    this.albumArt,
  });

  factory NativeAudioMetadata.fromMap(Map<Object?, Object?> map) {
    return NativeAudioMetadata(
      title: (map['title'] as String?) ?? 'Audio',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      album: (map['album'] as String?) ?? '',
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      albumArt: map['albumArt'] is Uint8List ? map['albumArt'] as Uint8List : null,
    );
  }

  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final Uint8List? albumArt;
}
