import 'package:material_ui/material_ui.dart';

import '../../../data/services/native_platform_service.dart';
import '../../../data/services/updater_service.dart';
import '../../../domain/models/app_preferences.dart';
import '../../../state/app_controller.dart';
import '../../../state/updater_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/fyle_icons.dart';
import 'widgets/update_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.appController,
    required this.updaterController,
    required this.nativeService,
  });

  final AppController appController;
  final UpdaterController updaterController;
  final NativePlatformService nativeService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _cacheBytes = 0;
  bool _cacheClearedFlash = false;

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
  }

  Future<void> _loadCacheSize() async {
    final bytes = await widget.appController.thumbnailCache.getDiskCacheSizeBytes();
    if (!mounted) return;
    setState(() => _cacheBytes = bytes);
  }

  Future<void> _clearCache() async {
    await widget.appController.thumbnailCache.clearAllCache();
    await _loadCacheSize();
    if (!mounted) return;
    FyleHaptics.light();
    setState(() => _cacheClearedFlash = true);
    _showSnack('Thumbnail cache cleared');
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _cacheClearedFlash = false);
    });
  }

  Future<void> _checkUpdates() async {
    final info = await widget.updaterController.checkNow(respectSkipped: false);
    if (!mounted) return;
    if (info != null) {
      showUpdateBottomSheet(
        context,
        info: info,
        controller: widget.updaterController,
      );
    } else {
      _showSnack(
        widget.updaterController.statusMessage ??
            'Could not reach GitHub Releases',
      );
    }
  }

  void _showSnack(String msg) {
    final p = context.fyle;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(msg, style: TextStyle(color: p.textPrimary)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: p.background,
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.appController,
          widget.updaterController,
        ]),
        builder: (context, _) {
          final prefs = widget.appController.preferences;
          final checking = widget.updaterController.isChecking;

          return CustomScrollView(
            physics: FylePhysics.scrollPhysics,
            scrollCacheExtent: const ScrollCacheExtent.pixels(900),
            slivers: [
              // Clean Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 14),
                  child: Row(
                    children: [
                      OutlinedHeaderButton(
                        icon: Icons.arrow_back_rounded,
                        semanticLabel: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPad + 40),
                sliver: SliverList.list(
                  children: [
                    // 1. App Identity Hero Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: p.isDark
                              ? [
                                  const Color(0xFF231D3A),
                                  const Color(0xFF14141E),
                                ]
                              : [
                                  const Color(0xFFF4F0FF),
                                  const Color(0xFFFFFFFF),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: p.isDark
                              ? FyleColors.purpleSolid.withValues(alpha: 0.28)
                              : const Color(0xFFE7DFFF),
                          width: 1.0,
                        ),
                        boxShadow: p.isDark ? null : FyleColors.lightCardShadow,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  gradient: FyleColors.purpleGradient,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x337C5CFF),
                                      blurRadius: 14,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: GoldenFolderIcon(
                                    width: 34,
                                    height: 29,
                                    showShadow: false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          'Fyle',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.5,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: FyleColors.purpleSolid
                                                .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: const Text(
                                            'v${UpdaterService.currentVersion}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: FyleColors.purpleSolid,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Minimalist Offline File Manager',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          PressableScale(
                            hapticOnTap: true,
                            pressedScale: 0.96,
                            onTap: checking ? null : _checkUpdates,
                            child: Container(
                              width: double.infinity,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: FyleColors.purpleGradient,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: checking
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.system_update_rounded,
                                            size: 17,
                                            color: Colors.white,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Check for Updates',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2. Visual 3-Card Theme Selector
                    const _SectionHeader('APPEARANCE'),
                    Row(
                      children: [
                        Expanded(
                          child: _ThemePreviewCard(
                            label: 'System',
                            icon: Icons.brightness_auto_rounded,
                            previewBg: const Color(0xFF7C5CFF),
                            previewFg: Colors.white,
                            selected: prefs.themePreference ==
                                AppThemePreference.system,
                            onTap: () {
                              FyleHaptics.selection();
                              widget.appController.updatePreferences(
                                prefs.copyWith(
                                  themePreference: AppThemePreference.system,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ThemePreviewCard(
                            label: 'AMOLED',
                            icon: Icons.dark_mode_rounded,
                            previewBg: const Color(0xFF0A0A0E),
                            previewFg: const Color(0xFF9B7BFF),
                            selected: prefs.themePreference ==
                                AppThemePreference.dark,
                            onTap: () {
                              FyleHaptics.selection();
                              widget.appController.updatePreferences(
                                prefs.copyWith(
                                  themePreference: AppThemePreference.dark,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ThemePreviewCard(
                            label: 'Light',
                            icon: Icons.light_mode_rounded,
                            previewBg: const Color(0xFFF3F4F8),
                            previewFg: const Color(0xFFF59E0B),
                            selected: prefs.themePreference ==
                                AppThemePreference.light,
                            onTap: () {
                              FyleHaptics.selection();
                              widget.appController.updatePreferences(
                                prefs.copyWith(
                                  themePreference: AppThemePreference.light,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    // 3. Preferences Card (Pastel icon boxes!)
                    const _SectionHeader('PREFERENCES'),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: p.cardDecoration(radius: 24),
                      child: Column(
                        children: [
                          _PastelPrefRow(
                            icon: Icons.vibration_rounded,
                            iconColor: const Color(0xFFEC4899),
                            iconBg: p.isDark
                                ? const Color(0xFFEC4899).withValues(alpha: 0.16)
                                : const Color(0xFFFFF0F5),
                            title: 'Haptic Feedback',
                            subtitle: 'Subtle tactile taps across Fyle',
                            trailing: Switch.adaptive(
                              value: prefs.hapticsEnabled,
                              activeTrackColor: FyleColors.purpleSolid,
                              onChanged: (v) {
                                widget.appController.updatePreferences(
                                  prefs.copyWith(hapticsEnabled: v),
                                );
                              },
                            ),
                          ),
                          Divider(height: 1, color: p.border),
                          _PastelPrefRow(
                            icon: Icons.visibility_rounded,
                            iconColor: const Color(0xFF3B82F6),
                            iconBg: p.isDark
                                ? const Color(0xFF3B82F6).withValues(alpha: 0.16)
                                : const Color(0xFFEDF7FF),
                            title: 'Show Hidden Files',
                            subtitle: 'Show hidden dotfiles in Browse',
                            trailing: Switch.adaptive(
                              value: prefs.showHidden,
                              activeTrackColor: FyleColors.purpleSolid,
                              onChanged: (v) {
                                widget.appController.updatePreferences(
                                  prefs.copyWith(showHidden: v),
                                );
                              },
                            ),
                          ),
                          Divider(height: 1, color: p.border),
                          _PastelPrefRow(
                            icon: Icons.cleaning_services_rounded,
                            iconColor: const Color(0xFF22C55E),
                            iconBg: p.isDark
                                ? const Color(0xFF22C55E).withValues(alpha: 0.16)
                                : const Color(0xFFEDFBF2),
                            title: 'Thumbnail Cache',
                            subtitle: _cacheBytes > 0
                                ? '${FyleFormatters.formatBytes(_cacheBytes)} stored locally'
                                : 'Clean (0 B)',
                            trailing: PressableScale(
                              hapticOnTap: true,
                              onTap: _clearCache,
                              child: AnimatedContainer(
                                duration: FylePhysics.fastDuration,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _cacheClearedFlash
                                      ? FyleColors.success.withValues(alpha: 0.16)
                                      : (p.isDark
                                          ? FyleColors.purpleSolid
                                              .withValues(alpha: 0.18)
                                          : const Color(0xFFF3F0FF)),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _cacheClearedFlash ? 'Cleared' : 'Clear',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _cacheClearedFlash
                                        ? FyleColors.success
                                        : FyleColors.purpleSolid,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 4. Signature About Developer Card
                    const _SectionHeader('ABOUT DEVELOPER'),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: p.cardDecoration(radius: 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: FyleColors.purpleGradient,
                                  border: Border.all(
                                    color: p.isDark
                                        ? FyleColors.purpleStart.withValues(alpha: 0.45)
                                        : const Color(0xFFE7DFFF),
                                    width: 2.0,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x337C5CFF),
                                      blurRadius: 14,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/developer_avatar.png',
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Center(
                                      child: Text(
                                        'AK',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Aashu Kumar',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Creator & Developer of Fyle',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Clean 2x2 grid of tactile link pills
                          Row(
                            children: [
                              Expanded(
                                child: _LinkPill(
                                  icon: Icons.terminal_rounded,
                                  label: 'GitHub',
                                  onTap: () => widget.nativeService
                                      .openUrl('https://github.com/IconicAashu'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _LinkPill(
                                  icon: Icons.code_rounded,
                                  label: 'Repository',
                                  onTap: () => widget.nativeService
                                      .openUrl(UpdaterService.repoUrl),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _LinkPill(
                                  icon: Icons.send_rounded,
                                  label: 'Telegram',
                                  onTap: () => widget.nativeService
                                      .openUrl('https://t.me/VCDevlopement'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _LinkPill(
                                  icon: Icons.mail_outline_rounded,
                                  label: 'Email',
                                  onTap: () => widget.nativeService
                                      .openUrl('mailto:Aashu@hilmail.co'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: p.textTertiary,
        ),
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.label,
    required this.icon,
    required this.previewBg,
    required this.previewFg,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color previewBg;
  final Color previewFg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      pressedScale: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(2.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: selected ? FyleColors.purpleGradient : null,
          border: selected ? null : Border.all(color: p.border, width: 1),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x2E7C5CFF),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ]
              : (p.isDark ? null : FyleColors.lightCardShadow),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: previewBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: previewFg),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? FyleColors.purpleSolid : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PastelPrefRow extends StatelessWidget {
  const _PastelPrefRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
    );
  }
}

class _LinkPill extends StatelessWidget {
  const _LinkPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      hapticOnTap: true,
      pressedScale: 0.95,
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border, width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: FyleColors.purpleSolid),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
