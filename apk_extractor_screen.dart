import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/apk_models.dart';
import '../../../state/app_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/fyle_icons.dart';

class ApkExtractorScreen extends StatefulWidget {
  const ApkExtractorScreen({
    super.key,
    required this.nativeService,
    required this.appController,
  });

  final NativePlatformService nativeService;
  final AppController appController;

  @override
  State<ApkExtractorScreen> createState() => _ApkExtractorScreenState();
}

class _ApkExtractorScreenState extends State<ApkExtractorScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, Uint8List?> _iconCache = {};
  final Set<String> _iconLoading = {};
  final Set<String> _busyPackages = {};

  List<InstalledAppInfo> _apps = const [];
  bool _isLoading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadApps() async {
    setState(() => _isLoading = true);
    final list = await widget.nativeService.listInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = list;
      _isLoading = false;
    });
  }

  void _ensureIconLoaded(String packageName) {
    if (_iconCache.containsKey(packageName) ||
        _iconLoading.contains(packageName)) {
      return;
    }
    _iconLoading.add(packageName);
    widget.nativeService.getAppIcon(packageName, size: 128).then((bytes) {
      if (!mounted) return;
      _iconLoading.remove(packageName);
      setState(() => _iconCache[packageName] = bytes);
    });
  }

  List<InstalledAppInfo> get _filteredApps {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _apps;
    return _apps
        .where(
          (a) =>
              a.appName.toLowerCase().contains(q) ||
              a.packageName.toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _extract(InstalledAppInfo app) async {
    if (_busyPackages.contains(app.packageName)) return;
    setState(() => _busyPackages.add(app.packageName));
    try {
      final savedPath = await widget.nativeService.extractApk(
        sourcePath: app.sourceDir,
        fileName: app.suggestedFileName,
      );
      if (!mounted) return;
      if (savedPath != null) {
        FyleHaptics.light();
        widget.appController.bumpStorageRevision();
        _showSnack('Saved to Download/Fyle APKs/${savedPath.split('/').last}');
      } else {
        _showSnack('Could not extract ${app.appName}');
      }
    } finally {
      if (mounted) {
        setState(() => _busyPackages.remove(app.packageName));
      }
    }
  }

  Future<void> _share(InstalledAppInfo app) async {
    if (_busyPackages.contains(app.packageName)) return;
    setState(() => _busyPackages.add(app.packageName));
    try {
      final savedPath = await widget.nativeService.extractApk(
        sourcePath: app.sourceDir,
        fileName: app.suggestedFileName,
      );
      if (savedPath != null) {
        final ok = await widget.nativeService.shareFiles([savedPath]);
        if (!mounted) return;
        if (!ok) {
          _showSnack('Unable to share APK');
        }
      } else {
        // Fallback: share direct source APK via FileProvider
        final ok = await widget.nativeService.shareFiles([app.sourceDir]);
        if (!mounted) return;
        if (!ok) {
          _showSnack('Unable to share APK');
        }
      }
    } finally {
      if (mounted) {
        setState(() => _busyPackages.remove(app.packageName));
      }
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
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final apps = _filteredApps;

    return Scaffold(
      backgroundColor: p.background,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 12),
            child: Row(
              children: [
                OutlinedHeaderButton(
                  icon: Icons.arrow_back_rounded,
                  semanticLabel: 'Back',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'APK Extractor',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        _isLoading
                            ? 'Reading installed apps…'
                            : '${apps.length} app${apps.length == 1 ? '' : 's'} • Saves to Download/Fyle APKs',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedHeaderButton(
                  icon: Icons.refresh_rounded,
                  semanticLabel: 'Refresh apps',
                  size: 44,
                  onTap: _isLoading ? null : _loadApps,
                ),
              ],
            ),
          ),

          // Instant search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Container(
              height: 48,
              decoration: p.cardDecoration(radius: 16),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(
                  fontSize: 15,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Search installed apps…',
                  hintStyle: TextStyle(color: p.textSecondary, fontSize: 14.5),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: p.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Color(0xFF0EA5E9),
                    ),
                  )
                : apps.isEmpty
                    ? EmptyState(
                        icon: Icons.android_rounded,
                        title: _query.isNotEmpty
                            ? 'No matching apps'
                            : 'No user apps found',
                        message: _query.isNotEmpty
                            ? 'Try another app name or package.'
                            : 'User-installed apps on this device will appear here.',
                      )
                    : ListView.separated(
                        physics: FylePhysics.scrollPhysics,
                        scrollCacheExtent: const ScrollCacheExtent.pixels(900),
                        padding: EdgeInsets.fromLTRB(20, 2, 20, bottomPad + 32),
                        itemCount: apps.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 11),
                        itemBuilder: (context, index) {
                          final app = apps[index];
                          _ensureIconLoaded(app.packageName);
                          final iconBytes = _iconCache[app.packageName];
                          final busy = _busyPackages.contains(app.packageName);

                          return RepaintBoundary(
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: p.cardDecoration(radius: 22),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: p.isDark
                                          ? const Color(0xFF0EA5E9)
                                              .withValues(alpha: 0.14)
                                          : const Color(0xFFF0F9FF),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: iconBytes != null
                                        ? ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Image.memory(
                                              iconBytes,
                                              width: 48,
                                              height: 48,
                                              fit: BoxFit.contain,
                                              gaplessPlayback: true,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.android_rounded,
                                            size: 26,
                                            color: Color(0xFF0EA5E9),
                                          ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          app.appName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'v${app.versionName} • ${FyleFormatters.formatBytes(app.apkSizeBytes)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: p.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (busy)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF0EA5E9),
                                        ),
                                      ),
                                    )
                                  else ...[
                                    PressableScale(
                                      hapticOnTap: true,
                                      pressedScale: 0.92,
                                      onTap: () => _share(app),
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: p.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: Icon(
                                          Icons.share_rounded,
                                          size: 17,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    PressableScale(
                                      hapticOnTap: true,
                                      pressedScale: 0.94,
                                      onTap: () => _extract(app),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFF0EA5E9),
                                              Color(0xFF0284C7),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Extract',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
