import 'package:material_ui/material_ui.dart';

import '../../../state/app_controller.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/fyle_haptics.dart';

class PermissionOnboardingScreen extends StatelessWidget {
  const PermissionOnboardingScreen({
    super.key,
    required this.appController,
  });

  final AppController appController;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: FyleColors.purpleGradient,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Subtle diagonal translucent light-sheen bands across the background
            const Positioned.fill(
              child: CustomPaint(
                painter: _DiagonalSheenPainter(),
              ),
            ),

            // Positioned.fill guarantees strict 100% horizontal centering on every screen width
            Positioned.fill(
              child: ListenableBuilder(
                listenable: appController,
                builder: (context, _) {
                  final awaiting = appController.awaitingSettingsReturn;
                  return SafeArea(
                    child: SizedBox(
                      width: double.infinity,
                      height: double.infinity,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          28,
                          padding.top > 0 ? 12 : 24,
                          28,
                          padding.bottom > 0 ? 22 : 30,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Spacer(flex: 2),
                            // Centered custom layered hero illustration
                            const Center(child: _OnboardingHeroIllustration()),
                            const Spacer(flex: 2),

                            // Centered bold white 2-line headline
                            const Text(
                              'Manage your files\nin a simple way',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.18,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Centered light-lavender 2-line subtitle
                            Text(
                              'Organize, transfer, and protect all your\nlocal files effortlessly',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.80),
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                height: 1.48,
                              ),
                            ),

                            const Spacer(flex: 2),

                            if (awaiting) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 18),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: const Text(
                                  'Enable "Allow access to manage all files" in Settings, then return.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],

                            // Dead-center glowing pink-magenta CTA with concentric halo rings
                            Center(
                              child: _GlowingCtaButton(
                                onTap: () {
                                  FyleHaptics.light();
                                  if (awaiting) {
                                    appController.refreshPermission();
                                  }
                                  appController.requestPermission();
                                },
                              ),
                            ),

                            if (awaiting) ...[
                              const SizedBox(height: 12),
                              GestureDetector(
                                onTap: () {
                                  FyleHaptics.selection();
                                  appController.refreshPermission();
                                },
                                child: Text(
                                  "I've enabled it — Continue",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                    decorationColor:
                                        Colors.white.withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagonalSheenPainter extends CustomPainter {
  const _DiagonalSheenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Band 1
    paint.color = Colors.white.withValues(alpha: 0.06);
    final band1 = Path()
      ..moveTo(size.width * 0.15, 0)
      ..lineTo(size.width * 0.42, 0)
      ..lineTo(0, size.height * 0.42)
      ..lineTo(0, size.height * 0.18)
      ..close();
    canvas.drawPath(band1, paint);

    // Band 2
    paint.color = Colors.white.withValues(alpha: 0.045);
    final band2 = Path()
      ..moveTo(size.width * 0.65, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.12)
      ..lineTo(size.width * 0.12, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, size.height * 0.72)
      ..close();
    canvas.drawPath(band2, paint);

    // Soft radial glow top-right
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.14),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.85, size.height * 0.18),
          radius: size.width * 0.55,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.18),
      size.width * 0.55,
      glowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OnboardingHeroIllustration extends StatelessWidget {
  const _OnboardingHeroIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 264,
      height: 224,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Soft white halo cloud behind folder
          Container(
            width: 214,
            height: 214,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),

          // Playful balanced tilted mini file cards rising above the folder
          // 1. Pink video play card (far left)
          Positioned(
            left: 24,
            top: 34,
            child: Transform.rotate(
              angle: -0.24,
              child: const _MiniFileCard(
                bgColor: Color(0xFFFFEDF4),
                icon: Icons.play_arrow_rounded,
                iconColor: Color(0xFFEC4899),
              ),
            ),
          ),
          // 2. Green document card (center-left)
          Positioned(
            left: 74,
            top: 8,
            child: Transform.rotate(
              angle: -0.09,
              child: const _MiniFileCard(
                bgColor: Color(0xFFEDFBF2),
                icon: Icons.description_rounded,
                iconColor: Color(0xFF22C55E),
              ),
            ),
          ),
          // 3. Amber music note card (center-right)
          Positioned(
            right: 74,
            top: 10,
            child: Transform.rotate(
              angle: 0.09,
              child: const _MiniFileCard(
                bgColor: Color(0xFFFFF8E6),
                icon: Icons.music_note_rounded,
                iconColor: Color(0xFFF59E0B),
              ),
            ),
          ),
          // 4. Blue photo card (far right)
          Positioned(
            right: 24,
            top: 34,
            child: Transform.rotate(
              angle: 0.24,
              child: const _MiniFileCard(
                bgColor: Color(0xFFEDF7FF),
                icon: Icons.image_rounded,
                iconColor: Color(0xFF3B82F6),
              ),
            ),
          ),

          // High-contrast warm golden-amber 2-tone folder popping cleanly off purple
          const Positioned(
            bottom: 24,
            child: _WarmGoldenFolderIcon(width: 152, height: 124),
          ),

          // Crisp white shield badge overlapping the bottom-left of the folder
          Positioned(
            left: 34,
            bottom: 18,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: FyleColors.purpleEnd,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// High-contrast golden-amber (`#FFD046 -> #F59E0B`) hero folder for the purple onboarding canvas.
class _WarmGoldenFolderIcon extends StatelessWidget {
  const _WarmGoldenFolderIcon({
    required this.width,
    required this.height,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _WarmGoldenFolderPainter(),
        ),
      ),
    );
  }
}

class _WarmGoldenFolderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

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

    // Soft elevated shadow separating folder from purple background
    canvas.drawShadow(
      backPath,
      const Color(0x66000000),
      14.0,
      false,
    );

    final backPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF5A623), Color(0xFFD97706)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(backPath, backPaint);

    final frontRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, h * 0.23, w, h * 0.77),
      topLeft: Radius.circular(w * 0.14),
      topRight: Radius.circular(w * 0.14),
      bottomLeft: Radius.circular(w * 0.18),
      bottomRight: Radius.circular(w * 0.18),
    );
    final frontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFDE66), Color(0xFFFFD046), Color(0xFFF59E0B)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Rect.fromLTWH(0, h * 0.23, w, h * 0.77));
    canvas.drawRRect(frontRect, frontPaint);

    // Subtle crisp top highlight crease
    final creasePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.12, h * 0.27),
      Offset(w * 0.88, h * 0.27),
      creasePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniFileCard extends StatelessWidget {
  const _MiniFileCard({
    required this.bgColor,
    required this.icon,
    required this.iconColor,
  });

  final Color bgColor;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 62,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: Icon(icon, color: iconColor, size: 26),
      ),
    );
  }
}

class _GlowingCtaButton extends StatelessWidget {
  const _GlowingCtaButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Grant All Files Access',
      button: true,
      child: PressableScale(
        pressedScale: 0.91,
        onTap: onTap,
        child: SizedBox(
          width: 108,
          height: 108,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer translucent halo ring
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                    width: 1.5,
                  ),
                ),
              ),
              // Inner translucent halo ring
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.32),
                    width: 1.2,
                  ),
                ),
              ),
              // Glowing pink-magenta gradient CTA button (64x64)
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: FyleColors.pinkCtaGradient,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x73F056D6),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
