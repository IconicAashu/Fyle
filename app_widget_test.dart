import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:fyle/app/fyle_app.dart';
import 'package:fyle/data/repositories/permission_repository.dart';
import 'package:fyle/data/repositories/storage_repository.dart';
import 'package:fyle/data/services/archive_service.dart';
import 'package:fyle/data/services/file_system_service.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/preferences_service.dart';
import 'package:fyle/data/services/thumbnail_cache_service.dart';
import 'package:fyle/data/services/trash_service.dart';
import 'package:fyle/data/services/vault_service.dart';
import 'package:fyle/domain/models/file_category.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/domain/models/storage_info.dart';
import 'package:fyle/domain/models/transfer_item.dart';
import 'package:fyle/state/app_controller.dart';
import 'package:fyle/state/browse_controller.dart';
import 'package:fyle/state/overview_controller.dart';
import 'package:fyle/state/storage_analyzer_controller.dart';
import 'package:fyle/state/trash_controller.dart';
import 'package:fyle/state/updater_controller.dart';
import 'package:fyle/state/vault_controller.dart';
import 'package:fyle/state/wifi_bridge_controller.dart';
import 'package:fyle/ui/core/theme/fyle_theme.dart';
import 'package:fyle/ui/features/tools/wifi_bridge_screen.dart';

class _FakeNativePlatformService extends NativePlatformService {
  _FakeNativePlatformService({required this.granted});

  bool granted;

  @override
  Future<bool> hasStoragePermission() async => granted;

  @override
  Future<bool> requestStoragePermission() async {
    granted = true;
    return true;
  }

  @override
  Future<EnvironmentPaths?> getEnvironmentPaths() async =>
      const EnvironmentPaths(
        rootPath: '/fake/root',
        filesDir: '',
        cacheDir: '',
        sdkInt: 34,
      );

  @override
  Future<String?> getWifiIpAddress() async => '192.168.100.244';

  @override
  Future<StorageVolumeInfo> getStorageStats() async => const StorageVolumeInfo(
        totalBytes: 128000000000,
        usedBytes: 64000000000,
        freeBytes: 64000000000,
      );

  @override
  Future<List<CategorySummary>> getCategorySummaries() async =>
      FileCategory.values
          .map((c) => CategorySummary(category: c, count: 12, totalBytes: 2000000000))
          .toList();

  @override
  Future<List<FileEntry>> getRecentFiles({int limit = 15}) async => [
        FileEntry(
          path: '/fake/root/Download/report.pdf',
          name: 'report.pdf',
          sizeBytes: 240000,
          modifiedAt: DateTime.now(),
          isDirectory: false,
        ),
      ];
}

class _FakeFileSystemService extends FileSystemService {
  const _FakeFileSystemService();

  @override
  Future<List<FileEntry>> listDirectory(
    String path, {
    bool showHidden = false,
  }) async {
    final now = DateTime.now();
    return [
      FileEntry(
        path: '$path/Download',
        name: 'Download',
        sizeBytes: 0,
        modifiedAt: now,
        isDirectory: true,
      ),
      FileEntry(
        path: '$path/photo.jpg',
        name: 'photo.jpg',
        sizeBytes: 1500000,
        modifiedAt: now,
        isDirectory: false,
      ),
    ];
  }
}

FyleApp _buildTestApp(_FakeNativePlatformService native) {
  final permRepo = PermissionRepository(nativeService: native);
  final storageRepo = StorageRepository(
    nativeService: native,
    fileSystemService: const _FakeFileSystemService(),
  );
  final thumbCache = ThumbnailCacheService(nativeService: native);
  final archiveService = ArchiveService(nativeService: native);
  final vaultService = VaultService(nativeService: native);
  final trashService = TrashService(nativeService: native);
  final prefs = PreferencesService();

  final appController = AppController(
    permissionRepository: permRepo,
    storageRepository: storageRepo,
    thumbnailCache: thumbCache,
    preferencesService: prefs,
  );
  appController.updatePreferences(
    appController.preferences.copyWith(
      lastUpdateCheckMs: DateTime.now().millisecondsSinceEpoch,
    ),
  );

  final overviewController = OverviewController(repository: storageRepo);
  final browseController = BrowseController(
    appController: appController,
    repository: storageRepo,
  );
  final wifiBridgeController = WifiBridgeController(
    appController: appController,
    nativeService: native,
  );
  final storageAnalyzerController = StorageAnalyzerController(
    appController: appController,
    repository: storageRepo,
  );
  final vaultController = VaultController(
    appController: appController,
    vaultService: vaultService,
    nativeService: native,
  );
  final trashController = TrashController(
    appController: appController,
    trashService: trashService,
  );
  final updaterController = UpdaterController(
    appController: appController,
    nativeService: native,
  );

  return FyleApp(
    appController: appController,
    overviewController: overviewController,
    browseController: browseController,
    archiveService: archiveService,
    wifiBridgeController: wifiBridgeController,
    storageAnalyzerController: storageAnalyzerController,
    vaultController: vaultController,
    trashController: trashController,
    updaterController: updaterController,
    nativeService: native,
  );
}

void main() {
  testWidgets(
      'Shows onboarding when permission denied, transitions to clean Overview header when granted',
      (tester) async {
    final native = _FakeNativePlatformService(granted: false);
    final app = _buildTestApp(native);
    await app.appController.initialize();
    app.appController.updatePreferences(
      app.appController.preferences.copyWith(
        lastUpdateCheckMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.text('Manage your files\nin a simple way'), findsOneWidget);
    expect(find.bySemanticsLabel('Grant All Files Access'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Grant All Files Access'));
    await tester.pumpAndSettle();

    // Clean single-line "Fyle" header with zero greetings or emojis
    expect(find.text('Fyle'), findsOneWidget);
    expect(find.textContaining('Good morning'), findsNothing);
    expect(find.textContaining('Good afternoon'), findsNothing);
    expect(find.textContaining('Good evening'), findsNothing);
    expect(find.textContaining('👋'), findsNothing);

    expect(find.text('INTERNAL STORAGE'), findsOneWidget);
    expect(find.text('Used'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Analyze'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(find.text('Docs'), findsOneWidget);
    expect(find.text('Images'), findsOneWidget);

    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('APKs'), findsOneWidget);
    expect(find.text('Archives'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Recent'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('report.pdf'), findsOneWidget);

    // Slide horizontally across the FloatingDock from Overview (0) -> Tools (2)
    final dockCenter = tester.getCenter(find.bySemanticsLabel('Browse'));
    final gesture = await tester.startGesture(Offset(dockCenter.dx - 68, dockCenter.dy));
    await gesture.moveTo(Offset(dockCenter.dx + 68, dockCenter.dy));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Wi-Fi PC Bridge'), findsOneWidget);
  });

  testWidgets('Browse header, Tools 1+2x2 Bento grid, and Settings copy are exact',
      (tester) async {
    final native = _FakeNativePlatformService(granted: true);
    final app = _buildTestApp(native);
    await app.appController.initialize();
    app.appController.updatePreferences(
      app.appController.preferences.copyWith(
        lastUpdateCheckMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Browse'));
    await tester.pumpAndSettle();

    expect(find.text('My Files'), findsOneWidget);
    expect(find.textContaining('👍'), findsNothing);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('photo.jpg'), findsOneWidget);
    expect(find.bySemanticsLabel('Create new folder'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Tools'));
    await tester.pumpAndSettle();

    expect(find.text('Wi-Fi PC Bridge'), findsOneWidget);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.text('Open Bridge'), findsOneWidget);
    expect(find.text('Storage Analyzer'), findsOneWidget);
    expect(find.text('Private Vault'), findsOneWidget);
    expect(find.text('Recycle Bin'), findsOneWidget);
    expect(find.text('APK Extractor'), findsOneWidget);

    // Open Settings and verify refinements
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Display Name'), findsNothing);
    expect(find.text('Show hidden dotfiles in Browse'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Aashu Kumar'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Aashu Kumar'), findsOneWidget);
    expect(find.text('@IconicAashu'), findsNothing);
    expect(find.text('Creator & Developer of Fyle'), findsOneWidget);
  });

  testWidgets('WifiBridgeScreen live hero card renders without overflow on narrow phones',
      (tester) async {
    tester.view.physicalSize = const Size(340, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final native = _FakeNativePlatformService(granted: true);
    final app = _buildTestApp(native);
    await tester.runAsync(() async {
      await app.appController.initialize();
      await app.wifiBridgeController.start();
    });
    app.wifiBridgeController.addFilesToQuickShare([
      FileEntry(
        path: '/fake/root/DCIM/sunset.png',
        name: 'sunset.png',
        sizeBytes: 2450000,
        modifiedAt: DateTime.now(),
        isDirectory: false,
      ),
    ]);
    app.wifiBridgeController.recordTransferUpdate(
      TransferItem(
        id: 't1',
        fileName: 'clip.mp4',
        filePath: '/fake/root/DCIM/clip.mp4',
        direction: TransferDirection.outgoing,
        bytesTransferred: 500,
        totalBytes: 1000,
        speedBytesPerSec: 12000000,
        status: TransferStatus.active,
        timestamp: DateTime.now(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: FyleTheme.light(),
        home: WifiBridgeScreen(
          controller: app.wifiBridgeController,
          storageRepository: app.appController.storageRepository,
          thumbnailCache: app.appController.thumbnailCache,
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Bridge is Live'), findsOneWidget);
    expect(find.text('+ Send Files to PC'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Ready on PC'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Ready on PC'), findsOneWidget);

    await tester.runAsync(() => app.wifiBridgeController.stop());
  });
}
