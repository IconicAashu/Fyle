import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/archive_service.dart';
import '../../../../domain/models/archive_models.dart';
import '../../../../domain/models/file_entry.dart';
import '../../../core/motion/fyle_physics.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';
import 'file_dialogs.dart';

Future<ZipOperationResult?> runCompressWithProgress(
  BuildContext context, {
  required ArchiveService archiveService,
  required List<FileEntry> entries,
  required String destinationDir,
}) async {
  if (entries.isEmpty) return null;
  final defaultName = entries.length == 1
      ? '${entries.first.name.replaceAll(RegExp(r'\.[^.]+$'), '')}.zip'
      : 'Archive.zip';

  final input = await showTextInputDialog(
    context,
    title: 'Compress to ZIP',
    hint: 'Archive name',
    confirmLabel: 'Compress',
    initialValue: defaultName,
  );
  if (input == null || !context.mounted) return null;

  ArchiveProgress? latest;
  final completer = Completer<ZipOperationResult?>();
  late StateSetter setDialogState;
  var dialogOpen = true;

  final sub = archiveService.progressStream.listen((progress) {
    if (progress.operation == 'zip' && dialogOpen) {
      latest = progress;
      setDialogState(() {});
    }
  });

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final p = ctx.fyle;
      return StatefulBuilder(
        builder: (ctx, setState) {
          setDialogState = setState;
          final frac = latest?.fraction ?? 0.0;
          final name = latest?.currentName ?? 'Preparing…';
          final pct = (frac * 100).round();
          return AlertDialog(
            title: Text('Compressing…', style: Theme.of(ctx).textTheme.titleLarge),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: latest == null ? null : frac,
                    minHeight: 7,
                    color: p.accent,
                    backgroundColor: p.surfaceHighlight,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  latest == null
                      ? 'Calculating size…'
                      : '$pct% · ${latest!.processed}/${latest!.total}',
                  style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          );
        },
      );
    },
  );

  try {
    final result = await archiveService.compress(
      sourcePaths: entries.map((e) => e.path).toList(),
      destinationDir: destinationDir,
      archiveName: input,
    );
    if (!completer.isCompleted) completer.complete(result);
  } catch (e) {
    if (!completer.isCompleted) completer.completeError(e);
  } finally {
    dialogOpen = false;
    await sub.cancel();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  return completer.future;
}

Future<UnzipOperationResult?> showZipPreviewSheet(
  BuildContext context, {
  required FileEntry zipEntry,
  required ArchiveService archiveService,
}) {
  return showModalBottomSheet<UnzipOperationResult?>(
    context: context,
    backgroundColor: context.fyle.surface,
    isScrollControlled: true,
    builder: (ctx) => _ZipPreviewSheetContent(
      zipEntry: zipEntry,
      archiveService: archiveService,
    ),
  );
}

class _ZipPreviewSheetContent extends StatefulWidget {
  const _ZipPreviewSheetContent({
    required this.zipEntry,
    required this.archiveService,
  });

  final FileEntry zipEntry;
  final ArchiveService archiveService;

  @override
  State<_ZipPreviewSheetContent> createState() =>
      _ZipPreviewSheetContentState();
}

class _ZipPreviewSheetContentState extends State<_ZipPreviewSheetContent> {
  List<ZipEntryInfo> _entries = const [];
  bool _isLoading = true;
  bool _isExtracting = false;
  String? _error;
  ArchiveProgress? _progress;
  StreamSubscription<ArchiveProgress>? _progressSub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await widget.archiveService.listContents(widget.zipEntry.path);
      if (!mounted) return;
      setState(() {
        _entries = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _extract({required bool intoFolder}) async {
    HapticFeedback.lightImpact();
    setState(() {
      _isExtracting = true;
      _error = null;
      _progress = null;
    });
    _progressSub?.cancel();
    _progressSub = widget.archiveService.progressStream.listen((p) {
      if (p.operation == 'unzip' && mounted) {
        setState(() => _progress = p);
      }
    });

    try {
      final res = intoFolder
          ? await widget.archiveService.extractToFolder(
              zipPath: widget.zipEntry.path,
              parentDir: widget.zipEntry.parentPath,
              zipFileName: widget.zipEntry.name,
            )
          : await widget.archiveService.extractHere(
              zipPath: widget.zipEntry.path,
              parentDir: widget.zipEntry.parentPath,
            );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExtracting = false;
        _error = e.toString();
      });
    } finally {
      await _progressSub?.cancel();
      _progressSub = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final totalUncompressed =
        _entries.fold<int>(0, (sum, e) => sum + e.sizeBytes);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (p.isDark
                              ? const Color(0xFF22D3EE)
                              : const Color(0xFF0891B2))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.folder_zip_rounded,
                      color: p.isDark
                          ? const Color(0xFF22D3EE)
                          : const Color(0xFF0891B2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.zipEntry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isLoading
                              ? 'Reading archive…'
                              : '${FyleFormatters.formatCount(_entries.length, 'entry', plural: 'entries')} · ${FyleFormatters.formatBytes(totalUncompressed)} uncompressed',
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
                ],
              ),
              const SizedBox(height: 16),
              if (_isExtracting) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _progress?.currentName.isNotEmpty == true
                            ? 'Extracting ${_progress!.currentName}'
                            : 'Extracting archive…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: p.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: _progress?.fraction,
                          minHeight: 7,
                          color: p.accent,
                          backgroundColor: p.surfaceHighlight,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_isLoading) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
                ),
              ] else if (_error != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: FyleColors.danger, fontSize: 13.5),
                  ),
                ),
              ] else ...[
                Flexible(
                  child: Container(
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border, width: 0.7),
                    ),
                    child: _entries.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Empty archive',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: FylePhysics.scrollPhysics,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            itemCount: _entries.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              color: p.border,
                              indent: 46,
                            ),
                            itemBuilder: (context, idx) {
                              final item = _entries[idx];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.isDirectory
                                          ? Icons.folder_rounded
                                          : Icons.insert_drive_file_rounded,
                                      size: 18,
                                      color: item.isDirectory
                                          ? p.accent
                                          : p.textSecondary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(color: p.textPrimary),
                                      ),
                                    ),
                                    if (!item.isDirectory) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        FyleFormatters.formatBytes(
                                          item.sizeBytes,
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: PressableScale(
                        hapticOnTap: true,
                        onTap: () => _extract(intoFolder: false),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.border),
                          ),
                          child: Center(
                            child: Text(
                              'Extract Here',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PressableScale(
                        hapticOnTap: true,
                        onTap: () => _extract(intoFolder: true),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.accent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Center(
                            child: Text(
                              'Extract to Folder',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
