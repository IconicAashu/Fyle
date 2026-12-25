import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/storage_info.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';

class StorageUsageCard extends StatelessWidget {
  const StorageUsageCard({
    super.key,
    required this.volumeInfo,
    required this.categories,
    required this.isLoading,
  });

  final StorageVolumeInfo volumeInfo;
  final List<CategorySummary> categories;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final total = volumeInfo.totalBytes;
    final used = volumeInfo.usedBytes;
    final free = volumeInfo.freeBytes;
    final fraction = volumeInfo.usedFraction;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.border, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'INTERNAL STORAGE',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w600,
                      color: p.textTertiary,
                    ),
              ),
              const Spacer(),
              AnimatedOpacity(
                opacity: total > 0 ? 1.0 : 0.4,
                duration: const Duration(milliseconds: 300),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${(fraction * 100).round()}% used',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: used.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animatedUsed, _) {
              final usedLabel = total > 0
                  ? FyleFormatters.formatBytes(animatedUsed.round())
                  : (isLoading ? 'Scanning…' : '0 B');
              final totalLabel =
                  total > 0 ? FyleFormatters.formatBytes(total) : '—';
              return Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    usedLabel,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontSize: 30,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'of $totalLabel',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 15,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          // Animated multi-segment breakdown bar
          _CategoryBreakdownBar(
            totalBytes: total,
            usedBytes: used,
            categories: categories,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (final summary in categories.take(4))
                      _LegendDot(
                        color: FyleColors.categoryColor(
                          summary.category,
                          isDark: p.isDark,
                        ),
                        label: summary.category.label,
                      ),
                    _LegendDot(
                      color: p.surfaceHighlight,
                      label: 'System',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                total > 0 ? '${FyleFormatters.formatBytes(free)} free' : '',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdownBar extends StatelessWidget {
  const _CategoryBreakdownBar({
    required this.totalBytes,
    required this.usedBytes,
    required this.categories,
  });

  final int totalBytes;
  final int usedBytes;
  final List<CategorySummary> categories;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final categorized = categories.fold<int>(0, (sum, c) => sum + c.totalBytes);
    final systemOrOther = (usedBytes - categorized).clamp(0, usedBytes);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 12,
            width: double.infinity,
            color: p.surfaceElevated,
            child: totalBytes <= 0
                ? const SizedBox.shrink()
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final maxW = constraints.maxWidth;
                      final segments = <Widget>[];
                      for (final cat in categories) {
                        if (cat.totalBytes <= 0) continue;
                        final rawW = (cat.totalBytes / totalBytes) * maxW * progress;
                        if (rawW < 1.5) continue;
                        segments.add(
                          Container(
                            width: rawW,
                            height: 12,
                            color: FyleColors.categoryColor(
                              cat.category,
                              isDark: p.isDark,
                            ),
                          ),
                        );
                      }
                      if (systemOrOther > 0) {
                        final rawW = (systemOrOther / totalBytes) * maxW * progress;
                        segments.add(
                          Container(
                            width: rawW,
                            height: 12,
                            color: p.isDark
                                ? Colors.white.withValues(alpha: 0.22)
                                : Colors.black.withValues(alpha: 0.16),
                          ),
                        );
                      }
                      return Row(
                        children: segments,
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: p.textSecondary,
                fontSize: 11,
              ),
        ),
      ],
    );
  }
}
