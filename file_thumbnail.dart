import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/file_category.dart';
import '../../../domain/models/file_entry.dart';
import '../theme/fyle_colors.dart';
import 'fyle_icons.dart';

class FileThumbnail extends StatefulWidget {
  const FileThumbnail({
    super.key,
    required this.entry,
    required this.cacheService,
    this.size = 56,
    this.borderRadius = 16,
    this.decodeSize = 168,
  });

  final FileEntry entry;
  final ThumbnailCacheService cacheService;
  final double size;
  final double borderRadius;
  final int decodeSize;

  @override
  State<FileThumbnail> createState() => _FileThumbnailState();
}

class _FileThumbnailState extends State<FileThumbnail> {
  Uint8List? _bytes;
  String? _loadedKey;

  @override
  void initState() {
    super.initState();
    _resolveThumbnail();
  }

  @override
  void didUpdateWidget(covariant FileThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.thumbnailCacheKey != widget.entry.thumbnailCacheKey ||
        oldWidget.decodeSize != widget.decodeSize) {
      _resolveThumbnail();
    }
  }

  void _resolveThumbnail() {
    final kind = widget.entry.thumbnailKind;
    final key = '${widget.entry.thumbnailCacheKey}_${widget.decodeSize}';
    _loadedKey = key;

    if (kind == null) {
      _bytes = null;
      return;
    }

    final memHit = widget.cacheService.getCachedMemory(
      widget.entry,
      size: widget.decodeSize,
    );
    if (memHit != null) {
      _bytes = memHit;
      return;
    }

    _bytes = null;
    widget.cacheService
        .getThumbnail(widget.entry, size: widget.decodeSize)
        .then((bytes) {
      if (!mounted || _loadedKey != key || bytes == null) return;
      setState(() => _bytes = bytes);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final radius = BorderRadius.circular(widget.borderRadius);

    if (widget.entry.isDirectory) {
      final w = widget.size >= 50 ? 54.0 : (widget.size >= 40 ? 44.0 : widget.size);
      final h = w * (46 / 54);
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(
          child: GoldenFolderIcon(width: w, height: h),
        ),
      );
    }

    final bytes = _bytes;
    if (bytes != null) {
      final isApk = widget.entry.extension == 'apk';
      final isTransparentFormat = isApk ||
          widget.entry.extension == 'png' ||
          widget.entry.extension == 'webp' ||
          widget.entry.extension == 'gif';
      final isVideo = widget.entry.category == FileCategory.videos;
      return ClipRRect(
        borderRadius: radius,
        child: Container(
          width: widget.size,
          height: widget.size,
          color: isTransparentFormat ? Colors.transparent : p.surfaceElevated,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                bytes,
                fit: isApk ? BoxFit.contain : BoxFit.cover,
                cacheWidth: widget.decodeSize,
                cacheHeight: widget.decodeSize,
                gaplessPlayback: true,
                filterQuality: FilterQuality.low,
                frameBuilder: (context, child, frame, wasSyncLoaded) {
                  if (wasSyncLoaded) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                    child: child,
                  );
                },
              ),
              if (isVideo)
                Center(
                  child: Container(
                    width: (widget.size * 0.40).clamp(18.0, 34.0),
                    height: (widget.size * 0.40).clamp(18.0, 34.0),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.52),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: (widget.size * 0.25).clamp(12.0, 22.0),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final category = widget.entry.category;
    final color = category != null
        ? FyleColors.categoryColor(category, isDark: p.isDark)
        : p.textSecondary;
    final bg = category != null
        ? FyleColors.categoryTileBg(category, isDark: p.isDark)
        : p.surfaceElevated;
    final icon = _iconFor(category, widget.entry.extension);

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
      ),
      child: Icon(
        icon,
        color: color,
        size: widget.size * 0.48,
      ),
    );
  }

  static IconData _iconFor(FileCategory? category, String ext) {
    if (category != null) {
      return switch (category) {
        FileCategory.images => Icons.image_rounded,
        FileCategory.videos => Icons.play_circle_fill_rounded,
        FileCategory.audio => Icons.music_note_rounded,
        FileCategory.documents => ext == 'pdf'
            ? Icons.picture_as_pdf_rounded
            : Icons.description_rounded,
        FileCategory.apks => Icons.android_rounded,
        FileCategory.archives => Icons.folder_zip_rounded,
      };
    }
    return Icons.insert_drive_file_rounded;
  }
}

IconData categoryIcon(FileCategory category) {
  return switch (category) {
    FileCategory.documents => Icons.description_rounded,
    FileCategory.images => Icons.image_rounded,
    FileCategory.videos => Icons.play_circle_fill_rounded,
    FileCategory.audio => Icons.music_note_rounded,
    FileCategory.apks => Icons.android_rounded,
    FileCategory.archives => Icons.folder_zip_rounded,
  };
}
