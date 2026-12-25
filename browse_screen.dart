import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/archive_service.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/browse_options.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/app_controller.dart';
import '../../../state/browse_controller.dart';
import '../../../state/trash_controller.dart';
import '../../../state/vault_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_list_tile.dart';
import '../../core/widgets/fyle_icons.dart';
import '../tools/private_vault_screen.dart';
import '../viewers/media_viewer_launcher.dart';
import 'widgets/breadcrumb_bar.dart';
import 'widgets/file_dialogs.dart';
import 'widgets/selection_action_bar.dart';
import 'widgets/zip_sheets.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({
    super.key,
    required this.appController,
    required this.controller,
    required this.repository,
    required this.thumbnailCache,
    required this.archiveService,
    required this.vaultController,
    required this.trashController,
    required this.nativeService,
  });

  final AppController appController;
  final BrowseController controller;
  final StorageRepository repository;
  final ThumbnailCacheService thumbnailCache;
  final ArchiveService archiveService;
  final VaultController vaultController;
  final TrashController trashController;
  final NativePlatformService nativeService;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  /// In-memory async folder metadata cache (`"23 items • 789 MB"` or `"4 items"`).
  final Map<String, String> _folderMetaCache = {};
  final Set<String> _folderMetaPending = {};
  bool _isFabVisible = true;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.reverse && _isFabVisible) {
        setState(() => _isFabVisible = false);
      } else if (notification.direction == ScrollDirection.forward &&
          !_isFabVisible) {
        setState(() => _isFabVisible = true);
      }
    } else if (notification.metrics.pixels <= 8 && !_isFabVisible) {
      setState(() => _isFabVisible = true);
    }
    return false;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _resolveFolderMetaAsync(FileEntry entry) {
    if (!entry.isDirectory) return;
    if (_folderMetaCache.containsKey(entry.path) ||
        _folderMetaPending.contains(entry.path)) {
      return;
    }
    _folderMetaPending.add(entry.path);

    // Off-frame async shallow scan so build() and fast 120Hz scrolling never stall.
    Future<void>.delayed(Duration.zero, () async {
      try {
        final dir = Directory(entry.path);
        var items = 0;
        var bytes = 0;
        const maxScan = 160;
        await for (final child in dir.list(followLinks: false)) {
          items++;
          if (items <= maxScan) {
            final st = await child.stat();
            if (st.type == FileSystemEntityType.file) {
              bytes += st.size;
            }
          } else {
            break;
          }
        }
        final countLabel = items > maxScan
            ? '$maxScan+ items'
            : FyleFormatters.formatCount(items, 'item');
        final label = items == 0
            ? 'Empty'
            : (bytes > 0
                ? '$countLabel • ${FyleFormatters.formatBytes(bytes)}'
                : countLabel);
        if (!mounted) return;
        _folderMetaCache[entry.path] = label;
        _folderMetaPending.remove(entry.path);
        setState(() {});
      } catch (_) {
        _folderMetaPending.remove(entry.path);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final c = widget.controller;

    return ListenableBuilder(
      listenable: Listenable.merge([c, widget.appController]),
      builder: (context, _) {
        final entries = c.visibleEntries;
        final isSelecting = c.isMultiSelectMode;
        final hasClipboard = widget.appController.clipboard != null;
        final atRoot = !c.canNavigateUp;
        final currentFolderTitle = atRoot
            ? 'My Files'
            : (c.breadcrumbs.isNotEmpty ? c.breadcrumbs.last.label : 'Folders');
        // Generous bottom clearance (150dp+) so rows never clip behind FloatingDock or FAB.
        final listBottomClearance =
            bottomPad + (isSelecting ? 112 : (hasClipboard ? 220 : 150));
        final fabBottom = bottomPad > 0 ? bottomPad + 94.0 : 112.0;
        final showFab = !isSelecting && _isFabVisible;

        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bold Header (26sp ExtraBold + 48x48 Search & Sort/View buttons)
                Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 18, 20, 14),
                  child: AnimatedSwitcher(
                    duration: FylePhysics.fastDuration,
                    child: isSelecting
                        ? _SelectionHeader(
                            key: const ValueKey('select_header'),
                            count: c.selectedCount,
                            totalCount: entries.length,
                            onClose: c.clearSelection,
                            onSelectAll: c.selectAll,
                          )
                        : _BrowseHeader(
                            key: ValueKey('browse_header_$currentFolderTitle'),
                            title: currentFolderTitle,
                            isSearchOpen: c.isSearchBarVisible,
                            viewMode: c.viewMode,
                            sortField: c.sortField,
                            sortDirection: c.sortDirection,
                            showHidden: c.showHidden,
                            onToggleSearch: () {
                              if (c.isSearchBarVisible) {
                                _searchController.clear();
                                c.closeSearch();
                              } else {
                                c.openSearch();
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => _searchFocus.requestFocus(),
                                );
                              }
                            },
                            onToggleViewMode: c.toggleViewMode,
                            onSortSelected: c.setSort,
                            onToggleHidden: c.toggleShowHidden,
                          ),
                  ),
                ),

                // Expandable instant search bar with local/global scope toggle
                AnimatedSize(
                  duration: FylePhysics.fastDuration,
                  curve: FylePhysics.smoothOut,
                  child: c.isSearchBarVisible
                      ? _SearchPanel(
                          controller: _searchController,
                          focusNode: _searchFocus,
                          isGlobal: c.searchGlobal,
                          onChanged: c.onSearchQueryChanged,
                          onToggleGlobal: c.setSearchGlobal,
                          onClear: () {
                            _searchController.clear();
                            c.onSearchQueryChanged('');
                          },
                        )
                      : const SizedBox.shrink(),
                ),

                // Breadcrumb strip shown cleanly inside subfolders
                if (!c.isSearchBarVisible && !atRoot) ...[
                  BreadcrumbBar(
                    segments: c.breadcrumbs,
                    onTapSegment: c.navigateTo,
                  ),
                  const SizedBox(height: 10),
                ],

                // Chunky bold Folder / File cards list or grid
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _handleScrollNotification,
                    child: RefreshIndicator(
                      color: FyleColors.purpleSolid,
                      backgroundColor: p.surface,
                      onRefresh: () {
                        _folderMetaCache.clear();
                        return c.loadCurrentDirectory(keepSelection: true);
                      },
                      child: _buildBody(
                        context,
                        entries: entries,
                        bottomClearance: listBottomClearance,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // 60x60 glowing purple gradient FAB (+) cleanly above FloatingDock
            // Auto-hides smoothly on scroll down so it never blocks a row's ⋮ menu.
            Positioned(
              right: 20,
              bottom: fabBottom,
              child: RepaintBoundary(
                child: AnimatedScale(
                  duration: FylePhysics.fastDuration,
                  curve: FylePhysics.smoothOut,
                  scale: showFab ? 1.0 : 0.0,
                  child: AnimatedOpacity(
                    duration: FylePhysics.fastDuration,
                    opacity: showFab ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: !showFab,
                      child: Semantics(
                        label: 'Create new folder',
                        button: true,
                        child: PressableScale(
                          hapticOnTap: true,
                          pressedScale: 0.91,
                          onTap: _handleCreateFolder,
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: FyleColors.purpleGradient,
                              boxShadow: FyleColors.purpleFabShadow,
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Floating bottom multi-select action bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedSlide(
                duration: FylePhysics.mediumDuration,
                curve: FylePhysics.springCurve,
                offset: isSelecting ? Offset.zero : const Offset(0, 1.35),
                child: AnimatedOpacity(
                  duration: FylePhysics.fastDuration,
                  opacity: isSelecting ? 1.0 : 0.0,
                  child: IgnorePointer(
                    ignoring: !isSelecting,
                    child: SelectionActionBar(
                      selectedCount: c.selectedCount,
                      hasOnlyFiles: c.selectedEntries.isNotEmpty &&
                          c.selectedEntries.every((e) => !e.isDirectory),
                      onCopy: () {
                        c.queueCopy();
                        _showSnack('Copied to clipboard');
                      },
                      onMove: () {
                        c.queueMove();
                        _showSnack('Ready to move — navigate and tap Paste Here');
                      },
                      onRename: _handleRename,
                      onDelete: _handleDelete,
                      onShare: () async {
                        final ok = await c.shareSelected();
                        if (!ok && mounted) {
                          _showSnack('Unable to share selected items');
                        }
                      },
                      onZip: _handleCompressZip,
                      onMoveToVault: _handleMoveToVault,
                      onCreateFolder: _handleCreateFolder,
                      onProperties: () {
                        final items = c.selectedEntries;
                        if (items.length == 1) {
                          showPropertiesSheet(
                            context,
                            entry: items.first,
                            repository: widget.repository,
                          );
                        }
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required List<FileEntry> entries,
    required double bottomClearance,
  }) {
    final p = context.fyle;
    final c = widget.controller;

    if (c.isLoading && entries.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: FyleColors.purpleSolid,
        ),
      );
    }

    if (c.isSearchBarVisible && c.searchQuery.trim().isNotEmpty && c.isSearching) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: FyleColors.purpleSolid,
        ),
      );
    }

    if (entries.isEmpty) {
      return SingleChildScrollView(
        physics: FylePhysics.scrollPhysics,
        padding: EdgeInsets.only(top: 64, bottom: bottomClearance),
        child: EmptyState(
          icon: c.isSearchBarVisible
              ? Icons.search_off_rounded
              : Icons.folder_open_rounded,
          title: c.isSearchBarVisible
              ? (c.searchQuery.trim().isEmpty
                  ? 'Type to search files'
                  : 'No matching files')
              : 'This folder is empty',
          message: c.isSearchBarVisible
              ? (c.searchGlobal
                  ? 'Searching across all internal storage.'
                  : 'Searching inside the current folder.')
              : 'Tap + to create a new folder here.',
        ),
      );
    }

    if (c.viewMode == ViewMode.grid) {
      return GridView.builder(
        physics: FylePhysics.scrollPhysics,
        scrollCacheExtent: const ScrollCacheExtent.pixels(900),
        addAutomaticKeepAlives: false,
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomClearance),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          final selected = c.selectedPaths.contains(entry.path);
          return FileGridCard(
            entry: entry,
            thumbnailCache: widget.thumbnailCache,
            isSelected: selected,
            selectionMode: c.isMultiSelectMode,
            onTap: () => _handleEntryTap(entry),
            onLongPress: () {
              if (c.isMultiSelectMode) {
                c.toggleSelection(entry);
              } else {
                c.startSelection(entry);
              }
            },
          );
        },
      );
    }

    // O(1) fixed-extent layout for locked 120Hz scrolling!
    return ListView.builder(
      physics: FylePhysics.scrollPhysics,
      scrollCacheExtent: const ScrollCacheExtent.pixels(900),
      addAutomaticKeepAlives: false,
      itemExtent: 104, // 90dp chunky card + 14dp gap
      padding: EdgeInsets.only(top: 2, bottom: bottomClearance),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        if (entry.isDirectory) _resolveFolderMetaAsync(entry);
        final selected = c.selectedPaths.contains(entry.path);
        final showSearchPath = c.isSearchBarVisible && c.searchGlobal;
        final subtitle = showSearchPath
            ? entry.parentPath
            : (entry.isDirectory ? _folderMetaCache[entry.path] : null);

        return FileListTile(
          entry: entry,
          thumbnailCache: widget.thumbnailCache,
          isSelected: selected,
          selectionMode: c.isMultiSelectMode,
          subtitleOverride: subtitle,
          cardHeight: 90,
          verticalMargin: 7,
          horizontalPadding: 16,
          thumbSize: 56,
          onTap: () => _handleEntryTap(entry),
          onLongPress: () {
            if (c.isMultiSelectMode) {
              c.toggleSelection(entry);
            } else {
              c.startSelection(entry);
            }
          },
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
              onPressed: () => _showEntryQuickMenu(entry),
            ),
          ),
        );
      },
    );
  }

  void _showEntryQuickMenu(FileEntry entry) {
    FyleHaptics.medium();
    final p = context.fyle;
    final c = widget.controller;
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
              if (!entry.isDirectory)
                ListTile(
                  leading: const Icon(Icons.open_in_new_rounded),
                  title: const Text('Open With'),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.nativeService.openFile(entry.path);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: const Text('Rename'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.clearSelection();
                  c.startSelection(entry);
                  _handleRename();
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.appController.setClipboard(
                    [entry],
                    ClipboardOperation.copy,
                  );
                  _showSnack('Copied to clipboard');
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_file_move_rounded),
                title: const Text('Move'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.appController.setClipboard(
                    [entry],
                    ClipboardOperation.move,
                  );
                  _showSnack('Ready to move — navigate and tap Paste Here');
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder_zip_outlined),
                title: const Text('Compress to ZIP'),
                onTap: () {
                  Navigator.pop(ctx);
                  _compressEntries([entry]);
                },
              ),
              if (!entry.isDirectory)
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('Move to Vault'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _moveEntriesToVault([entry]);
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
                    repository: widget.repository,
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
                  if (action == DeleteAction.cancel || !mounted) return;
                  if (action == DeleteAction.moveToTrash) {
                    final result = await widget.trashController.moveToTrash([entry]);
                    if (!mounted) return;
                    _folderMetaCache.remove(entry.path);
                    await c.loadCurrentDirectory();
                    if (mounted) {
                      _showSnack(
                        result.hasErrors
                            ? (result.errorMessage ?? 'Could not move to Trash')
                            : 'Moved to Recycle Bin',
                      );
                    }
                  } else {
                    await widget.repository.deleteEntries([entry]);
                    _folderMetaCache.remove(entry.path);
                    widget.appController.bumpStorageRevision();
                    await c.loadCurrentDirectory();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleEntryTap(FileEntry entry) async {
    final c = widget.controller;
    if (c.isMultiSelectMode) {
      c.toggleSelection(entry);
      return;
    }
    if (!entry.isDirectory && ArchiveService.isZipFileName(entry.name)) {
      final result = await showZipPreviewSheet(
        context,
        zipEntry: entry,
        archiveService: widget.archiveService,
      );
      if (result != null && mounted) {
        FyleHaptics.light();
        widget.appController.bumpStorageRevision();
        await c.loadCurrentDirectory();
        if (mounted) {
          _showSnack('Extracted ${result.extractedCount} files');
        }
      }
      return;
    }
    if (!entry.isDirectory && isBuiltInMedia(entry)) {
      await openEntryInFyleViewer(
        context,
        entry: entry,
        siblings: c.visibleEntries,
        nativeService: widget.nativeService,
        repository: widget.repository,
        trashController: widget.trashController,
        onDeleted: () {
          widget.appController.bumpStorageRevision();
          c.loadCurrentDirectory();
        },
      );
      return;
    }
    await c.openEntry(entry);
  }

  Future<void> _handleCompressZip() async {
    final items = widget.controller.selectedEntries;
    if (items.isEmpty) return;
    await _compressEntries(items);
  }

  Future<void> _compressEntries(List<FileEntry> items) async {
    final c = widget.controller;
    try {
      final res = await runCompressWithProgress(
        context,
        archiveService: widget.archiveService,
        entries: items,
        destinationDir: c.currentPath,
      );
      if (res != null && mounted) {
        c.clearSelection();
        widget.appController.bumpStorageRevision();
        await c.loadCurrentDirectory();
        if (mounted) {
          FyleHaptics.light();
          _showSnack('Created archive (${res.entryCount} items)');
        }
      }
    } catch (e) {
      if (mounted) _showSnack('ZIP failed: $e');
    }
  }

  Future<void> _handleMoveToVault() async {
    final items = widget.controller.selectedEntries
        .where((e) => !e.isDirectory)
        .toList();
    if (items.isEmpty) return;
    await _moveEntriesToVault(items);
  }

  Future<void> _moveEntriesToVault(List<FileEntry> items) async {
    final c = widget.controller;
    await widget.vaultController.refreshConfig();
    if (!mounted) return;
    if (!widget.vaultController.isSetup) {
      _showSnack('Set up your Private Vault PIN first');
      await Navigator.of(context).push(
        FylePhysics.pageRoute<void>(
          (_) => PrivateVaultScreen(
            appController: widget.appController,
            controller: widget.vaultController,
            storageRepository: widget.repository,
            nativeService: widget.nativeService,
          ),
        ),
      );
      if (!mounted || !widget.vaultController.isSetup) return;
    }

    final moved = await widget.vaultController.moveEntriesToVault(items);
    if (!mounted) return;
    c.clearSelection();
    await c.loadCurrentDirectory();
    if (mounted) {
      FyleHaptics.light();
      _showSnack('Moved $moved file${moved == 1 ? '' : 's'} to Private Vault');
    }
  }

  Future<void> _handleCreateFolder() async {
    final name = await showTextInputDialog(
      context,
      title: 'New folder',
      hint: 'Folder name',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    final error = await widget.controller.createFolder(name);
    if (!mounted) return;
    if (error != null) {
      _showSnack(error);
    } else {
      FyleHaptics.light();
      _showSnack('Created "$name"');
    }
  }

  Future<void> _handleRename() async {
    final items = widget.controller.selectedEntries;
    if (items.length != 1) return;
    final nextName = await showTextInputDialog(
      context,
      title: 'Rename',
      hint: 'New name',
      confirmLabel: 'Rename',
      initialValue: items.first.name,
    );
    if (nextName == null || !mounted) return;
    final error = await widget.controller.renameSelected(nextName);
    if (!mounted) return;
    if (error != null) {
      _showSnack(error);
    } else {
      FyleHaptics.light();
    }
  }

  Future<void> _handleDelete() async {
    final items = widget.controller.selectedEntries;
    if (items.isEmpty) return;
    final action = await showDeleteActionDialog(
      context,
      count: items.length,
      singleName: items.length == 1 ? items.first.name : null,
    );
    if (action == DeleteAction.cancel || !mounted) return;
    if (action == DeleteAction.moveToTrash) {
      final result = await widget.trashController.moveToTrash(items);
      if (!mounted) return;
      widget.controller.clearSelection();
      await widget.controller.loadCurrentDirectory();
      if (!mounted) return;
      if (result.hasErrors) {
        _showSnack(result.errorMessage ?? 'Some items could not be trashed');
      } else {
        FyleHaptics.light();
        _showSnack(
          'Moved ${result.successCount} item${result.successCount == 1 ? '' : 's'} to Recycle Bin',
        );
      }
      return;
    }
    final result = await widget.controller.deleteSelected();
    if (!mounted) return;
    if (result.hasErrors) {
      _showSnack(result.errorMessage ?? 'Some items could not be deleted');
    } else {
      FyleHaptics.light();
      _showSnack(
        'Deleted ${result.successCount} item${result.successCount == 1 ? '' : 's'}',
      );
    }
  }

  void _showSnack(String message) {
    final p = context.fyle;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 96),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            message,
            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

class _BrowseHeader extends StatelessWidget {
  const _BrowseHeader({
    super.key,
    required this.title,
    required this.isSearchOpen,
    required this.viewMode,
    required this.sortField,
    required this.sortDirection,
    required this.showHidden,
    required this.onToggleSearch,
    required this.onToggleViewMode,
    required this.onSortSelected,
    required this.onToggleHidden,
  });

  final String title;
  final bool isSearchOpen;
  final ViewMode viewMode;
  final SortField sortField;
  final SortDirection sortDirection;
  final bool showHidden;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleViewMode;
  final ValueChanged<SortField> onSortSelected;
  final VoidCallback onToggleHidden;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: p.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        OutlinedHeaderButton(
          icon: isSearchOpen ? Icons.close_rounded : Icons.search_rounded,
          semanticLabel: 'Search',
          onTap: onToggleSearch,
        ),
        const SizedBox(width: 10),
        PopupMenuButton<String>(
          tooltip: 'View & Sort',
          padding: EdgeInsets.zero,
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: p.border),
          ),
          onSelected: (value) {
            FyleHaptics.selection();
            if (value == 'view') {
              onToggleViewMode();
            } else if (value == 'hidden') {
              onToggleHidden();
            } else {
              for (final f in SortField.values) {
                if (f.name == value) {
                  onSortSelected(f);
                  break;
                }
              }
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'view',
              child: Row(
                children: [
                  Icon(
                    viewMode == ViewMode.list
                        ? Icons.grid_view_rounded
                        : Icons.view_list_rounded,
                    size: 18,
                    color: p.textPrimary,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    viewMode == ViewMode.list ? 'Grid view' : 'List view',
                    style: TextStyle(color: p.textPrimary),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            for (final field in SortField.values)
              PopupMenuItem<String>(
                value: field.name,
                child: Row(
                  children: [
                    Icon(
                      sortField == field
                          ? (sortDirection == SortDirection.ascending
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded)
                          : Icons.sort_rounded,
                      size: 17,
                      color: sortField == field
                          ? FyleColors.purpleSolid
                          : p.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Sort by ${field.label}',
                      style: TextStyle(
                        color: sortField == field
                            ? FyleColors.purpleSolid
                            : p.textPrimary,
                        fontWeight: sortField == field
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'hidden',
              child: Row(
                children: [
                  Icon(
                    showHidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 17,
                    color: showHidden
                        ? FyleColors.purpleSolid
                        : p.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    showHidden ? 'Hide dotfiles' : 'Show dotfiles',
                    style: TextStyle(
                      color: showHidden
                          ? FyleColors.purpleSolid
                          : p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: p.border, width: 1.0),
              boxShadow: p.isDark
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x0A1A1D26),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
            ),
            child: Icon(Icons.tune_rounded, size: 22, color: p.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _SelectionHeader extends StatelessWidget {
  const _SelectionHeader({
    super.key,
    required this.count,
    required this.totalCount,
    required this.onClose,
    required this.onSelectAll,
  });

  final int count;
  final int totalCount;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;

  @override
  Widget build(BuildContext context) {
    final allSelected = count == totalCount && totalCount > 0;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          OutlinedHeaderButton(
            icon: Icons.close_rounded,
            semanticLabel: 'Cancel selection',
            onTap: onClose,
          ),
          const SizedBox(width: 12),
          Text(
            '$count selected',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const Spacer(),
          PressableScale(
            hapticOnTap: true,
            onTap: onSelectAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                allSelected ? 'None' : 'All',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: FyleColors.purpleSolid,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({
    required this.controller,
    required this.focusNode,
    required this.isGlobal,
    required this.onChanged,
    required this.onToggleGlobal,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isGlobal;
  final ValueChanged<String> onChanged;
  final ValueChanged<bool> onToggleGlobal;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Column(
        children: [
          Container(
            height: 48,
            decoration: p.cardDecoration(radius: 16),
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 15),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: isGlobal
                    ? 'Search all internal storage…'
                    : 'Search current folder…',
                hintStyle: Theme.of(context).textTheme.bodyMedium,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
                suffixIcon: controller.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: p.textSecondary,
                        ),
                        onPressed: onClear,
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _ScopeChip(
                label: 'This folder',
                selected: !isGlobal,
                onTap: () => onToggleGlobal(false),
              ),
              const SizedBox(width: 8),
              _ScopeChip(
                label: 'Global',
                selected: isGlobal,
                onTap: () => onToggleGlobal(true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      hapticOnTap: true,
      pressedScale: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: FylePhysics.fastDuration,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? FyleColors.purpleSolid : p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? FyleColors.purpleSolid : p.border,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? Colors.white : p.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
