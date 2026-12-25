import 'package:material_ui/material_ui.dart';

import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/trash_models.dart';
import '../../../state/trash_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_thumbnail.dart';
import '../../core/widgets/fyle_icons.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({
    super.key,
    required this.controller,
    required this.thumbnailCache,
  });

  final TrashController controller;
  final ThumbnailCacheService thumbnailCache;

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.refresh();
  }

  Future<void> _confirmEmptyBin() async {
    final c = widget.controller;
    if (c.items.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final p = ctx.fyle;
        return AlertDialog(
          title: Text(
            'Empty Recycle Bin?',
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          content: Text(
            'Permanently delete all ${c.items.length} items (${FyleFormatters.formatBytes(c.totalBytes)})? This cannot be undone.',
            style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FyleColors.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Empty Bin'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final count = await c.emptyBin();
    if (!mounted) return;
    FyleHaptics.medium();
    _showSnack('Permanently deleted $count item${count == 1 ? '' : 's'}');
  }

  Future<void> _confirmDeleteSingle(TrashItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final p = ctx.fyle;
        return AlertDialog(
          title: Text(
            'Delete permanently?',
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          content: Text(
            'Permanently remove "${item.originalName}"? This cannot be undone.',
            style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FyleColors.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await widget.controller.deletePermanently(item);
    if (!mounted) return;
    FyleHaptics.light();
    _showSnack('Deleted "${item.originalName}"');
  }

  Future<void> _restore(TrashItem item) async {
    final restoredPath = await widget.controller.restore(item);
    if (!mounted) return;
    FyleHaptics.light();
    if (restoredPath != null) {
      _showSnack('Restored "${item.originalName}"');
    } else {
      _showSnack('Original file is no longer available');
    }
  }

  void _showSnack(String msg) {
    final p = context.fyle;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(msg, style: TextStyle(color: p.textPrimary)),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final c = widget.controller;

    return Scaffold(
      backgroundColor: p.background,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final items = c.items;
          final now = DateTime.now();

          return CustomScrollView(
            physics: FylePhysics.scrollPhysics,
            scrollCacheExtent: const ScrollCacheExtent.pixels(900),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 12),
                  child: Row(
                    children: [
                      OutlinedHeaderButton(
                        icon: Icons.arrow_back_rounded,
                        semanticLabel: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Recycle Bin',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              items.isEmpty
                                  ? 'Auto-purges after 30 days'
                                  : '${items.length} item${items.length == 1 ? '' : 's'} • ${FyleFormatters.formatBytes(c.totalBytes)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: p.textSecondary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (items.isNotEmpty)
                        PressableScale(
                          hapticOnTap: true,
                          pressedScale: 0.94,
                          onTap: c.isOperating ? null : _confirmEmptyBin,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11D48).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE11D48).withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Text(
                              'Empty Bin',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFE11D48),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              if (items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: p.isDark
                            ? const Color(0xFFE11D48).withValues(alpha: 0.12)
                            : const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFF6B8B).withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.auto_delete_outlined,
                            size: 18,
                            color: Color(0xFFE11D48),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Items are automatically deleted 30 days after moving to Trash.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: p.isDark
                                    ? const Color(0xFFFDA4AF)
                                    : const Color(0xFF9F1239),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (c.isLoading && items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                )
              else if (items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.delete_outline_rounded,
                    title: 'Recycle Bin is empty',
                    message:
                        'Deleted files moved to Trash stay here safely for 30 days before auto-purge.',
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad + 36),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final storedPath = c.trashDirPath.isNotEmpty
                          ? item.resolveStoredPath(c.trashDirPath)
                          : item.originalPath;
                      final daysLeft = item.daysRemainingAt(now);

                      return RepaintBoundary(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: p.cardDecoration(radius: 22),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  FileThumbnail(
                                    entry: item.toFileEntry(storedPath),
                                    cacheService: widget.thumbnailCache,
                                    size: 52,
                                    borderRadius: 14,
                                    decodeSize: 160,
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.originalName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${FyleFormatters.formatBytes(item.sizeBytes)} • $daysLeft day${daysLeft == 1 ? '' : 's'} left',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: p.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.originalParentPath,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: p.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: PressableScale(
                                      hapticOnTap: true,
                                      pressedScale: 0.96,
                                      onTap: c.isOperating
                                          ? null
                                          : () => _restore(item),
                                      child: Container(
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: FyleColors.purpleSolid
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.restore_rounded,
                                              size: 16,
                                              color: FyleColors.purpleSolid,
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Restore',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: FyleColors.purpleSolid,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: PressableScale(
                                      hapticOnTap: true,
                                      pressedScale: 0.96,
                                      onTap: c.isOperating
                                          ? null
                                          : () => _confirmDeleteSingle(item),
                                      child: Container(
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE11D48)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.delete_forever_rounded,
                                              size: 16,
                                              color: Color(0xFFE11D48),
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Delete',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFFE11D48),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
