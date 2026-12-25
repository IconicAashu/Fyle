import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/storage_repository.dart';
import '../../../../domain/models/file_entry.dart';
import '../../../../domain/models/storage_info.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';

Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String hint,
  required String confirmLabel,
  String initialValue = '',
}) {
  final controller = TextEditingController(text: initialValue);
  if (initialValue.isNotEmpty) {
    final dot = initialValue.lastIndexOf('.');
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: dot > 0 ? dot : initialValue.length,
    );
  }

  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final p = ctx.fyle;
      return AlertDialog(
        title: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: Theme.of(ctx).textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: p.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: p.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: p.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: p.accent, width: 1.4),
            ),
          ),
          onSubmitted: (value) {
            final trimmed = value.trim();
            if (trimmed.isNotEmpty) Navigator.pop(ctx, trimmed);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: p.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              final trimmed = controller.text.trim();
              if (trimmed.isNotEmpty) Navigator.pop(ctx, trimmed);
            },
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
}

enum DeleteAction { cancel, moveToTrash, deletePermanently }

Future<DeleteAction> showDeleteActionDialog(
  BuildContext context, {
  required int count,
  String? singleName,
}) async {
  var deletePermanently = false;
  final result = await showDialog<DeleteAction>(
    context: context,
    builder: (ctx) {
      final p = ctx.fyle;
      final label = count == 1 && singleName != null
          ? '"$singleName"'
          : '$count selected items';
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text(
              deletePermanently ? 'Delete permanently?' : 'Move to Recycle Bin?',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deletePermanently
                      ? 'Are you sure you want to permanently delete $label? This cannot be undone.'
                      : 'Move $label to Recycle Bin? You can restore it within 30 days.',
                  style: Theme.of(ctx)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(height: 1.45),
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () =>
                      setState(() => deletePermanently = !deletePermanently),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: deletePermanently,
                            activeColor: FyleColors.danger,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            onChanged: (v) => setState(
                              () => deletePermanently = v ?? false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Delete permanently',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: deletePermanently
                                  ? FyleColors.danger
                                  : p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, DeleteAction.cancel),
                child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: deletePermanently
                      ? FyleColors.danger
                      : const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(
                  ctx,
                  deletePermanently
                      ? DeleteAction.deletePermanently
                      : DeleteAction.moveToTrash,
                ),
                child: Text(
                  deletePermanently ? 'Delete' : 'Move to Trash',
                ),
              ),
            ],
          );
        },
      );
    },
  );
  return result ?? DeleteAction.cancel;
}

Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required int count,
  String? singleName,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final p = ctx.fyle;
      final label = count == 1 && singleName != null
          ? '"$singleName"'
          : '$count selected items';
      return AlertDialog(
        title: Text(
          'Delete permanently?',
          style: Theme.of(ctx).textTheme.titleLarge,
        ),
        content: Text(
          'Are you sure you want to delete $label? This cannot be undone.',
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
  return result ?? false;
}

void showPropertiesSheet(
  BuildContext context, {
  required FileEntry entry,
  required StorageRepository repository,
}) {
  final p = context.fyle;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    isScrollControlled: true,
    builder: (ctx) => _PropertiesSheetBody(
      entry: entry,
      repository: repository,
    ),
  );
}

class _PropertiesSheetBody extends StatefulWidget {
  const _PropertiesSheetBody({
    required this.entry,
    required this.repository,
  });

  final FileEntry entry;
  final StorageRepository repository;

  @override
  State<_PropertiesSheetBody> createState() => _PropertiesSheetBodyState();
}

class _PropertiesSheetBodyState extends State<_PropertiesSheetBody> {
  DirectoryStats? _stats;

  @override
  void initState() {
    super.initState();
    if (widget.entry.isDirectory) {
      widget.repository.computeDirectoryStats(widget.entry.path).then((stats) {
        if (!mounted) return;
        setState(() => _stats = stats);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final entry = widget.entry;
    final stats = _stats;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
            Text(
              'Properties',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  _PropRow(label: 'Name', value: entry.name),
                  const SizedBox(height: 12),
                  _PropRow(
                    label: 'Type',
                    value: entry.isDirectory
                        ? 'Folder'
                        : (entry.extension.isEmpty
                            ? 'File'
                            : '${entry.extension.toUpperCase()} file'),
                  ),
                  const SizedBox(height: 12),
                  _PropRow(
                    label: 'Size',
                    value: entry.isDirectory
                        ? (stats != null
                            ? '${FyleFormatters.formatBytes(stats.totalBytes)} (${stats.totalBytes} B)'
                            : 'Calculating…')
                        : '${FyleFormatters.formatBytes(entry.sizeBytes)} (${entry.sizeBytes} B)',
                  ),
                  if (entry.isDirectory) ...[
                    const SizedBox(height: 12),
                    _PropRow(
                      label: 'Contents',
                      value: stats != null
                          ? '${FyleFormatters.formatCount(stats.fileCount, 'file')}, ${FyleFormatters.formatCount(stats.folderCount, 'folder')}'
                          : 'Counting…',
                    ),
                  ],
                  const SizedBox(height: 12),
                  _PropRow(
                    label: 'Modified',
                    value: FyleFormatters.formatFullDateTime(entry.modifiedAt),
                  ),
                  const SizedBox(height: 12),
                  _PropRow(label: 'Location', value: entry.path),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PropRow extends StatelessWidget {
  const _PropRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: p.textTertiary,
                ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
      ],
    );
  }
}
