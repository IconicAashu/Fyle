import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/browse_options.dart';
import '../../../domain/models/file_category.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/trash_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_list_tile.dart';
import '../browse/widgets/file_dialogs.dart';
import '../viewers/media_viewer_launcher.dart';

class CategoryFilesScreen extends StatefulWidget {
  const CategoryFilesScreen({
    super.key,
    required this.category,
    required this.repository,
    required this.thumbnailCache,
    required this.nativeService,
    this.trashController,
    this.onRevealInBrowse,
  });

  final FileCategory category;
  final StorageRepository repository;
  final ThumbnailCacheService thumbnailCache;
  final NativePlatformService nativeService;
  final TrashController? trashController;
  final ValueChanged<String>? onRevealInBrowse;

  @override
  State<CategoryFilesScreen> createState() => _CategoryFilesScreenState();
}

class _CategoryFilesScreenState extends State<CategoryFilesScreen> {
  List<FileEntry> _allFiles = const [];
  bool _isLoading = true;
  ViewMode _viewMode = ViewMode.list;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _viewMode = (widget.category == FileCategory.images ||
            widget.category == FileCategory.videos)
        ? ViewMode.grid
        : ViewMode.list;
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final files = await widget.repository.getFilesByCategory(widget.category);
    if (!mounted) return;
    setState(() {
      _allFiles = files;
      _isLoading = false;
    });
  }

  List<FileEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _allFiles;
    return _allFiles.where((f) => f.name.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final items = _filtered;

    return Scaffold(
      backgroundColor: p.background,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, topPad + 8, 16, 8),
            child: Row(
              children: [
                PressableScale(
                  hapticOnTap: true,
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.category.label,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        '${items.length} items',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: p.textSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                ),
                PressableScale(
                  hapticOnTap: true,
                  onTap: () {
                    setState(() {
                      _viewMode = _viewMode == ViewMode.list
                          ? ViewMode.grid
                          : ViewMode.list;
                    });
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _viewMode == ViewMode.list
                          ? Icons.grid_view_rounded
                          : Icons.view_list_rounded,
                      size: 20,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 14),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Filter ${widget.category.label.toLowerCase()}…',
                  hintStyle: Theme.of(context).textTheme.bodyMedium,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: p.textSecondary,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: p.accent,
                    ),
                  )
                : items.isEmpty
                    ? EmptyState(
                        icon: Icons.folder_off_outlined,
                        title: 'No ${widget.category.label.toLowerCase()} found',
                        message: _query.isNotEmpty
                            ? 'Try a different filter term.'
                            : 'Files added to your device will appear here automatically.',
                      )
                    : _viewMode == ViewMode.list
                        ? ListView.builder(
                            physics: FylePhysics.scrollPhysics,
                            padding: EdgeInsets.only(bottom: bottomPad + 24),
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final entry = items[index];
                              return FileListTile(
                                entry: entry,
                                thumbnailCache: widget.thumbnailCache,
                                onTap: () => openEntryInFyleViewer(
                                  context,
                                  entry: entry,
                                  siblings: items,
                                  nativeService: widget.nativeService,
                                  repository: widget.repository,
                                  trashController: widget.trashController,
                                  onDeleted: _load,
                                ),
                                onLongPress: () => _showEntryOptions(entry),
                              );
                            },
                          )
                        : GridView.builder(
                            physics: FylePhysics.scrollPhysics,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              bottomPad + 24,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.78,
                            ),
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final entry = items[index];
                              return FileGridCard(
                                entry: entry,
                                thumbnailCache: widget.thumbnailCache,
                                onTap: () => openEntryInFyleViewer(
                                  context,
                                  entry: entry,
                                  siblings: items,
                                  nativeService: widget.nativeService,
                                  repository: widget.repository,
                                  trashController: widget.trashController,
                                  onDeleted: _load,
                                ),
                                onLongPress: () => _showEntryOptions(entry),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  void _showEntryOptions(FileEntry entry) {
    HapticFeedback.mediumImpact();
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
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('Open'),
                onTap: () {
                  Navigator.pop(ctx);
                  openEntryInFyleViewer(
                    context,
                    entry: entry,
                    siblings: _filtered,
                    nativeService: widget.nativeService,
                    repository: widget.repository,
                    trashController: widget.trashController,
                    onDeleted: _load,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Open With'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.repository.openFile(entry.path);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded),
                title: const Text('Share'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.repository.shareFiles([entry]);
                },
              ),
              if (widget.onRevealInBrowse != null)
                ListTile(
                  leading: const Icon(Icons.folder_open_rounded),
                  title: const Text('Show in Browse'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).pop();
                    widget.onRevealInBrowse!(entry.parentPath);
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
            ],
          ),
        ),
      ),
    );
  }
}
