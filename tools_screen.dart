import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../data/services/thumbnail_cache_service.dart';
import '../../../state/app_controller.dart';
import '../../../state/storage_analyzer_controller.dart';
import '../../../state/trash_controller.dart';
import '../../../state/vault_controller.dart';
import '../../../state/wifi_bridge_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/fyle_icons.dart';
import 'apk_extractor_screen.dart';
import 'private_vault_screen.dart';
import 'storage_analyzer_screen.dart';
import 'trash_screen.dart';
import 'wifi_bridge_screen.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({
    super.key,
    required this.appController,
    required this.storageRepository,
    required this.wifiBridgeController,
    required this.storageAnalyzerController,
    required this.vaultController,
    required this.trashController,
    required this.nativeService,
    required this.thumbnailCache,
    this.onOpenSettings,
    this.onRevealFolderInBrowse,
  });

  final AppController appController;
  final StorageRepository storageRepository;
  final WifiBridgeController wifiBridgeController;
  final StorageAnalyzerController storageAnalyzerController;
  final VaultController vaultController;
  final TrashController trashController;
  final NativePlatformService nativeService;
  final ThumbnailCacheService thumbnailCache;
  final VoidCallback? onOpenSettings;
  final ValueChanged<String>? onRevealFolderInBrowse;

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _syncPulseAnimation();
    widget.wifiBridgeController.addListener(_syncPulseAnimation);
  }

  void _syncPulseAnimation() {
    if (widget.wifiBridgeController.isRunning) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 1.0;
    }
  }

  @override
  void dispose() {
    widget.wifiBridgeController.removeListener(_syncPulseAnimation);
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.wifiBridgeController,
        widget.storageAnalyzerController,
        widget.vaultController,
        widget.trashController,
      ]),
      builder: (context, _) {
        final bridgeLive = widget.wifiBridgeController.isRunning;
        final bridgeUrl = widget.wifiBridgeController.url;

        // Dynamic Storage Analyzer subtitle
        final analyzer = widget.storageAnalyzerController;
        final analyzerSubtitle = analyzer.hasScanned
            ? (analyzer.result.totalDuplicateWastedBytes > 0
                ? '${FyleFormatters.formatBytes(analyzer.result.totalDuplicateWastedBytes)} duplicates found'
                : '${analyzer.result.largeFiles.length} large files')
            : 'Large files & duplicates';

        // Dynamic Private Vault subtitle
        final vault = widget.vaultController;
        final vaultSubtitle = !vault.isSetup
            ? 'PIN & biometric lock'
            : (!vault.isUnlocked
                ? 'Locked • Tap to unlock'
                : '${vault.items.length} protected file${vault.items.length == 1 ? '' : 's'}');

        // Dynamic Recycle Bin subtitle
        final trash = widget.trashController;
        final trashSubtitle = trash.items.isEmpty
            ? '30-day deleted files'
            : '${trash.items.length} item${trash.items.length == 1 ? '' : 's'} • ${FyleFormatters.formatBytes(trash.totalBytes)}';

        return CustomScrollView(
          physics: FylePhysics.scrollPhysics,
          scrollCacheExtent: const ScrollCacheExtent.pixels(900),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, topPad + 18, 20, 20),
                child: Row(
                  children: [
                    Text(
                      'Tools',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: p.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (widget.onOpenSettings != null)
                      OutlinedHeaderButton(
                        icon: Icons.settings_outlined,
                        semanticLabel: 'Settings',
                        onTap: widget.onOpenSettings,
                      ),
                  ],
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.list(
                children: [
                  // ONLY Full-Width Hero Card — Wi-Fi PC Bridge
                  _HeroGradientToolCard(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8E6BFF), Color(0xFF6842FF)],
                    ),
                    shadowColor: const Color(0x3D7C5CFF),
                    icon: Icons.wifi_tethering_rounded,
                    pillText: bridgeLive ? 'LIVE' : 'OFFLINE',
                    pillLeading: bridgeLive
                        ? FadeTransition(
                            opacity: Tween<double>(begin: 0.35, end: 1.0)
                                .animate(_pulseController),
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFF4ADE80),
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                    pillHighlight: bridgeLive,
                    title: 'Wi-Fi PC Bridge',
                    subtitle: bridgeLive && bridgeUrl.isNotEmpty
                        ? bridgeUrl
                        : 'Share files with your PC at full Wi-Fi speed',
                    subtitleMonospace: bridgeLive && bridgeUrl.isNotEmpty,
                    ctaLabel: 'Open Bridge',
                    ctaTextColor: const Color(0xFF6842FF),
                    onTap: () {
                      FyleHaptics.light();
                      Navigator.of(context).push(
                        FylePhysics.pageRoute<void>(
                          (_) => WifiBridgeScreen(
                            controller: widget.wifiBridgeController,
                            storageRepository: widget.storageRepository,
                            thumbnailCache: widget.thumbnailCache,
                            nativeService: widget.nativeService,
                            onRevealFolderInBrowse:
                                widget.onRevealFolderInBrowse,
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // 2x2 Compact Bento Tools Grid
                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 1.06,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      _CompactBentoToolCard(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF4F8BFF), Color(0xFF2563EB)],
                        ),
                        shadowColor: const Color(0x332563EB),
                        icon: Icons.donut_large_rounded,
                        title: 'Storage Analyzer',
                        subtitle: analyzerSubtitle,
                        onTap: () {
                          FyleHaptics.light();
                          Navigator.of(context).push(
                            FylePhysics.pageRoute<void>(
                              (_) => StorageAnalyzerScreen(
                                controller: widget.storageAnalyzerController,
                                thumbnailCache: widget.thumbnailCache,
                              ),
                            ),
                          );
                        },
                      ),
                      _CompactBentoToolCard(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                        ),
                        shadowColor: const Color(0x33059669),
                        icon: Icons.lock_rounded,
                        title: 'Private Vault',
                        subtitle: vaultSubtitle,
                        onTap: () {
                          FyleHaptics.light();
                          Navigator.of(context).push(
                            FylePhysics.pageRoute<void>(
                              (_) => PrivateVaultScreen(
                                appController: widget.appController,
                                controller: widget.vaultController,
                                storageRepository: widget.storageRepository,
                                nativeService: widget.nativeService,
                              ),
                            ),
                          );
                        },
                      ),
                      _CompactBentoToolCard(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFF6B8B), Color(0xFFE11D48)],
                        ),
                        shadowColor: const Color(0x33E11D48),
                        icon: Icons.delete_sweep_rounded,
                        title: 'Recycle Bin',
                        subtitle: trashSubtitle,
                        onTap: () {
                          FyleHaptics.light();
                          Navigator.of(context).push(
                            FylePhysics.pageRoute<void>(
                              (_) => TrashScreen(
                                controller: widget.trashController,
                                thumbnailCache: widget.thumbnailCache,
                              ),
                            ),
                          );
                        },
                      ),
                      _CompactBentoToolCard(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF0EA5E9), Color(0xFF0284C7)],
                        ),
                        shadowColor: const Color(0x330284C7),
                        icon: Icons.android_rounded,
                        title: 'APK Extractor',
                        subtitle: 'Export & share apps',
                        onTap: () {
                          FyleHaptics.light();
                          Navigator.of(context).push(
                            FylePhysics.pageRoute<void>(
                              (_) => ApkExtractorScreen(
                                nativeService: widget.nativeService,
                                appController: widget.appController,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: SizedBox(height: bottomPad + 120),
            ),
          ],
        );
      },
    );
  }
}

class _HeroGradientToolCard extends StatelessWidget {
  const _HeroGradientToolCard({
    required this.gradient,
    required this.shadowColor,
    required this.icon,
    required this.pillText,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.ctaTextColor,
    required this.onTap,
    this.pillLeading,
    this.pillHighlight = false,
    this.subtitleMonospace = false,
  });

  final LinearGradient gradient;
  final Color shadowColor;
  final IconData icon;
  final String pillText;
  final Widget? pillLeading;
  final bool pillHighlight;
  final String title;
  final String subtitle;
  final bool subtitleMonospace;
  final String ctaLabel;
  final Color ctaTextColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: PressableScale(
        pressedScale: 0.965,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 164),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: const Color(0x28FFFFFF),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: Colors.white, size: 28),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: pillHighlight
                          ? FyleColors.success.withValues(alpha: 0.30)
                          : const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: pillHighlight
                            ? const Color(0xFF86EFAC).withValues(alpha: 0.7)
                            : Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pillLeading != null) ...[
                          pillLeading!,
                          const SizedBox(width: 6),
                        ],
                        Text(
                          pillText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.75,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.86),
                  fontSize: 13.5,
                  fontWeight:
                      subtitleMonospace ? FontWeight.w700 : FontWeight.w500,
                  fontFamily: subtitleMonospace ? 'monospace' : null,
                  height: 1.32,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ctaLabel,
                      style: TextStyle(
                        color: ctaTextColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: ctaTextColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactBentoToolCard extends StatelessWidget {
  const _CompactBentoToolCard({
    required this.gradient,
    required this.shadowColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final LinearGradient gradient;
  final Color shadowColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: PressableScale(
        pressedScale: 0.955,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 156),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0x2BFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: Colors.white, size: 23),
                  ),
                  const Spacer(),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.86),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
