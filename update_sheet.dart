import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/updater_service.dart';
import '../../../../state/updater_controller.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';

Future<void> showUpdateBottomSheet(
  BuildContext context, {
  required UpdateInfo info,
  required UpdaterController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.fyle.surface,
    isScrollControlled: true,
    builder: (ctx) => _UpdateSheetBody(info: info, controller: controller),
  );
}

class _UpdateSheetBody extends StatelessWidget {
  const _UpdateSheetBody({
    required this.info,
    required this.controller,
  });

  final UpdateInfo info;
  final UpdaterController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final maxH = MediaQuery.sizeOf(context).height * 0.7;

    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final downloading = controller.isDownloading;
          final pct = (controller.downloadProgress * 100).round();

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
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
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.system_update_rounded,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update Available',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              '${info.tagName}${info.apkSizeBytes > 0 ? ' · ${FyleFormatters.formatBytes(info.apkSizeBytes)}' : ''}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: p.accent),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (info.releaseNotes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            info.releaseNotes,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(height: 1.48),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (downloading) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: controller.downloadProgress > 0
                            ? controller.downloadProgress
                            : null,
                        minHeight: 7,
                        color: p.accent,
                        backgroundColor: p.surfaceHighlight,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Downloading update… $pct%',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: PressableScale(
                            hapticOnTap: true,
                            onTap: () {
                              controller.skipVersion(info.version);
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: p.surfaceElevated,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: p.border),
                              ),
                              child: Center(
                                child: Text(
                                  'Skip Version',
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
                            onTap: () {
                              HapticFeedback.lightImpact();
                              controller.downloadAndInstall(info);
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Center(
                                child: Text(
                                  'Update Now',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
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
    );
  }
}
