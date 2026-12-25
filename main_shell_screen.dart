import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/archive_service.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../state/app_controller.dart';
import '../../../state/browse_controller.dart';
import '../../../state/overview_controller.dart';
import '../../../state/storage_analyzer_controller.dart';
import '../../../state/trash_controller.dart';
import '../../../state/updater_controller.dart';
import '../../../state/vault_controller.dart';
import '../../../state/wifi_bridge_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/widgets/floating_dock.dart';
import '../browse/browse_screen.dart';
import '../browse/widgets/clipboard_pill.dart';
import '../overview/overview_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/widgets/update_sheet.dart';
import '../tools/tools_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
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
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _lastRevision = -1;

  @override
  void initState() {
    super.initState();
    _lastRevision = widget.appController.storageRevision;
    widget.appController.addListener(_onAppChanged);
    widget.overviewController.load();
    widget.browseController.initializeRoot();
    widget.vaultController.initialize();
    widget.trashController.initialize();
    _checkUpdatesQuietly();
  }

  Future<void> _checkUpdatesQuietly() async {
    final info = await widget.updaterController.checkPeriodically();
    if (info != null && mounted) {
      showUpdateBottomSheet(
        context,
        info: info,
        controller: widget.updaterController,
      );
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      FylePhysics.pageRoute<void>(
        (_) => SettingsScreen(
          appController: widget.appController,
          updaterController: widget.updaterController,
          nativeService: widget.nativeService,
        ),
      ),
    );
  }

  void _onAppChanged() {
    final rev = widget.appController.storageRevision;
    if (rev != _lastRevision) {
      _lastRevision = rev;
      widget.overviewController.load(force: true);
    }
  }

  @override
  void dispose() {
    widget.appController.removeListener(_onAppChanged);
    super.dispose();
  }

  Future<bool> _handleBackPressed() async {
    if (widget.appController.activeTab == 1) {
      final consumed = await widget.browseController.navigateUp();
      if (consumed) return false;
    }
    if (widget.appController.activeTab != 0) {
      widget.appController.setActiveTab(0);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final app = widget.appController;
    final browse = widget.browseController;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final dockBottom = bottomInset > 0 ? bottomInset + 10.0 : 18.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _handleBackPressed();
        if (shouldExit) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: p.background,
        extendBody: true,
        resizeToAvoidBottomInset: false,
        body: ListenableBuilder(
          listenable: Listenable.merge([app, browse]),
          builder: (context, _) {
            final clipboard = app.clipboard;
            final showDock = !(app.activeTab == 1 && browse.isMultiSelectMode);
            final showClipboard =
                clipboard != null && !browse.isMultiSelectMode;

            return Stack(
              children: [
                IndexedStack(
                  index: app.activeTab,
                  children: [
                    _SmoothTabPane(
                      active: app.activeTab == 0,
                      child: OverviewScreen(
                        appController: app,
                        controller: widget.overviewController,
                        repository: app.storageRepository,
                        thumbnailCache: app.thumbnailCache,
                        vaultController: widget.vaultController,
                        trashController: widget.trashController,
                        storageAnalyzerController:
                            widget.storageAnalyzerController,
                        nativeService: widget.nativeService,
                        onOpenSearch: () {
                          app.setActiveTab(1);
                          browse.setSearchGlobal(true);
                          browse.openSearch();
                        },
                        onOpenSettings: _openSettings,
                        onRevealFolderInBrowse: (folderPath) {
                          app.setActiveTab(1);
                          browse.navigateTo(folderPath);
                        },
                      ),
                    ),
                    _SmoothTabPane(
                      active: app.activeTab == 1,
                      child: BrowseScreen(
                        appController: app,
                        controller: browse,
                        repository: app.storageRepository,
                        thumbnailCache: app.thumbnailCache,
                        archiveService: widget.archiveService,
                        vaultController: widget.vaultController,
                        trashController: widget.trashController,
                        nativeService: widget.nativeService,
                      ),
                    ),
                    _SmoothTabPane(
                      active: app.activeTab == 2,
                      child: ToolsScreen(
                        appController: app,
                        storageRepository: app.storageRepository,
                        wifiBridgeController: widget.wifiBridgeController,
                        storageAnalyzerController:
                            widget.storageAnalyzerController,
                        vaultController: widget.vaultController,
                        trashController: widget.trashController,
                        nativeService: widget.nativeService,
                        thumbnailCache: app.thumbnailCache,
                        onOpenSettings: _openSettings,
                        onRevealFolderInBrowse: (folderPath) {
                          app.setActiveTab(1);
                          browse.navigateTo(folderPath);
                        },
                      ),
                    ),
                  ],
                ),

                // Floating clipboard pill above dock when Copy/Move is queued
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: dockBottom + 72,
                  child: Center(
                    child: AnimatedSlide(
                      duration: FylePhysics.mediumDuration,
                      curve: FylePhysics.springCurve,
                      offset: showClipboard
                          ? Offset.zero
                          : const Offset(0, 1.4),
                      child: AnimatedOpacity(
                        duration: FylePhysics.fastDuration,
                        opacity: showClipboard ? 1.0 : 0.0,
                        child: IgnorePointer(
                          ignoring: !showClipboard,
                          child: clipboard == null
                              ? const SizedBox.shrink()
                              : ClipboardPill(
                                  clipboard: clipboard,
                                  isBusy: browse.isOperating,
                                  onPasteHere: () async {
                                    if (app.activeTab != 1) {
                                      app.setActiveTab(1);
                                      return;
                                    }
                                    final res =
                                        await browse.pasteClipboardHere();
                                    if (!context.mounted) return;
                                    final msg = res.hasErrors
                                        ? (res.errorMessage ??
                                            'Some items failed')
                                        : 'Pasted ${res.successCount} item${res.successCount == 1 ? '' : 's'}';
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          behavior: SnackBarBehavior.floating,
                                          backgroundColor: p.surfaceHighlight,
                                          margin: const EdgeInsets.fromLTRB(
                                            20,
                                            0,
                                            20,
                                            96,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          content: Text(
                                            msg,
                                            style: TextStyle(
                                              color: p.textPrimary,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      );
                                  },
                                  onCancel: app.clearClipboard,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Translucent floating bottom navigation dock (3 icon-only tabs)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedSlide(
                    duration: FylePhysics.mediumDuration,
                    curve: FylePhysics.springCurve,
                    offset: showDock ? Offset.zero : const Offset(0, 1.4),
                    child: AnimatedOpacity(
                      duration: FylePhysics.fastDuration,
                      opacity: showDock ? 1.0 : 0.0,
                      child: IgnorePointer(
                        ignoring: !showDock,
                        child: FloatingDock(
                          currentIndex: app.activeTab,
                          onSelect: app.setActiveTab,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Lightweight 160ms opacity + micro-scale wrapper keeping tabs alive in
/// `IndexedStack` with zero-lag transitions during dock scrubbing.
class _SmoothTabPane extends StatelessWidget {
  const _SmoothTabPane({
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedOpacity(
        opacity: active ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: active ? 1.0 : 0.985,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: child,
        ),
      ),
    );
  }
}
