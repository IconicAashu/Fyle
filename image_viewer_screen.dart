import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/trash_controller.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../browse/widgets/file_dialogs.dart';

/// Full-screen AMOLED black Photo Viewer with swipeable sibling gallery,
/// pinch-to-zoom (`1.0x–5.0x`), double-tap zoom, vertical drag-to-dismiss,
/// resolution readout, Open With, Share, Info, and Delete/Trash actions.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({
    super.key,
    required this.entries,
    required this.initialIndex,
    required this.nativeService,
    this.repository,
    this.trashController,
    this.onDeleted,
    this.allowDelete = true,
  });

  final List<FileEntry> entries;
  final int initialIndex;
  final NativePlatformService nativeService;
  final StorageRepository? repository;
  final TrashController? trashController;
  final VoidCallback? onDeleted;
  final bool allowDelete;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  late final List<FileEntry> _entries;
  late final PageController _pageController;
  late int _currentIndex;

  bool _showChrome = true;
  bool _isZoomed = false;
  double _dragOffsetY = 0.0;
  final Map<String, Size> _resolutionCache = {};

  @override
  void initState() {
    super.initState();
    _entries = List<FileEntry>.of(widget.entries);
    _currentIndex = widget.initialIndex.clamp(0, _entries.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _resolveResolution(_entries[_currentIndex]);
  }

  @override
  void dispose() {
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _resolveResolution(FileEntry entry) {
    if (_resolutionCache.containsKey(entry.path)) return;
    final file = File(entry.path);
    if (!file.existsSync()) return;
    final provider = FileImage(file);
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (mounted) {
          setState(() {
            _resolutionCache[entry.path] = Size(
              info.image.width.toDouble(),
              info.image.height.toDouble(),
            );
          });
        }
        stream.removeListener(listener);
      },
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  }

  Future<void> _handleDelete(FileEntry entry) async {
    final trash = widget.trashController;
    final repo = widget.repository;
    if (trash == null && repo == null) return;

    final action = await showDeleteActionDialog(
      context,
      count: 1,
      singleName: entry.name,
    );
    if (action == DeleteAction.cancel || !mounted) return;

    if (action == DeleteAction.moveToTrash && trash != null) {
      await trash.moveToTrash([entry]);
    } else if (repo != null) {
      await repo.deleteEntries([entry]);
    }
    widget.onDeleted?.call();
    if (!mounted) return;

    FyleHaptics.light();
    _entries.removeAt(_currentIndex);
    if (_entries.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    if (_currentIndex >= _entries.length) {
      _currentIndex = _entries.length - 1;
      _pageController.jumpToPage(_currentIndex);
    }
    setState(() {});
    _resolveResolution(_entries[_currentIndex]);
  }

  void _showInfo(FileEntry entry) {
    final repo = widget.repository;
    if (repo != null) {
      showPropertiesSheet(context, entry: entry, repository: repo);
      return;
    }
    final res = _resolutionCache[entry.path];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF14141A),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Size: ${FyleFormatters.formatBytes(entry.sizeBytes)}',
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              if (res != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Resolution: ${res.width.round()} × ${res.height.round()}',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                entry.path,
                style: const TextStyle(color: Colors.white54, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entries[_currentIndex];
    final res = _resolutionCache[entry.path];
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final bgOpacity = (1.0 - (_dragOffsetY.abs() / 360.0)).clamp(0.25, 1.0);

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: bgOpacity),
      body: Stack(
        children: [
          GestureDetector(
            onVerticalDragUpdate: _isZoomed
                ? null
                : (details) {
                    setState(() {
                      _dragOffsetY += details.delta.dy;
                    });
                  },
            onVerticalDragEnd: _isZoomed
                ? null
                : (details) {
                    final vel = details.primaryVelocity ?? 0;
                    if (_dragOffsetY.abs() > 110 || vel.abs() > 650) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() => _dragOffsetY = 0.0);
                    }
                  },
            child: Transform.translate(
              offset: Offset(0, _dragOffsetY),
              child: PageView.builder(
                controller: _pageController,
                physics: _isZoomed
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
                itemCount: _entries.length,
                onPageChanged: (idx) {
                  setState(() {
                    _currentIndex = idx;
                    _isZoomed = false;
                  });
                  _resolveResolution(_entries[idx]);
                },
                itemBuilder: (context, idx) {
                  final item = _entries[idx];
                  return _ZoomablePhotoPage(
                    entry: item,
                    onTap: () => setState(() => _showChrome = !_showChrome),
                    onZoomChanged: (zoomed) {
                      if (_isZoomed != zoomed) {
                        setState(() => _isZoomed = zoomed);
                      }
                    },
                  );
                },
              ),
            ),
          ),

          // Top translucent bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showChrome,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _showChrome ? 1.0 : 0.0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(12, topPad + 8, 12, 14),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xD9000000), Color(0x00000000)],
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              [
                                if (res != null)
                                  '${res.width.round()}×${res.height.round()}',
                                FyleFormatters.formatBytes(entry.sizeBytes),
                                if (_entries.length > 1)
                                  '${_currentIndex + 1}/${_entries.length}',
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.nativeService.openFile(entry.path),
                        child: const Text(
                          'Open With',
                          style: TextStyle(
                            color: Color(0xFFB59CFF),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Bottom translucent action bar
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showChrome,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _showChrome ? 1.0 : 0.0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xD9000000), Color(0x00000000)],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ChromeAction(
                        icon: Icons.share_rounded,
                        label: 'Share',
                        onTap: () => widget.nativeService.shareFiles([entry.path]),
                      ),
                      _ChromeAction(
                        icon: Icons.info_outline_rounded,
                        label: 'Info',
                        onTap: () => _showInfo(entry),
                      ),
                      _ChromeAction(
                        icon: Icons.open_in_new_rounded,
                        label: 'Open With',
                        onTap: () => widget.nativeService.openFile(entry.path),
                      ),
                      if (widget.allowDelete &&
                          (widget.trashController != null ||
                              widget.repository != null))
                        _ChromeAction(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          color: FyleColors.danger,
                          onTap: () => _handleDelete(entry),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomablePhotoPage extends StatefulWidget {
  const _ZoomablePhotoPage({
    required this.entry,
    required this.onTap,
    required this.onZoomChanged,
  });

  final FileEntry entry;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage>
    with SingleTickerProviderStateMixin {
  final TransformationController _transform = TransformationController();
  late final AnimationController _zoomAnim;
  Animation<Matrix4>? _matrixAnim;
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    _zoomAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
    )..addListener(() {
        if (_matrixAnim != null) {
          _transform.value = _matrixAnim!.value;
        }
      });
    _transform.addListener(_notifyZoom);
  }

  void _notifyZoom() {
    final scale = _transform.value.getMaxScaleOnAxis();
    widget.onZoomChanged(scale > 1.05);
  }

  void _handleDoubleTap() {
    final currentScale = _transform.value.getMaxScaleOnAxis();
    final Matrix4 target;
    if (currentScale > 1.2) {
      target = Matrix4.identity();
    } else {
      final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
      target = Matrix4.identity()
        ..translateByDouble(-pos.dx * 1.5, -pos.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1.0, 1.0);
    }
    _matrixAnim = Matrix4Tween(begin: _transform.value, end: target).animate(
      CurvedAnimation(parent: _zoomAnim, curve: Curves.easeOutCubic),
    );
    _zoomAnim.forward(from: 0.0);
  }

  @override
  void dispose() {
    _zoomAnim.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _doubleTapDetails = d,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1.0,
        maxScale: 5.0,
        panEnabled: true,
        scaleEnabled: true,
        child: Center(
          child: Image.file(
            File(widget.entry.path),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_rounded, color: Colors.white54, size: 54),
                SizedBox(height: 10),
                Text(
                  'Unable to preview image',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChromeAction extends StatelessWidget {
  const _ChromeAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        FyleHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
