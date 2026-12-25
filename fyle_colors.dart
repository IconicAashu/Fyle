import 'package:material_ui/material_ui.dart';

import '../../../domain/models/file_category.dart';

class FyleColors {
  const FyleColors._();

  // Brand Purple Gradients
  static const Color purpleStart = Color(0xFF8E6BFF);
  static const Color purpleEnd = Color(0xFF6842FF);
  static const Color purpleSolid = Color(0xFF7C5CFF);

  static const LinearGradient purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [purpleStart, purpleEnd],
  );

  // Onboarding Pink-Magenta CTA Gradient
  static const Color pinkCtaStart = Color(0xFFFF85E8);
  static const Color pinkCtaEnd = Color(0xFFF056D6);
  static const LinearGradient pinkCtaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [pinkCtaStart, pinkCtaEnd],
  );

  // Theme-Matched Purple 2-tone Folder Accents
  static const Color folderLightTab = Color(0xFF5B37E8);
  static const Color folderLightFrontStart = Color(0xFF9B7BFF);
  static const Color folderLightFrontEnd = Color(0xFF6842FF);
  static const Color folderDarkTab = Color(0xFF5B37E8);
  static const Color folderDarkFrontStart = Color(0xFFA688FF);
  static const Color folderDarkFrontEnd = Color(0xFF7450FF);

  // Dark Mode (Pure AMOLED)
  static const Color darkBackground = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF14141A);
  static const Color darkSurfaceElevated = Color(0xFF1C1C24);
  static const Color darkSurfaceHighlight = Color(0xFF262632);
  static const Color darkDonutTrack = Color(0xFF1F1F28);
  static const Color darkBorder = Color(0x14FFFFFF);
  static const Color darkTextPrimary = Color(0xFFF5F5F8);
  static const Color darkTextSecondary = Color(0xFF8E95A9);
  static const Color darkTextTertiary = Color(0xFF62687A);
  static const Color darkAccent = purpleStart;
  static const Color darkGlass = Color(0xBA121216);

  // Light Mode (Clean Crisp Soft-Shadow Aesthetic)
  static const Color lightBackground = Color(0xFFFAFAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF3F4F8);
  static const Color lightSurfaceHighlight = Color(0xFFEAECEF);
  static const Color lightDonutTrack = Color(0xFFF1F2F7);
  static const Color lightBorder = Color(0xFFEAECEF);
  static const Color lightTextPrimary = Color(0xFF1A1D26);
  static const Color lightTextSecondary = Color(0xFF8E95A9);
  static const Color lightTextTertiary = Color(0xFFA7AEC0);
  static const Color lightAccent = purpleEnd;
  static const Color lightGlass = Color(0xCCFFFFFF);

  // Soft diffused shadow for Light Mode floating cards
  static const List<BoxShadow> lightCardShadow = [
    BoxShadow(
      color: Color(0x0E1A1D26),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> purpleFabShadow = [
    BoxShadow(
      color: Color(0x4D7C5CFF),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> purpleHeroShadow = [
    BoxShadow(
      color: Color(0x407C5CFF),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  // Semantic
  static const Color danger = Color(0xFFEF4444);
  static const Color success = Color(0xFF22C55E);

  /// Rich category foreground icon colors.
  static Color categoryColor(FileCategory category, {required bool isDark}) {
    return switch (category) {
      FileCategory.documents => const Color(0xFF22C55E),
      FileCategory.images => const Color(0xFF3B82F6),
      FileCategory.videos => const Color(0xFFEC4899),
      FileCategory.audio => const Color(0xFFF59E0B),
      FileCategory.apks => const Color(0xFF06B6D4),
      FileCategory.archives => isDark ? const Color(0xFF9C80FF) : const Color(0xFF7C5CFF),
    };
  }

  /// Soft pastel rounded-square background tint for Category tiles.
  static Color categoryTileBg(FileCategory category, {required bool isDark}) {
    if (isDark) {
      return categoryColor(category, isDark: true).withValues(alpha: 0.16);
    }
    return switch (category) {
      FileCategory.documents => const Color(0xFFEDFBF2),
      FileCategory.images => const Color(0xFFEDF7FF),
      FileCategory.videos => const Color(0xFFFFF0F5),
      FileCategory.audio => const Color(0xFFFFF8EB),
      FileCategory.apks => const Color(0xFFECFEFF),
      FileCategory.archives => const Color(0xFFF3F0FF),
    };
  }
}

class FylePalette extends ThemeExtension<FylePalette> {
  const FylePalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHighlight,
    required this.donutTrack,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.glass,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHighlight;
  final Color donutTrack;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color glass;

  BoxDecoration cardDecoration({
    double radius = 20,
    bool selected = false,
  }) {
    return BoxDecoration(
      color: selected
          ? FyleColors.purpleSolid.withValues(alpha: isDark ? 0.18 : 0.08)
          : surface,
      borderRadius: BorderRadius.circular(radius),
      border: selected
          ? Border.all(
              color: FyleColors.purpleSolid.withValues(alpha: 0.65),
              width: 1.2,
            )
          : (isDark ? Border.all(color: border, width: 1.0) : null),
      boxShadow: isDark ? null : FyleColors.lightCardShadow,
    );
  }

  static const FylePalette dark = FylePalette(
    isDark: true,
    background: FyleColors.darkBackground,
    surface: FyleColors.darkSurface,
    surfaceElevated: FyleColors.darkSurfaceElevated,
    surfaceHighlight: FyleColors.darkSurfaceHighlight,
    donutTrack: FyleColors.darkDonutTrack,
    border: FyleColors.darkBorder,
    textPrimary: FyleColors.darkTextPrimary,
    textSecondary: FyleColors.darkTextSecondary,
    textTertiary: FyleColors.darkTextTertiary,
    accent: FyleColors.darkAccent,
    glass: FyleColors.darkGlass,
  );

  static const FylePalette light = FylePalette(
    isDark: false,
    background: FyleColors.lightBackground,
    surface: FyleColors.lightSurface,
    surfaceElevated: FyleColors.lightSurfaceElevated,
    surfaceHighlight: FyleColors.lightSurfaceHighlight,
    donutTrack: FyleColors.lightDonutTrack,
    border: FyleColors.lightBorder,
    textPrimary: FyleColors.lightTextPrimary,
    textSecondary: FyleColors.lightTextSecondary,
    textTertiary: FyleColors.lightTextTertiary,
    accent: FyleColors.lightAccent,
    glass: FyleColors.lightGlass,
  );

  @override
  FylePalette copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHighlight,
    Color? donutTrack,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accent,
    Color? glass,
  }) {
    return FylePalette(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHighlight: surfaceHighlight ?? this.surfaceHighlight,
      donutTrack: donutTrack ?? this.donutTrack,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accent: accent ?? this.accent,
      glass: glass ?? this.glass,
    );
  }

  @override
  FylePalette lerp(ThemeExtension<FylePalette>? other, double t) {
    if (other is! FylePalette) return this;
    return FylePalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHighlight: Color.lerp(surfaceHighlight, other.surfaceHighlight, t)!,
      donutTrack: Color.lerp(donutTrack, other.donutTrack, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      glass: Color.lerp(glass, other.glass, t)!,
    );
  }
}

extension FylePaletteContext on BuildContext {
  FylePalette get fyle =>
      Theme.of(this).extension<FylePalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? FylePalette.dark
          : FylePalette.light);
}
