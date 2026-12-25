import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../data/services/thumbnail_cache_service.dart';
import '../../../domain/models/browse_options.dart';
import '../../../domain/models/file_category.dart';
import '../../../domain/models/file_entry.dart';
import '../../../domain/models/transfer_item.dart';
import '../../../state/wifi_bridge_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';
import '../../core/widgets/file_thumbnail.dart';
import '../../core/widgets/fyle_icons.dart';
import '../browse/widgets/file_dialogs.dart';
import '../viewers/media_viewer_launcher.dart';

class WifiBridgeScreen extends StatefulWidget {
  const WifiBridgeScreen({
    super.key,
    required this.controller,
    required this.storageRepository,
    required this.thumbnailCache,
    this.nativeService,
    this.onRevealFolderInBrowse,
  });

  final WifiBridgeController controller;
  final StorageRepository storageRepository;
  final ThumbnailCacheService thumbnailCache;
  final NativePlatformService? nativeService;
  final ValueChanged<String>? onRevealFolderInBrowse;

  @override
  State<WifiBridgeScreen> createState() => _WifiBridgeScreenState();
}

class _WifiBridgeScreenState extends State<WifiBridgeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _syncPulse();
    widget.controller.addListener(_syncPulse);
  }

  void _syncPulse() {
    if (widget.controller.isRunning) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncPulse);
    _pulseController.dispose();
    super.dispose();
  }

  String _formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '0 B/s';
    return '${FyleFormatters.formatBytes(bytesPerSec.round())}/s';
  }

  Future<void> _openQuickSharePicker() async {
    FyleHaptics.light();
    final picked = await showModalBottomSheet<List<FileEntry>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _QuickSharePickerSheet(
        repository: widget.storageRepository,
        thumbnailCache: widget.thumbnailCache,
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    widget.controller.addFilesToQuickShare(picked);
    FyleHaptics.medium();
    _showSnack(
      context,
      'Queued ${picked.length} file${picked.length == 1 ? '' : 's'} for PC',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final c = widget.controller;

    return Scaffold(
      backgroundColor: p.background,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final running = c.isRunning;
          final sharedQueue = c.sharedQueue;
          final active = c.activeTransfers;
          final completed = c.completedTransfers;
          final hasAnything =
              sharedQueue.isNotEmpty || active.isNotEmpty || completed.isNotEmpty;
          final liveSpeed = c.currentAggregateSpeedBytesPerSec;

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
                      Expanded(
                        child: Text(
                          'Wi-Fi PC Bridge',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.list(
                  children: [
                    // 1. Hero Connection Card
                    running
                        ? _LiveHeroCard(
                            url: c.url,
                            liveSpeed: liveSpeed > 0 ? _formatSpeed(liveSpeed) : null,
                            isTransitioning: c.isTransitioning,
                            pulseController: _pulseController,
                            onCopyUrl: () {
                              Clipboard.setData(ClipboardData(text: c.url));
                              FyleHaptics.light();
                              _showSnack(context, 'Copied ${c.url}');
                            },
                            onStop: () {
                              FyleHaptics.medium();
                              c.stop();
                            },
                          )
                        : _StoppedHeroCard(
                            error: c.error,
                            isTransitioning: c.isTransitioning,
                            onStart: () {
                              FyleHaptics.medium();
                              c.start();
                            },
                          ),

                    // Direct "+ Send Files to PC" button when Bridge is Live
                    if (running) ...[
                      const SizedBox(height: 14),
                      PressableScale(
                        hapticOnTap: true,
                        pressedScale: 0.97,
                        onTap: _openQuickSharePicker,
                        child: Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            gradient: FyleColors.purpleGradient,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x337C5CFF),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_to_queue_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                              SizedBox(width: 9),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '+ Send Files to PC',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // 2. Compact 4-digit PIN Lock Card
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: p.cardDecoration(radius: 22),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: p.isDark
                                      ? FyleColors.purpleSolid
                                          .withValues(alpha: 0.16)
                                      : const Color(0xFFF3F0FF),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.pin_rounded,
                                  size: 21,
                                  color: FyleColors.purpleSolid,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '4-digit PIN Lock',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      c.pinEnabled
                                          ? 'PIN: ${c.pinCode}'
                                          : 'Protect browser access with a PIN',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.pinEnabled
                                            ? FyleColors.purpleSolid
                                            : p.textSecondary,
                                        fontWeight: c.pinEnabled
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: c.pinEnabled,
                                activeTrackColor: FyleColors.purpleSolid,
                                onChanged: (v) {
                                  FyleHaptics.selection();
                                  c.setPinEnabled(v);
                                },
                              ),
                            ],
                          ),
                          if (c.pinEnabled) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: PressableScale(
                                    hapticOnTap: true,
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(text: c.pinCode),
                                      );
                                      _showSnack(
                                        context,
                                        'Copied PIN ${c.pinCode}',
                                      );
                                    },
                                    child: const _MiniPinAction(
                                      icon: Icons.copy_rounded,
                                      label: 'Copy PIN',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PressableScale(
                                    hapticOnTap: true,
                                    onTap: c.regeneratePin,
                                    child: const _MiniPinAction(
                                      icon: Icons.refresh_rounded,
                                      label: 'New PIN',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PressableScale(
                                    hapticOnTap: true,
                                    onTap: () async {
                                      final next = await showTextInputDialog(
                                        context,
                                        title: 'Set 4-digit PIN',
                                        hint: '1234',
                                        confirmLabel: 'Save',
                                        initialValue: c.pinCode,
                                      );
                                      if (next != null &&
                                          RegExp(r'^\d{4}$').hasMatch(next)) {
                                        c.setCustomPin(next);
                                      }
                                    },
                                    child: const _MiniPinAction(
                                      icon: Icons.edit_rounded,
                                      label: 'Edit',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 3. Compact 3-Stat Strip
                    Row(
                      children: [
                        Expanded(
                          child: _CompactStat(
                            icon: Icons.arrow_downward_rounded,
                            iconColor: const Color(0xFF10B981),
                            label: 'Received',
                            value: '${c.stats.uploadsCount}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CompactStat(
                            icon: Icons.arrow_upward_rounded,
                            iconColor: FyleColors.purpleSolid,
                            label: 'Sent',
                            value: '${c.stats.downloadsCount}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CompactStat(
                            icon: Icons.swap_vert_rounded,
                            iconColor: const Color(0xFF3B82F6),
                            label: 'Total',
                            value:
                                FyleFormatters.formatBytes(c.stats.totalBytes),
                          ),
                        ),
                      ],
                    ),

                    // 4. Live Activity Header
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        if (active.isNotEmpty ||
                            sharedQueue.any((q) => q.isSending))
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            'Live Activity',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        if (completed.isNotEmpty || sharedQueue.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          PressableScale(
                            hapticOnTap: true,
                            onTap: () {
                              c.clearHistory();
                              if (sharedQueue.isNotEmpty &&
                                  !sharedQueue.any((q) => q.isSending)) {
                                c.clearSharedQueue();
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Quick Share Queue + Transfers Feed
                    if (!hasAnything)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 34,
                        ),
                        decoration: p.cardDecoration(radius: 24),
                        child: Column(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: p.isDark
                                    ? FyleColors.purpleSolid
                                        .withValues(alpha: 0.16)
                                    : const Color(0xFFF3F0FF),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.sync_rounded,
                                size: 28,
                                color: FyleColors.purpleSolid,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No transfers yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap "+ Send Files to PC" or open the bridge URL on your PC browser — sent & received photos and files appear here live.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (sharedQueue.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 4),
                          child: Text(
                            'QUICK SHARE QUEUE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: p.textTertiary,
                            ),
                          ),
                        ),
                        for (final q in sharedQueue) ...[
                          _SharedQueueCard(
                            item: q,
                            thumbnailCache: widget.thumbnailCache,
                            speedText: _formatSpeed(q.speedBytesPerSec),
                            onRemove: q.isSending
                                ? null
                                : () => c.removeSharedItem(q.id),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (active.isNotEmpty || completed.isNotEmpty)
                          const SizedBox(height: 6),
                      ],
                      for (final item in active) ...[
                        _ActiveTransferCard(
                          item: item,
                          thumbnailCache: widget.thumbnailCache,
                          speedText: _formatSpeed(item.speedBytesPerSec),
                        ),
                        const SizedBox(height: 12),
                      ],
                      for (final item in completed) ...[
                        _CompletedTransferCard(
                          item: item,
                          thumbnailCache: widget.thumbnailCache,
                          onOpen: () {
                            final native = widget.nativeService;
                            final entry = item.toFileEntry();
                            if (native != null && isBuiltInMedia(entry)) {
                              openEntryInFyleViewer(
                                context,
                                entry: entry,
                                siblings: completed
                                    .map((t) => t.toFileEntry())
                                    .toList(),
                                nativeService: native,
                                repository: widget.storageRepository,
                                allowDelete: false,
                              );
                            } else {
                              c.openTransferFile(item);
                            }
                          },
                          onRevealFolder: widget.onRevealFolderInBrowse != null
                              ? () {
                                  final parent = item.toFileEntry().parentPath;
                                  Navigator.of(context).pop();
                                  widget.onRevealFolderInBrowse!(parent);
                                }
                              : null,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],

                    SizedBox(height: bottomPad + 36),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showSnack(BuildContext context, String msg) {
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
}

class _LiveHeroCard extends StatelessWidget {
  const _LiveHeroCard({
    required this.url,
    required this.liveSpeed,
    required this.isTransitioning,
    required this.pulseController,
    required this.onCopyUrl,
    required this.onStop,
  });

  final String url;
  final String? liveSpeed;
  final bool isTransitioning;
  final AnimationController pulseController;
  final VoidCallback onCopyUrl;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF8E6BFF), Color(0xFF6842FF)],
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Color(0x457C5CFF),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Animated concentric signal rings
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: pulseController,
                    builder: (context, _) {
                      final t = pulseController.value;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.scale(
                            scale: 0.8 + (t * 0.65),
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white
                                      .withValues(alpha: (1 - t) * 0.45),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: 0.72 + (((t + 0.5) % 1.0) * 0.58),
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(
                                    alpha: (1 - ((t + 0.5) % 1.0)) * 0.35,
                                  ),
                                  width: 1.6,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                    ),
                    child: const Icon(
                      Icons.wifi_tethering_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF4ADE80),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Bridge is Live',
                          maxLines: 1,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (liveSpeed != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      liveSpeed!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Open this URL in any browser on your Wi-Fi',
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            // Overflow-free URL pill using Expanded + FittedBox
            PressableScale(
              hapticOnTap: true,
              pressedScale: 0.96,
              onTap: onCopyUrl,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          url,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.copy_rounded,
                      size: 17,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            PressableScale(
              pressedScale: 0.96,
              onTap: isTransitioning ? null : onStop,
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Center(
                  child: isTransitioning
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: FyleColors.purpleEnd,
                          ),
                        )
                      : const Text(
                          'Stop Bridge',
                          style: TextStyle(
                            color: FyleColors.danger,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoppedHeroCard extends StatelessWidget {
  const _StoppedHeroCard({
    required this.error,
    required this.isTransitioning,
    required this.onStart,
  });

  final String? error;
  final bool isTransitioning;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: p.cardDecoration(radius: 28),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: p.isDark
                  ? FyleColors.purpleSolid.withValues(alpha: 0.16)
                  : const Color(0xFFF3F0FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_tethering_off_rounded,
              size: 32,
              color: FyleColors.purpleSolid,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Server Offline',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start the local HTTP bridge to send & receive files over Wi-Fi with zero cables or cloud.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.42,
              color: p.textSecondary,
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: FyleColors.danger, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 20),
          PressableScale(
            pressedScale: 0.96,
            onTap: isTransitioning ? null : onStart,
            child: Container(
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                gradient: FyleColors.purpleGradient,
                borderRadius: BorderRadius.circular(999),
                boxShadow: FyleColors.purpleFabShadow,
              ),
              child: Center(
                child: isTransitioning
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Start Bridge',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SharedQueueCard extends StatelessWidget {
  const _SharedQueueCard({
    required this.item,
    required this.thumbnailCache,
    required this.speedText,
    this.onRemove,
  });

  final SharedQueueItem item;
  final ThumbnailCacheService thumbnailCache;
  final String speedText;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final pct = (item.progressFraction * 100).round();

    final Color badgeColor;
    final String statusText;
    if (item.isSending) {
      badgeColor = FyleColors.purpleSolid;
      statusText = '↑ Sending $pct% • $speedText';
    } else if (item.isSent) {
      badgeColor = const Color(0xFF10B981);
      statusText = 'Sent ✓';
    } else if (item.isFailed) {
      badgeColor = FyleColors.danger;
      statusText = 'Failed';
    } else {
      badgeColor = const Color(0xFF3B82F6);
      statusText = 'Ready on PC';
    }

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: p.cardDecoration(radius: 20),
        child: Row(
          children: [
            FileThumbnail(
              entry: item.toFileEntry(),
              cacheService: thumbnailCache,
              size: 50,
              borderRadius: 14,
              decodeSize: 160,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        FyleFormatters.formatBytes(item.sizeBytes),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: p.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (item.isSending) ...[
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: item.sizeBytes > 0 ? item.progressFraction : null,
                        minHeight: 5,
                        color: FyleColors.purpleSolid,
                        backgroundColor: p.donutTrack,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: 'Remove',
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: p.textTertiary,
                ),
                onPressed: onRemove,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveTransferCard extends StatelessWidget {
  const _ActiveTransferCard({
    required this.item,
    required this.thumbnailCache,
    required this.speedText,
  });

  final TransferItem item;
  final ThumbnailCacheService thumbnailCache;
  final String speedText;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final incoming = item.isIncoming;
    final accent = incoming ? const Color(0xFF10B981) : FyleColors.purpleSolid;
    final pct = (item.progressFraction * 100).round();

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: p.cardDecoration(radius: 22),
        child: Row(
          children: [
            FileThumbnail(
              entry: item.toFileEntry(),
              cacheService: thumbnailCache,
              size: 52,
              borderRadius: 14,
              decodeSize: 160,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          incoming ? '↓ Receiving' : '↑ Sending',
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$pct% • $speedText',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: item.totalBytes > 0 ? item.progressFraction : null,
                      minHeight: 6,
                      color: accent,
                      backgroundColor: p.donutTrack,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${FyleFormatters.formatBytes(item.bytesTransferred)} / ${item.totalBytes > 0 ? FyleFormatters.formatBytes(item.totalBytes) : '…'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletedTransferCard extends StatelessWidget {
  const _CompletedTransferCard({
    required this.item,
    required this.thumbnailCache,
    required this.onOpen,
    this.onRevealFolder,
  });

  final TransferItem item;
  final ThumbnailCacheService thumbnailCache;
  final VoidCallback onOpen;
  final VoidCallback? onRevealFolder;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final incoming = item.isIncoming;
    final failed = item.isFailed;
    final badgeColor = failed
        ? FyleColors.danger
        : (incoming ? const Color(0xFF10B981) : FyleColors.purpleSolid);

    return RepaintBoundary(
      child: PressableScale(
        pressedScale: 0.98,
        onTap: failed ? null : onOpen,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: p.cardDecoration(radius: 20),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  FileThumbnail(
                    entry: item.toFileEntry(),
                    cacheService: thumbnailCache,
                    size: 52,
                    borderRadius: 14,
                    decodeSize: 160,
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.surface, width: 2),
                      ),
                      child: Icon(
                        failed ? Icons.close_rounded : Icons.check_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${incoming ? '↓' : '↑'} ${FyleFormatters.formatBytes(item.totalBytes > 0 ? item.totalBytes : item.bytesTransferred)} • ${FyleFormatters.formatRelativeDate(item.timestamp)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (onRevealFolder != null && !failed)
                IconButton(
                  tooltip: 'Show in Browse',
                  icon: Icon(
                    Icons.folder_open_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                  onPressed: onRevealFolder,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactStat extends StatelessWidget {
  const _CompactStat({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: p.cardDecoration(radius: 20),
      child: Column(
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPinAction extends StatelessWidget {
  const _MiniPinAction({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border, width: 0.7),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: p.textPrimary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// In-app multi-file/media picker sheet for pushing files directly to PC Quick Share Queue.
class _QuickSharePickerSheet extends StatefulWidget {
  const _QuickSharePickerSheet({
    required this.repository,
    required this.thumbnailCache,
  });

  final StorageRepository repository;
  final ThumbnailCacheService thumbnailCache;

  @override
  State<_QuickSharePickerSheet> createState() => _QuickSharePickerSheetState();
}

class _QuickSharePickerSheetState extends State<_QuickSharePickerSheet> {
  static const List<String> _tabs = ['Photos', 'Videos', 'Documents', 'Browse'];

  int _tabIndex = 0;
  bool _loading = true;
  List<FileEntry> _items = const [];
  final Map<String, FileEntry> _selected = {};
  String _browsePath = '/storage/emulated/0';

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final env = await widget.repository.getEnvironmentPaths();
    if (env != null) {
      _browsePath = env.rootPath;
    }
    await _loadTab();
  }

  Future<void> _loadTab() async {
    setState(() => _loading = true);
    List<FileEntry> result;
    if (_tabIndex == 0) {
      result = await widget.repository.getFilesByCategory(FileCategory.images);
    } else if (_tabIndex == 1) {
      result = await widget.repository.getFilesByCategory(FileCategory.videos);
    } else if (_tabIndex == 2) {
      result = await widget.repository.getFilesByCategory(FileCategory.documents);
    } else {
      result = await widget.repository.listDirectory(
        _browsePath,
        showHidden: false,
        sortField: SortField.name,
        sortDirection: SortDirection.ascending,
      );
    }
    if (!mounted) return;
    setState(() {
      _items = result;
      _loading = false;
    });
  }

  void _toggle(FileEntry entry) {
    setState(() {
      if (_selected.containsKey(entry.path)) {
        _selected.remove(entry.path);
      } else {
        _selected[entry.path] = entry;
      }
    });
    FyleHaptics.selection();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.80,
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: p.surfaceHighlight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
            child: Row(
              children: [
                Text(
                  'Send Files to PC',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: p.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: p.textSecondary),
                ),
              ],
            ),
          ),

          // Category / Browse tabs
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final selected = _tabIndex == idx;
                return PressableScale(
                  hapticOnTap: true,
                  pressedScale: 0.94,
                  onTap: () {
                    if (_tabIndex == idx) return;
                    setState(() => _tabIndex = idx);
                    _loadTab();
                  },
                  child: AnimatedContainer(
                    duration: FylePhysics.fastDuration,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: selected ? FyleColors.purpleSolid : p.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? FyleColors.purpleSolid : p.border,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _tabs[idx],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          if (_tabIndex == 3 && _browsePath != '/' && _browsePath.split('/').length > 4)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      final idx = _browsePath.lastIndexOf('/');
                      if (idx > 0) {
                        _browsePath = _browsePath.substring(0, idx);
                        _loadTab();
                      }
                    },
                    icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                    label: Text(
                      _browsePath.split('/').last,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 10),

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: FyleColors.purpleSolid,
                    ),
                  )
                : _items.isEmpty
                    ? Center(
                        child: Text(
                          'No items found',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        physics: FylePhysics.scrollPhysics,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: _items.length,
                        itemBuilder: (context, index) {
                          final entry = _items[index];
                          final isSelected = _selected.containsKey(entry.path);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: FileThumbnail(
                              entry: entry,
                              cacheService: widget.thumbnailCache,
                              size: 46,
                              borderRadius: 12,
                              decodeSize: 138,
                            ),
                            title: Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              entry.isDirectory
                                  ? 'Folder'
                                  : FyleFormatters.formatBytes(entry.sizeBytes),
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            trailing: entry.isDirectory
                                ? Icon(
                                    Icons.chevron_right_rounded,
                                    color: p.textTertiary,
                                  )
                                : Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: isSelected
                                        ? FyleColors.purpleSolid
                                        : p.textTertiary,
                                  ),
                            onTap: () {
                              if (entry.isDirectory) {
                                _browsePath = entry.path;
                                _loadTab();
                              } else {
                                _toggle(entry);
                              }
                            },
                          );
                        },
                      ),
          ),

          // Sticky Send button
          Container(
            padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPad + 16),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: PressableScale(
              hapticOnTap: true,
              pressedScale: 0.96,
              onTap: _selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, _selected.values.toList()),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  gradient:
                      _selected.isEmpty ? null : FyleColors.purpleGradient,
                  color: _selected.isEmpty ? p.surfaceHighlight : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    _selected.isEmpty
                        ? 'Select files to send'
                        : 'Queue ${_selected.length} file${_selected.length == 1 ? '' : 's'} for PC',
                    style: TextStyle(
                      color:
                          _selected.isEmpty ? p.textSecondary : Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
