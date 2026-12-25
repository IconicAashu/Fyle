import 'package:material_ui/material_ui.dart';

import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/file_entry.dart';
import '../motion/pressable_scale.dart';
import '../theme/fyle_colors.dart';
import '../utils/formatters.dart';
import 'file_thumbnail.dart';

class FileListTile extends StatelessWidget {
  const FileListTile({
    super.key,
    required this.entry,
    required this.thumbnailCache,
    required this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.selectionMode = false,
    this.subtitleOverride,
    this.trailing,
    this.cardHeight = 86,
    this.verticalMargin = 7,
    this.horizontalPadding = 16,
    this.thumbSize = 56,
  });

  final FileEntry entry;
  final ThumbnailCacheService thumbnailCache;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool selectionMode;
  final String? subtitleOverride;
  final Widget? trailing;
  final double cardHeight;
  final double verticalMargin;
  final double horizontalPadding;
  final double thumbSize;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final dateText = FyleFormatters.formatRelativeDate(entry.modifiedAt);
    final subtitle = subtitleOverride ??
        (entry.isDirectory
            ? dateText
            : '${FyleFormatters.formatBytes(entry.sizeBytes)} • $dateText');

    return RepaintBoundary(
      child: PressableScale(
        onTap: onTap,
        onLongPress: onLongPress,
        pressedScale: 0.98,
        child: Container(
          height: cardHeight,
          margin: EdgeInsets.symmetric(
            horizontal: 20,
            vertical: verticalMargin,
          ),
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: p.cardDecoration(radius: 24, selected: isSelected),
          child: Row(
            children: [
              FileThumbnail(
                entry: entry,
                cacheService: thumbnailCache,
                size: thumbSize,
                borderRadius: 16,
                decodeSize: 168,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: entry.isDirectory ? 17 : 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                        color: entry.isHidden ? p.textSecondary : p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (selectionMode) ...[
                const SizedBox(width: 10),
                _SelectionBadge(selected: isSelected),
              ] else if (trailing != null) ...[
                const SizedBox(width: 4),
                trailing!,
              ] else if (entry.isDirectory) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: p.textTertiary,
                  size: 22,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class FileGridCard extends StatelessWidget {
  const FileGridCard({
    super.key,
    required this.entry,
    required this.thumbnailCache,
    required this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.selectionMode = false,
  });

  final FileEntry entry;
  final ThumbnailCacheService thumbnailCache;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool selectionMode;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final meta = entry.isDirectory
        ? 'Folder'
        : FyleFormatters.formatBytes(entry.sizeBytes);

    return RepaintBoundary(
      child: PressableScale(
        onTap: onTap,
        onLongPress: onLongPress,
        pressedScale: 0.955,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: p.cardDecoration(radius: 22, selected: isSelected),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return FileThumbnail(
                          entry: entry,
                          cacheService: thumbnailCache,
                          size: constraints.maxWidth,
                          borderRadius: 16,
                          decodeSize: 220,
                        );
                      },
                    ),
                    if (selectionMode)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: _SelectionBadge(selected: isSelected),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: entry.isHidden ? p.textSecondary : p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: selected
            ? FyleColors.purpleSolid
            : p.surface.withValues(alpha: 0.85),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? FyleColors.purpleSolid : p.textTertiary,
          width: 1.6,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
          : null,
    );
  }
}
