import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/services/archive_service.dart';
import '../data/services/native_platform_service.dart';
import '../domain/models/app_preferences.dart';
import '../state/app_controller.dart';
import '../state/browse_controller.dart';
import '../state/overview_controller.dart';
import '../state/storage_analyzer_controller.dart';
import '../state/trash_controller.dart';
import '../state/updater_controller.dart';
import '../state/vault_controller.dart';
import '../state/wifi_bridge_controller.dart';
import '../ui/core/theme/fyle_theme.dart';
import '../ui/features/onboarding/permission_onboarding_screen.dart';
import '../ui/features/shell/main_shell_screen.dart';

class FyleApp extends StatefulWidget {
  const FyleApp({
    super.key,
    required this.appController,
    required this.overviewController,
    required this.browseController,
    required this.archiveService,
    required this.wifiBridgeController,
    required this.storageAnalyzerController,
    required this.vaultController,
    required this.trashController,
    required this.updaterController,
    required this.nativeService,
  });

  final AppController appController;
  final OverviewController overviewController;
  final BrowseController browseController;
  final ArchiveService archiveService;
  final WifiBridgeController wifiBridgeController;
  final StorageAnalyzerController storageAnalyzerController;
  final VaultController vaultController;
  final TrashController trashController;
  final UpdaterController updaterController;
  final NativePlatformService nativeService;

  @override
  State<FyleApp> createState() => _FyleAppState();
}

class _FyleAppState extends State<FyleApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Auto-lock Private Vault immediately on background or screen-off.
      widget.vaultController.handleAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      widget.appController.refreshPermission();
      widget.vaultController.handleAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  ThemeMode _resolveThemeMode(AppThemePreference pref) {
    return switch (pref) {
      AppThemePreference.system => ThemeMode.system,
      AppThemePreference.dark => ThemeMode.dark,
      AppThemePreference.light => ThemeMode.light,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Fyle',
          debugShowCheckedModeBanner: false,
          themeMode: _resolveThemeMode(widget.appController.preferences.themePreference),
          theme: FyleTheme.light(),
          darkTheme: FyleTheme.dark(),
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: FyleTheme.overlayStyleFor(brightness),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: widget.appController.isBootstrapping
              ? Scaffold(
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  body: const SizedBox.shrink(),
                )
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: widget.appController.hasPermission
                      ? MainShellScreen(
                          key: const ValueKey('main_shell'),
                          appController: widget.appController,
                          overviewController: widget.overviewController,
                          browseController: widget.browseController,
                          archiveService: widget.archiveService,
                          wifiBridgeController: widget.wifiBridgeController,
                          storageAnalyzerController:
                              widget.storageAnalyzerController,
                          vaultController: widget.vaultController,
                          trashController: widget.trashController,
                          updaterController: widget.updaterController,
                          nativeService: widget.nativeService,
                        )
                      : PermissionOnboardingScreen(
                          key: const ValueKey('onboarding'),
                          appController: widget.appController,
                        ),
                ),
        );
      },
    );
  }
}
