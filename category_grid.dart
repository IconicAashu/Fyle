import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/file_category.dart';
import '../../../../domain/models/storage_info.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/file_thumbnail.dart';

class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    required this.onSelectCategory,
  });

  final List<CategorySummary> categories;
  final ValueChanged<FileCategory> onSelectCategory;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: categories.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.62,
      ),
      itemBuilder: (context, index) {
        final summary = categories[index];
        return _CategoryCard(
          summary: summary,
          onTap: () => onSelectCategory(summary.category),
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.summary,
    required this.onTap,
  });

  final CategorySummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final color = FyleColors.categoryColor(summary.category, isDark: p.isDark);

    return PressableScale(
      hapticOnTap: true,
      pressedScale: 0.96,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.border, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: p.isDark ? 0.16 : 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    categoryIcon(summary.category),
                    size: 19,
                    color: color,
                  ),
                ),
                const Spacer(),
                Text(
                  FyleFormatters.formatBytes(summary.totalBytes),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                      ),
                ),
                const SizedBox(height: 1),
                Text(
                  FyleFormatters.formatCount(summary.count, 'item'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: p.textTertiary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
