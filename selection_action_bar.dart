import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/fyle_colors.dart';

class SelectionActionBar extends StatelessWidget {
  const SelectionActionBar({
    super.key,
    required this.selectedCount,
    required this.hasOnlyFiles,
    required this.onCopy,
    required this.onMove,
    required this.onRename,
    required this.onDelete,
    required this.onShare,
    required this.onZip,
    required this.onMoveToVault,
    required this.onCreateFolder,
    required this.onProperties,
  });

  final int selectedCount;
  final bool hasOnlyFiles;
  final VoidCallback onCopy;
  final VoidCallback onMove;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback onZip;
  final VoidCallback onMoveToVault;
  final VoidCallback onCreateFolder;
  final VoidCallback onProperties;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = bottomInset > 0 ? bottomInset + 10.0 : 18.0;
    final isSingle = selectedCount == 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Container(
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: p.glass,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: p.isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.08),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.isDark ? 0.5 : 0.1),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _ActionButton(
                    icon: Icons.copy_rounded,
                    label: 'Copy',
                    onTap: onCopy,
                  ),
                  _ActionButton(
                    icon: Icons.drive_file_move_rounded,
                    label: 'Move',
                    onTap: onMove,
                  ),
                  _ActionButton(
                    icon: Icons.edit_rounded,
                    label: 'Rename',
                    enabled: isSingle,
                    onTap: onRename,
                  ),
                  _ActionButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete',
                    color: FyleColors.danger,
                    onTap: onDelete,
                  ),
                  _ActionButton(
                    icon: Icons.share_rounded,
                    label: 'Share',
                    enabled: hasOnlyFiles,
                    onTap: onShare,
                  ),
                  _ActionButton(
                    icon: Icons.folder_zip_outlined,
                    label: 'Zip',
                    onTap: onZip,
                  ),
                  _ActionButton(
                    icon: Icons.lock_outline_rounded,
                    label: 'Vault',
                    enabled: hasOnlyFiles,
                    onTap: onMoveToVault,
                  ),
                  _ActionButton(
                    icon: Icons.create_new_folder_outlined,
                    label: 'Folder',
                    onTap: onCreateFolder,
                  ),
                  _ActionButton(
                    icon: Icons.info_outline_rounded,
                    label: 'Info',
                    enabled: isSingle,
                    onTap: onProperties,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final fg = enabled
        ? (color ?? p.textPrimary)
        : p.textTertiary.withValues(alpha: 0.45);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap();
            }
          : null,
      child: SizedBox(
        width: 58,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: fg),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
