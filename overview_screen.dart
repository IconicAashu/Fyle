import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/file_category.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/app_controller.dart';
import '../../../state/overview_controller.dart';
import '../../../state/storage_analyzer_controller.dart';
import '../../../state/trash_controller.dart';
import '../../../state/vault_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_list_tile.dart';
import '../../core/widgets/fyle_icons.dart';
import '../browse/widgets/file_dialogs.dart';
import '../tools/private_vault_screen.dart';
import '../tools/storage_analyzer_screen.dart';
import '../viewers/media_viewer_launcher.dart';
import 'category_files_screen.dart';
import 'widgets/category_strip.dart';
import 'widgets/storage_donut_gauge.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({
    super.key,
    required this.appController,
    required this.controller,
    required this.repository,
    required this.thumbnailCache,
    required this.vaultController,
    required this.trashController,
    required this.storageAnalyzerController,
    required this.nativeService,
    required this.onRevealFolderInBrowse,
    this.onOpenSearch,
    this.onOpenSettings,
  });

  final AppController appController;
  final OverviewController controller;
  final StorageRepository repository;
  final ThumbnailCacheService thumbnailCache;
  final VaultController vaultController;
  final TrashController trashController;
  final StorageAnalyzerController storageAnalyzerController;
  final NativePlatformService nativeService;
  final ValueChanged<String> onRevealFolderInBrowse;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return ListenableBuilder(
      listenable: Listenable.merge([controller, appController]),
      builder: (context, _) {
        final recent = controller.recentFiles;

        return RefreshIndicator(
          color: FyleColors.purpleSolid,
          backgroundColor: p.surface,
          onRefresh: () => controller.load(force: true),
          child: CustomScrollView(
            physics: FylePhysics.scrollPhysics,
            scrollCacheExtent: const ScrollCacheExtent.pixels(900),
            slivers: [
              // Clean single-line "Fyle" header + 48x48 Search button
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onOpenSettings,
                          child: Text(
                            'Fyle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.9,
                              height: 1.1,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedHeaderButton(
                        icon: Icons.search_rounded,
                        semanticLabel: 'Search files',
                        onTap: onOpenSearch,
                      ),
                    ],
                  ),
                ),
              ),

              // Unified Hero Storage Card (tappable -> Storage Analyzer)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: StorageDonutGauge(
                    volumeInfo: controller.volumeInfo,
                    isLoading: controller.isLoading,
                    onTap: () => Navigator.of(context).push(
                      FylePhysics.pageRoute<void>(
                        (_) => StorageAnalyzerScreen(
                          controller: storageAnalyzerController,
                          thumbnailCache: thumbnailCache,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Balanced 4-column bold pastel Category section + "See all" toggle
              SliverToBoxAdapter(
                child: CategoryStrip(
                  categories: controller.categories,
                  onSelectCategory: (cat) => _openCategory(context, cat),
                ),
              ),

              // Recent Section with balanced 24dp top spacing
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: Text(
                    'Recent',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ),

              if (recent.isEmpty && !controller.isLoading)
                const SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: 'No recent files yet',
                    message: 'Your latest modified files will show up right here.',
                  ),
                )
              else
                SliverFixedExtentList(
                  itemExtent: 100, // 86dp bold card + 14dp total vertical margin
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final entry = recent[index];
                      return FileListTile(
                        entry: entry,
                        thumbnailCache: thumbnailCache,
                        cardHeight: 86,
                        verticalMargin: 7,
                        horizontalPadding: 16,
                        thumbSize: 56,
                        onTap: () => openEntryInFyleViewer(
                          context,
                          entry: entry,
                          siblings: recent,
                          nativeService: nativeService,
                          repository: repository,
                          trashController: trashController,
                          onDeleted: () => appController.bumpStorageRevision(),
                        ),
                        onLongPress: () => _showRecentOptions(context, entry),
                        trailing: SizedBox(
                          width: 34,
                          height: 40,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 22,
                              color: p.textSecondary,
                            ),
                            onPressed: () => _showRecentOptions(context, entry),
                          ),
                        ),
                      );
                    },
                    childCount: recent.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),

              // Generous bottom clearance above the floating dock.
              SliverToBoxAdapter(
                child: SizedBox(height: bottomPad + 124),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openCategory(BuildContext context, FileCategory category) {
    Navigator.of(context).push(
      FylePhysics.pageRoute<void>(
        (_) => CategoryFilesScreen(
          category: category,
          repository: repository,
          thumbnailCache: thumbnailCache,
          nativeService: nativeService,
          trashController: trashController,
          onRevealInBrowse: onRevealFolderInBrowse,
        ),
      ),
    );
  }

  void _showRecentOptions(BuildContext context, FileEntry entry) {
    FyleHaptics.medium();
    final p = context.fyle;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.surfaceHighlight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('Open'),
                onTap: () {
                  Navigator.pop(ctx);
                  openEntryInFyleViewer(
                    context,
                    entry: entry,
                    siblings: controller.recentFiles,
                    nativeService: nativeService,
                    repository: repository,
                    trashController: trashController,
                    onDeleted: () => appController.bumpStorageRevision(),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Open With'),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.openFile(entry);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded),
                title: const Text('Share'),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.shareFile(entry);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: const Text('Rename'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final nextName = await showTextInputDialog(
                    context,
                    title: 'Rename',
                    hint: 'New name',
                    confirmLabel: 'Rename',
                    initialValue: entry.name,
                  );
                  if (nextName == null || !context.mounted) return;
                  try {
                    await repository.renameEntry(entry, nextName);
                    appController.bumpStorageRevision();
                  } catch (e) {
                    if (context.mounted) _showSnack(context, '$e');
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Move to Vault'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await vaultController.refreshConfig();
                  if (!context.mounted) return;
                  if (!vaultController.isSetup) {
                    await Navigator.of(context).push(
                      FylePhysics.pageRoute<void>(
                        (_) => PrivateVaultScreen(
                          appController: appController,
                          controller: vaultController,
                          storageRepository: repository,
                          nativeService: nativeService,
                        ),
                      ),
                    );
                    if (!context.mounted || !vaultController.isSetup) return;
                  }
                  await vaultController.moveEntriesToVault([entry]);
                  if (context.mounted) {
                    _showSnack(context, 'Moved to Private Vault');
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('Properties'),
                onTap: () {
                  Navigator.pop(ctx);
                  showPropertiesSheet(
                    context,
                    entry: entry,
                    repository: repository,
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: FyleColors.danger,
                ),
                title: const Text(
                  'Delete',
                  style: TextStyle(color: FyleColors.danger),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final action = await showDeleteActionDialog(
                    context,
                    count: 1,
                    singleName: entry.name,
                  );
                  if (action == DeleteAction.cancel || !context.mounted) return;
                  if (action == DeleteAction.moveToTrash) {
                    await trashController.moveToTrash([entry]);
                    if (context.mounted) _showSnack(context, 'Moved to Recycle Bin');
                  } else {
                    await repository.deleteEntries([entry]);
                    appController.bumpStorageRevision();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(BuildContext context, String msg) {
    final p = context.fyle;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(msg, style: TextStyle(color: p.textPrimary)),
        ),
      );
  }
}
