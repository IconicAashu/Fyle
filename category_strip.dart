import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/file_category.dart';
import '../../../../domain/models/storage_info.dart';
import '../../../core/motion/fyle_physics.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/widgets/file_thumbnail.dart';

/// Symmetric 4-column bold pastel category grid (`76x76`, `borderRadius: 22`, `32dp` icons)
/// with zero cut-off tiles and smooth `"See all"` expansion revealing APKs & Archives.
class CategoryStrip extends StatefulWidget {
  const CategoryStrip({
    super.key,
    required this.categories,
    required this.onSelectCategory,
  });

  final List<CategorySummary> categories;
  final ValueChanged<FileCategory> onSelectCategory;

  @override
  State<CategoryStrip> createState() => _CategoryStripState();
}

class _CategoryStripState extends State<CategoryStrip> {
  bool _expanded = false;

  static const List<FileCategory> _primaryRow = [
    FileCategory.documents,
    FileCategory.images,
    FileCategory.videos,
    FileCategory.audio,
  ];

  static const List<FileCategory> _extraRow = [
    FileCategory.apks,
    FileCategory.archives,
  ];

  static String _shortLabel(FileCategory cat) {
    return switch (cat) {
      FileCategory.documents => 'Docs',
      FileCategory.images => 'Images',
      FileCategory.videos => 'Videos',
      FileCategory.audio => 'Audio',
      FileCategory.apks => 'APKs',
      FileCategory.archives => 'Archives',
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Category',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              PressableScale(
                hapticOnTap: true,
                pressedScale: 0.93,
                onTap: () => setState(() => _expanded = !_expanded),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? FyleColors.purpleSolid.withValues(alpha: 0.16)
                        : const Color(0xFFF3F0FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _expanded ? 'Less' : 'See all',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: FyleColors.purpleSolid,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Primary 4-column balanced pastel tiles (no edge cut-off!)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final cat in _primaryRow)
                Expanded(
                  child: _CategoryTile(
                    category: cat,
                    label: _shortLabel(cat),
                    onTap: () => widget.onSelectCategory(cat),
                  ),
                ),
            ],
          ),

          // Smoothly expanded extra row for APKs & Archives
          AnimatedSize(
            duration: FylePhysics.mediumDuration,
            curve: FylePhysics.smoothOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Row(
                      children: [
                        for (final cat in _extraRow)
                          Expanded(
                            child: _CategoryTile(
                              category: cat,
                              label: _shortLabel(cat),
                              onTap: () => widget.onSelectCategory(cat),
                            ),
                          ),
                        const Expanded(child: SizedBox.shrink()),
                        const Expanded(child: SizedBox.shrink()),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.label,
    required this.onTap,
  });

  final FileCategory category;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final color = FyleColors.categoryColor(category, isDark: p.isDark);
    final bg = FyleColors.categoryTileBg(category, isDark: p.isDark);

    return PressableScale(
      hapticOnTap: true,
      pressedScale: 0.92,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(22),
              border: p.isDark
                  ? Border.all(color: color.withValues(alpha: 0.22), width: 0.9)
                  : null,
            ),
            child: Icon(
              categoryIcon(category),
              size: 32,
              color: color,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.textPrimary.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}
