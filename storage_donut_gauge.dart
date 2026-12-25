import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/storage_info.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';
import '../../../core/utils/formatters.dart';

/// Bold, prominent Hero Storage Card (`minHeight: 236dp`, `borderRadius: 30`, `padding: 22dp`)
/// with a thick `160dp` donut ring on the left and chunky stat pill chips + `Analyze →` pill CTA.
class StorageDonutGauge extends StatelessWidget {
  const StorageDonutGauge({
    super.key,
    required this.volumeInfo,
    required this.isLoading,
    this.onTap,
  });

  final StorageVolumeInfo volumeInfo;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final fraction = volumeInfo.usedFraction;
    final hasData = volumeInfo.totalBytes > 0;
    final usedText = hasData
        ? FyleFormatters.formatBytes(volumeInfo.usedBytes)
        : (isLoading ? '…' : '0 B');
    final freeText = hasData
        ? FyleFormatters.formatBytes(volumeInfo.freeBytes)
        : (isLoading ? '…' : '0 B');
    final totalText = hasData
        ? FyleFormatters.formatBytes(volumeInfo.totalBytes)
        : (isLoading ? '…' : '0 B');

    return RepaintBoundary(
      child: PressableScale(
        hapticOnTap: true,
        pressedScale: 0.975,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 236),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.isDark
                  ? const [Color(0xFF1B1630), Color(0xFF111118)]
                  : const [Color(0xFFF6F3FF), Color(0xFFFFFFFF)],
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: p.isDark
                  ? const Color(0x22FFFFFF)
                  : const Color(0xFFE7DFFF),
              width: p.isDark ? 1.2 : 1.0,
            ),
            boxShadow: p.isDark
                ? const [
                    BoxShadow(
                      color: Color(0x24000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x141A1D26),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Stack(
              children: [
                // Soft ambient purple glow tucked behind the donut ring
                Positioned(
                  left: -50,
                  top: -40,
                  width: 260,
                  height: 260,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF7C5CFF)
                                .withValues(alpha: p.isDark ? 0.16 : 0.08),
                            const Color(0xFF7C5CFF).withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Left Column — Larger, thicker 160dp Donut Ring (20dp stroke)
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0.0, end: fraction),
                        duration: const Duration(milliseconds: 850),
                        curve: Curves.easeOutCubic,
                        builder: (context, animatedFraction, _) {
                          final pct = (animatedFraction * 100).round();
                          return SizedBox(
                            width: 152,
                            height: 152,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size(152, 152),
                                  painter: _BoldDonutPainter(
                                    progress: animatedFraction,
                                    trackColor: p.isDark
                                        ? const Color(0xFF232231)
                                        : const Color(0xFFEBEBF2),
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$pct%',
                                      style: TextStyle(
                                        fontSize: 35,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -1.1,
                                        height: 1.0,
                                        color: p.isDark
                                            ? const Color(0xFFA284FF)
                                            : FyleColors.purpleEnd,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'used',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      const SizedBox(width: 18),

                      // Right Column — Bold typography hierarchy + chunky stat pills + CTA
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'INTERNAL STORAGE',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.15,
                                color: p.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                usedText,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8,
                                  height: 1.05,
                                  color: p.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'of $totalText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            _StatPillChip(
                              dotColor: FyleColors.purpleSolid,
                              glowColor: const Color(0x667C5CFF),
                              tintColor: p.isDark
                                  ? const Color(0x1E7C5CFF)
                                  : const Color(0x127C5CFF),
                              label: 'Used',
                              value: usedText,
                            ),
                            const SizedBox(height: 8),
                            _StatPillChip(
                              dotColor: const Color(0xFF10B981),
                              tintColor: p.isDark
                                  ? const Color(0x1C10B981)
                                  : const Color(0x1210B981),
                              label: 'Free',
                              value: freeText,
                            ),
                            if (onTap != null) ...[
                              const SizedBox(height: 14),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0x287C5CFF),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Analyze',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: p.isDark
                                              ? const Color(0xFFB59CFF)
                                              : FyleColors.purpleEnd,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: p.isDark
                                            ? const Color(0xFFB59CFF)
                                            : FyleColors.purpleEnd,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatPillChip extends StatelessWidget {
  const _StatPillChip({
    required this.dotColor,
    required this.tintColor,
    required this.label,
    required this.value,
    this.glowColor,
  });

  final Color dotColor;
  final Color tintColor;
  final Color? glowColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: glowColor != null
                  ? [
                      BoxShadow(
                        color: glowColor!,
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoldDonutPainter extends CustomPainter {
  const _BoldDonutPainter({
    required this.progress,
    required this.trackColor,
  });

  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 20.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Single smooth background track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);

    // Single clean vibrant purple arc with rounded caps (zero seam artifacts)
    final arcPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFA284FF), Color(0xFF6842FF)],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _BoldDonutPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.trackColor != trackColor;
}
