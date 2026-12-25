import 'package:material_ui/material_ui.dart';

import '../motion/pressable_scale.dart';
import '../theme/fyle_colors.dart';

/// Theme-matched 2-tone Purple rounded folder icon (`54x46` default).
/// Adapts between crisp Light Mode purple (`#9B7BFF -> #6842FF`, `#5B37E8` tab)
/// and luminous Dark Mode AMOLED purple (`#A688FF -> #7450FF`).
class GoldenFolderIcon extends StatelessWidget {
  const GoldenFolderIcon({
    super.key,
    this.width = 54,
    this.height = 46,
    this.showShadow = true,
  });

  final double width;
  final double height;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _PurpleFolderPainter(
            showShadow: showShadow,
            isDark: isDark,
          ),
        ),
      ),
    );
  }
}

class _PurpleFolderPainter extends CustomPainter {
  const _PurpleFolderPainter({
    required this.showShadow,
    required this.isDark,
  });

  final bool showShadow;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final tabColorTop = isDark ? const Color(0xFF6B4AFF) : FyleColors.folderLightTab;
    final tabColorBottom = isDark ? const Color(0xFF5331E0) : const Color(0xFF4F2BD9);
    final frontStart = isDark ? FyleColors.folderDarkFrontStart : FyleColors.folderLightFrontStart;
    final frontMid = isDark ? const Color(0xFF8C6BFF) : const Color(0xFF825EFF);
    final frontEnd = isDark ? FyleColors.folderDarkFrontEnd : FyleColors.folderLightFrontEnd;

    // Back tab & rear folder panel
    final backPath = Path()
      ..moveTo(0, h * 0.22)
      ..quadraticBezierTo(0, 0, w * 0.14, 0)
      ..lineTo(w * 0.35, 0)
      ..cubicTo(w * 0.43, 0, w * 0.46, h * 0.12, w * 0.53, h * 0.12)
      ..lineTo(w * 0.86, h * 0.12)
      ..quadraticBezierTo(w, h * 0.12, w, h * 0.28)
      ..lineTo(w, h * 0.80)
      ..quadraticBezierTo(w, h, w * 0.84, h)
      ..lineTo(w * 0.16, h)
      ..quadraticBezierTo(0, h, 0, h * 0.80)
      ..close();

    if (showShadow) {
      canvas.drawShadow(
        backPath,
        isDark ? const Color(0x4D7450FF) : const Color(0x386842FF),
        5.5,
        false,
      );
    }

    final backPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tabColorTop, tabColorBottom],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(backPath, backPaint);

    // Front flap
    final frontRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, h * 0.23, w, h * 0.77),
      topLeft: Radius.circular(w * 0.14),
      topRight: Radius.circular(w * 0.14),
      bottomLeft: Radius.circular(w * 0.18),
      bottomRight: Radius.circular(w * 0.18),
    );
    final frontPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [frontStart, frontMid, frontEnd],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromLTWH(0, h * 0.23, w, h * 0.77));
    canvas.drawRRect(frontRect, frontPaint);

    // Subtle crisp top-edge crease highlight
    final creasePaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.36 : 0.42)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.13, h * 0.265),
      Offset(w * 0.87, h * 0.265),
      creasePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PurpleFolderPainter oldDelegate) =>
      oldDelegate.showShadow != showShadow || oldDelegate.isDark != isDark;
}

/// Outlined `48x48` rounded-square header icon button.
class OutlinedHeaderButton extends StatelessWidget {
  const OutlinedHeaderButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.semanticLabel,
    this.size = 48,
    this.iconSize = 22,
    this.child,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final double size;
  final double iconSize;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return Semantics(
      label: semanticLabel,
      button: true,
      child: PressableScale(
        hapticOnTap: true,
        pressedScale: 0.92,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: p.border,
              width: 1.0,
            ),
            boxShadow: p.isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0A1A1D26),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
          ),
          child: Center(
            child: child ??
                Icon(
                  icon,
                  size: iconSize,
                  color: p.textPrimary,
                ),
          ),
        ),
      ),
    );
  }
}
