import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/repositories/permission_repository.dart';
import 'package:fyle/data/repositories/storage_repository.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/preferences_service.dart';
import 'package:fyle/data/services/thumbnail_cache_service.dart';
import 'package:fyle/domain/models/transfer_item.dart';
import 'package:fyle/state/app_controller.dart';
import 'package:fyle/state/wifi_bridge_controller.dart';

class _NoOpNative extends NativePlatformService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TransferItem computes progress fraction and status helpers cleanly', () {
    final now = DateTime.now();
    final active = TransferItem(
      id: '1',
      fileName: 'video.mp4',
      filePath: '/storage/emulated/0/Download/video.mp4',
      direction: TransferDirection.incoming,
      bytesTransferred: 250,
      totalBytes: 1000,
      speedBytesPerSec: 12000000,
      status: TransferStatus.active,
      timestamp: now,
    );

    expect(active.isIncoming, isTrue);
    expect(active.isActive, isTrue);
    expect(active.isCompleted, isFalse);
    expect(active.progressFraction, closeTo(0.25, 0.001));

    final done = active.copyWith(
      bytesTransferred: 1000,
      status: TransferStatus.completed,
    );
    expect(done.isCompleted, isTrue);
    expect(done.progressFraction, 1.0);
    expect(done.toFileEntry().name, 'video.mp4');
  });

  test('WifiBridgeController tracks live progress, aggregate speed, cap of 50, and clearHistory',
      () {
    final native = _NoOpNative();
    final app = AppController(
      permissionRepository: PermissionRepository(nativeService: native),
      storageRepository: StorageRepository(nativeService: native),
      thumbnailCache: ThumbnailCacheService(nativeService: native),
      preferencesService: PreferencesService(),
    );
    final controller = WifiBridgeController(
      appController: app,
      nativeService: native,
    );

    final now = DateTime.now();
    controller.recordTransferUpdate(
      TransferItem(
        id: 'a',
        fileName: 'photo.jpg',
        filePath: '/a/photo.jpg',
        direction: TransferDirection.incoming,
        bytesTransferred: 500,
        totalBytes: 1000,
        speedBytesPerSec: 5000000,
        status: TransferStatus.active,
        timestamp: now,
      ),
    );
    expect(controller.hasActiveTransfer, isTrue);
    expect(controller.currentAggregateSpeedBytesPerSec, 5000000);

    // Update same transfer ID in-place (no duplicate card).
    controller.recordTransferUpdate(
      TransferItem(
        id: 'a',
        fileName: 'photo.jpg',
        filePath: '/a/photo.jpg',
        direction: TransferDirection.incoming,
        bytesTransferred: 1000,
        totalBytes: 1000,
        speedBytesPerSec: 8000000,
        status: TransferStatus.completed,
        timestamp: now,
      ),
    );
    expect(controller.transfers.length, 1);
    expect(controller.hasActiveTransfer, isFalse);
    expect(controller.completedTransfers.length, 1);

    // Cap history at 50 items.
    for (var i = 0; i < 60; i++) {
      controller.recordTransferUpdate(
        TransferItem(
          id: 'item_$i',
          fileName: 'f_$i.txt',
          filePath: '/a/f_$i.txt',
          direction: TransferDirection.outgoing,
          bytesTransferred: 100,
          totalBytes: 100,
          speedBytesPerSec: 0,
          status: TransferStatus.completed,
          timestamp: now,
        ),
      );
    }
    expect(controller.transfers.length, 50);

    // Clear history removes completed transfers while keeping active ones.
    controller.recordTransferUpdate(
      TransferItem(
        id: 'live_now',
        fileName: 'big.mkv',
        filePath: '/a/big.mkv',
        direction: TransferDirection.outgoing,
        bytesTransferred: 10,
        totalBytes: 100,
        speedBytesPerSec: 2000000,
        status: TransferStatus.active,
        timestamp: now,
      ),
    );
    controller.clearHistory();
    expect(controller.transfers.length, 1);
    expect(controller.transfers.first.id, 'live_now');
  });
}
