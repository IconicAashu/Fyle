import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/browse_options.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';

class ClipboardPill extends StatelessWidget {
  const ClipboardPill({
    super.key,
    required this.clipboard,
    required this.isBusy,
    required this.onPasteHere,
    required this.onCancel,
  });

  final ClipboardState clipboard;
  final bool isBusy;
  final VoidCallback onPasteHere;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final label = clipboard.isMove ? 'Moving' : 'Copying';
    final countText =
        clipboard.count == 1 ? '1 item' : '${clipboard.count} items';

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            color: p.glass,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: p.accent.withValues(alpha: 0.45),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: p.isDark ? 0.45 : 0.10),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                clipboard.isMove
                    ? Icons.drive_file_move_rounded
                    : Icons.copy_rounded,
                size: 16,
                color: p.accent,
              ),
              const SizedBox(width: 8),
              Text(
                '$label $countText',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(width: 12),
              PressableScale(
                hapticOnTap: true,
                pressedScale: 0.94,
                onTap: isBusy
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        onPasteHere();
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: isBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Paste Here',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onCancel();
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
