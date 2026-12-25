import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/fyle_app.dart';
import 'data/repositories/permission_repository.dart';
import 'data/repositories/storage_repository.dart';
import 'data/services/archive_service.dart';
import 'data/services/native_platform_service.dart';
import 'data/services/preferences_service.dart';
import 'data/services/thumbnail_cache_service.dart';
import 'data/services/trash_service.dart';
import 'data/services/vault_service.dart';
import 'state/app_controller.dart';
import 'state/browse_controller.dart';
import 'state/overview_controller.dart';
import 'state/storage_analyzer_controller.dart';
import 'state/trash_controller.dart';
import 'state/updater_controller.dart';
import 'state/vault_controller.dart';
import 'state/wifi_bridge_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable full edge-to-edge layout with transparent system bars.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final nativeService = NativePlatformService();
  final permissionRepository = PermissionRepository(nativeService: nativeService);
  final storageRepository = StorageRepository(nativeService: nativeService);
  final thumbnailCache = ThumbnailCacheService(nativeService: nativeService);
  final archiveService = ArchiveService(nativeService: nativeService);
  final vaultService = VaultService(nativeService: nativeService);
  final trashService = TrashService(nativeService: nativeService);
  final preferencesService = PreferencesService();

  final appController = AppController(
    permissionRepository: permissionRepository,
    storageRepository: storageRepository,
    thumbnailCache: thumbnailCache,
    preferencesService: preferencesService,
  );
  final overviewController = OverviewController(repository: storageRepository);
  final browseController = BrowseController(
    appController: appController,
    repository: storageRepository,
  );
  final wifiBridgeController = WifiBridgeController(
    appController: appController,
    nativeService: nativeService,
  );
  final storageAnalyzerController = StorageAnalyzerController(
    appController: appController,
    repository: storageRepository,
  );
  final vaultController = VaultController(
    appController: appController,
    vaultService: vaultService,
    nativeService: nativeService,
  );
  final trashController = TrashController(
    appController: appController,
    trashService: trashService,
  );
  final updaterController = UpdaterController(
    appController: appController,
    nativeService: nativeService,
  );

  await appController.initialize();

  runApp(
    FyleApp(
      appController: appController,
      overviewController: overviewController,
      browseController: browseController,
      archiveService: archiveService,
      wifiBridgeController: wifiBridgeController,
      storageAnalyzerController: storageAnalyzerController,
      vaultController: vaultController,
      trashController: trashController,
      updaterController: updaterController,
      nativeService: nativeService,
    ),
  );
}
