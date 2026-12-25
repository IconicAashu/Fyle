import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/storage_analyzer_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_list_tile.dart';
import '../browse/widgets/file_dialogs.dart';

class StorageAnalyzerScreen extends StatefulWidget {
  const StorageAnalyzerScreen({
    super.key,
    required this.controller,
    required this.thumbnailCache,
  });

  final StorageAnalyzerController controller;
  final ThumbnailCacheService thumbnailCache;

  @override
  State<StorageAnalyzerScreen> createState() => _StorageAnalyzerScreenState();
}

class _StorageAnalyzerScreenState extends State<StorageAnalyzerScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.controller.hasScanned && !widget.controller.isScanning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.controller.scan();
      });
    }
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
          final hasSelection = c.selectedCount > 0;

          return Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(14, topPad + 10, 16, 10),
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
                          child: Text(
                            'Storage Analyzer',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        PressableScale(
                          hapticOnTap: true,
                          onTap: c.isScanning ? null : c.scan,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.border, width: 0.7),
                            ),
                            child: c.isScanning
                                ? Padding(
                                    padding: const EdgeInsets.all(11),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.accent,
                                    ),
                                  )
                                : Icon(
                                    Icons.refresh_rounded,
                                    size: 20,
                                    color: p.textPrimary,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3-tab spring segmented control
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _SegmentedTabs(
                      activeTab: c.activeTab,
                      onChanged: c.setTab,
                      largeCount: c.filteredLargeFiles.length,
                      dupCount: c.result.duplicateGroups.length,
                      emptyCount: c.result.emptyFolders.length,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Contextual filter / quick-select bar
                  if (!c.isScanning && c.hasScanned)
                    _ContextToolbar(controller: c),

                  Expanded(
                    child: c.isScanning
                        ? _ScanningState(controller: c)
                        : _buildTabContent(
                            context,
                            bottomClearance: bottomPad + (hasSelection ? 96 : 28),
                          ),
                  ),
                ],
              ),

              // Floating safe delete bar with exact reclaimable bytes
              Positioned(
                left: 16,
                right: 16,
                bottom: bottomPad + 14,
                child: AnimatedSlide(
                  duration: FylePhysics.mediumDuration,
                  curve: FylePhysics.springCurve,
                  offset: hasSelection ? Offset.zero : const Offset(0, 1.5),
                  child: AnimatedOpacity(
                    duration: FylePhysics.fastDuration,
                    opacity: hasSelection ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: !hasSelection,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                            decoration: BoxDecoration(
                              color: p.glass,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${c.selectedCount} selected',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                      Text(
                                        c.selectedBytes > 0
                                            ? 'Reclaim ${FyleFormatters.formatBytes(c.selectedBytes)}'
                                            : 'Safe empty folder cleanup',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: p.textSecondary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: c.clearSelection,
                                  child: Text(
                                    'Clear',
                                    style: TextStyle(color: p.textSecondary),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                PressableScale(
                                  hapticOnTap: true,
                                  onTap: _confirmAndDelete,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: FyleColors.danger,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context, {
    required double bottomClearance,
  }) {
    final c = widget.controller;
    final p = context.fyle;

    switch (c.activeTab) {
      case AnalyzerTab.large:
        final items = c.filteredLargeFiles;
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.data_usage_rounded,
            title: 'No files over ${c.threshold.label.replaceAll('+', '')}',
            message: 'Lower the size threshold to inspect smaller files.',
          );
        }
        return ListView.builder(
          physics: FylePhysics.scrollPhysics,
          padding: EdgeInsets.only(top: 4, bottom: bottomClearance),
          itemCount: items.length,
          itemBuilder: (context, idx) {
            final entry = items[idx];
            final selected = c.selectedPaths.contains(entry.path);
            return FileListTile(
              entry: entry,
              thumbnailCache: widget.thumbnailCache,
              isSelected: selected,
              selectionMode: true,
              subtitleOverride:
                  '${FyleFormatters.formatBytes(entry.sizeBytes)} · ${entry.parentPath}',
              onTap: () => c.toggleSelection(entry),
              onLongPress: () => c.openFile(entry),
            );
          },
        );

      case AnalyzerTab.duplicates:
        final groups = c.result.duplicateGroups;
        if (groups.isEmpty) {
          return const EmptyState(
            icon: Icons.verified_rounded,
            title: 'No duplicate files found',
            message: 'Every scanned file has a unique size and SHA-256 fingerprint.',
          );
        }
        return ListView.builder(
          physics: FylePhysics.scrollPhysics,
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomClearance),
          itemCount: groups.length,
          itemBuilder: (context, idx) {
            final group = groups[idx];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                    child: Row(
                      children: [
                        Text(
                          '${group.files.length} copies · ${FyleFormatters.formatBytes(group.fileSizeBytes)} each',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                fontSize: 13,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: FyleColors.danger.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            'Wastes ${FyleFormatters.formatBytes(group.wastedBytes)}',
                            style: const TextStyle(
                              color: FyleColors.danger,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final file in group.files)
                    _DuplicateRow(
                      entry: file,
                      selected: c.selectedPaths.contains(file.path),
                      onToggle: () => c.toggleSelection(file),
                    ),
                ],
              ),
            );
          },
        );

      case AnalyzerTab.empty:
        final folders = c.result.emptyFolders;
        if (folders.isEmpty) {
          return const EmptyState(
            icon: Icons.cleaning_services_rounded,
            title: 'No empty folders',
            message: 'Protected system folders under Android/data are skipped safely.',
          );
        }
        return ListView.builder(
          physics: FylePhysics.scrollPhysics,
          padding: EdgeInsets.only(top: 4, bottom: bottomClearance),
          itemCount: folders.length,
          itemBuilder: (context, idx) {
            final folder = folders[idx];
            final selected = c.selectedPaths.contains(folder.path);
            return FileListTile(
              entry: folder,
              thumbnailCache: widget.thumbnailCache,
              isSelected: selected,
              selectionMode: true,
              subtitleOverride: folder.parentPath,
              onTap: () => c.toggleSelection(folder),
            );
          },
        );
    }
  }

  Future<void> _confirmAndDelete() async {
    final c = widget.controller;
    final bytes = c.selectedBytes;
    final count = c.selectedCount;
    if (count == 0) return;

    final confirmed = await showDeleteConfirmDialog(
      context,
      count: count,
      singleName: count == 1 ? c.selectedEntries.first.name : null,
    );
    if (!confirmed || !mounted) return;

    final res = await c.deleteSelected();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    final p = context.fyle;
    final reclaimText = bytes > 0 ? ' · Freed ${FyleFormatters.formatBytes(bytes)}' : '';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(
            'Deleted ${res.successCount} item${res.successCount == 1 ? '' : 's'}$reclaimText',
            style: TextStyle(color: p.textPrimary),
          ),
        ),
      );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.activeTab,
    required this.onChanged,
    required this.largeCount,
    required this.dupCount,
    required this.emptyCount,
  });

  final AnalyzerTab activeTab;
  final ValueChanged<AnalyzerTab> onChanged;
  final int largeCount;
  final int dupCount;
  final int emptyCount;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final idx = activeTab.index;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border, width: 0.7),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotW = constraints.maxWidth / 3;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: FylePhysics.springDuration,
                curve: FylePhysics.springCurve,
                left: idx * slotW,
                top: 0,
                bottom: 0,
                width: slotW,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border, width: 0.6),
                  ),
                ),
              ),
              Row(
                children: [
                  _TabPill(
                    label: 'Large ($largeCount)',
                    selected: activeTab == AnalyzerTab.large,
                    onTap: () => onChanged(AnalyzerTab.large),
                  ),
                  _TabPill(
                    label: 'Duplicates ($dupCount)',
                    selected: activeTab == AnalyzerTab.duplicates,
                    onTap: () => onChanged(AnalyzerTab.duplicates),
                  ),
                  _TabPill(
                    label: 'Empty ($emptyCount)',
                    selected: activeTab == AnalyzerTab.empty,
                    onTap: () => onChanged(AnalyzerTab.empty),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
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
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? p.textPrimary : p.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 12.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
      ),
    );
  }
}

class _ContextToolbar extends StatelessWidget {
  const _ContextToolbar({required this.controller});

  final StorageAnalyzerController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    if (controller.activeTab == AnalyzerTab.large) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            for (final th in LargeThreshold.values) ...[
              PressableScale(
                hapticOnTap: true,
                onTap: () => controller.setThreshold(th),
                child: AnimatedContainer(
                  duration: FylePhysics.fastDuration,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: controller.threshold == th
                        ? p.textPrimary
                        : p.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: controller.threshold == th
                          ? p.textPrimary
                          : p.border,
                    ),
                  ),
                  child: Text(
                    th.label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: controller.threshold == th
                              ? p.background
                              : p.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      );
    }

    if (controller.activeTab == AnalyzerTab.duplicates &&
        controller.result.duplicateGroups.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            _QuickChip(
              label: 'Keep newest',
              onTap: () => controller.selectDuplicateExtras(keepNewest: true),
            ),
            const SizedBox(width: 8),
            _QuickChip(
              label: 'Keep oldest',
              onTap: () => controller.selectDuplicateExtras(keepNewest: false),
            ),
            const Spacer(),
            Text(
              '${FyleFormatters.formatBytes(controller.result.totalDuplicateWastedBytes)} wasted',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: FyleColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      );
    }

    if (controller.activeTab == AnalyzerTab.empty &&
        controller.result.emptyFolders.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            _QuickChip(
              label: controller.selectedCount ==
                      controller.result.emptyFolders.length
                  ? 'Deselect all'
                  : 'Select all',
              onTap: controller.selectAllEmptyFolders,
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      hapticOnTap: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: p.border),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: p.accent,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class _DuplicateRow extends StatelessWidget {
  const _DuplicateRow({
    required this.entry,
    required this.selected,
    required this.onToggle,
  });

  final FileEntry entry;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onToggle();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? FyleColors.danger.withValues(alpha: 0.12)
              : p.surfaceElevated,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected
                ? FyleColors.danger.withValues(alpha: 0.45)
                : p.border,
            width: 0.7,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: selected ? FyleColors.danger : p.textTertiary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  Text(
                    entry.parentPath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanningState extends StatelessWidget {
  const _ScanningState({required this.controller});

  final StorageAnalyzerController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final prog = controller.progress;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(strokeWidth: 2.6, color: p.accent),
            const SizedBox(height: 18),
            Text(
              prog.phase,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '${prog.filesScanned} files · ${prog.foldersScanned} folders scanned',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
