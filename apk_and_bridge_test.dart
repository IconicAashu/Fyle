import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/thumbnail_cache_service.dart';
import 'package:fyle/data/services/wifi_bridge_service.dart';
import 'package:fyle/domain/models/apk_models.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/domain/models/transfer_item.dart';

class _FakeBridgeNative extends NativePlatformService {
  @override
  Future<String?> getWifiIpAddress() async => '127.0.0.1';

  @override
  Future<void> startBridgeService(String url) async {}

  @override
  Future<void> stopBridgeService() async {}

  @override
  Future<Uint8List?> getThumbnail({
    required String path,
    required String kind,
    int size = 256,
  }) async {
    // Minimal PNG header bytes for content-type verification
    return Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('InstalledAppInfo parses map and sanitizes suggestedFileName', () {
    final info = InstalledAppInfo.fromMap({
      'packageName': 'com.example.demo',
      'appName': 'My:Demo/App',
      'versionName': '2.4.1',
      'versionCode': 241,
      'sourceDir': '/data/app/demo.apk',
      'apkSizeBytes': 1234567,
      'isSystemApp': false,
    });

    expect(info.packageName, 'com.example.demo');
    expect(info.suggestedFileName, 'My_Demo_App_v2.4.1.apk');
    expect(info.toMap()['apkSizeBytes'], 1234567);
  });

  test('WifiBridgeService serves Quick Share queue, live download status, and thumbnails',
      () async {
    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prevOverrides);

    final tempDir = await Directory.systemTemp.createTemp('fyle_bridge_test_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final samplePng = File('${tempDir.path}/icon.png')
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

    final statusLog = <SharedQueueStatus>[];
    final native = _FakeBridgeNative();
    final thumbCache = ThumbnailCacheService(nativeService: native);
    final service = WifiBridgeService(
      nativeService: native,
      thumbnailCache: thumbCache,
      onSharedQueueChanged: (items) {
        if (items.isNotEmpty) statusLog.add(items.first.status);
      },
    );

    final url = await service.start(
      rootPath: tempDir.path,
      preferredPort: 18080,
    );
    addTearDown(service.stop);

    final added = service.addSharedEntries([
      FileEntry(
        path: samplePng.path,
        name: 'icon.png',
        sizeBytes: await samplePng.length(),
        modifiedAt: DateTime.now(),
        isDirectory: false,
      ),
    ]);
    expect(added.length, 1);
    final sharedId = added.first.id;
    expect(statusLog.first, SharedQueueStatus.ready);

    final client = HttpClient();
    addTearDown(client.close);

    // 1. Verify /api/shared exposes queued item
    final sharedReq = await client.getUrl(Uri.parse('$url/api/shared'));
    final sharedRes = await sharedReq.close();
    expect(sharedRes.statusCode, HttpStatus.ok);
    final sharedJson =
        jsonDecode(await utf8.decoder.bind(sharedRes).join()) as Map<String, dynamic>;
    final items = sharedJson['items'] as List;
    expect(items.length, 1);
    expect((items.first as Map)['name'], 'icon.png');
    expect((items.first as Map)['hasThumbnail'], isTrue);

    // 2. Verify /api/thumb?sharedId=... returns image/png
    final thumbReq =
        await client.getUrl(Uri.parse('$url/api/thumb?sharedId=$sharedId'));
    final thumbRes = await thumbReq.close();
    expect(thumbRes.statusCode, HttpStatus.ok);
    expect(thumbRes.headers.contentType?.mimeType, 'image/png');
    final thumbBytes = await thumbRes.fold<List<int>>([], (a, b) => a..addAll(b));
    expect(thumbBytes.take(4), [0x89, 0x50, 0x4E, 0x47]);

    // 3. Verify /api/download?sharedId=... streams bytes and updates status to sent
    final dlReq =
        await client.getUrl(Uri.parse('$url/api/download?sharedId=$sharedId'));
    final dlRes = await dlReq.close();
    expect(dlRes.statusCode, HttpStatus.ok);
    final dlBytes = await dlRes.fold<List<int>>([], (a, b) => a..addAll(b));
    expect(dlBytes.length, await samplePng.length());
    expect(service.sharedQueue.first.status, SharedQueueStatus.sent);
    expect(statusLog.contains(SharedQueueStatus.sending), isTrue);
    expect(statusLog.last, SharedQueueStatus.sent);
  });
}
