import 'package:material_ui/material_ui.dart';

class FylePhysics {
  const FylePhysics._();

  /// Smooth rubber-band overscroll physics for 60/120Hz lists and grids.
  static const ScrollPhysics scrollPhysics = BouncingScrollPhysics(
    decelerationRate: ScrollDecelerationRate.normal,
    parent: AlwaysScrollableScrollPhysics(),
  );

  /// Critically damped curve for smooth, non-oscillating UI transitions.
  static const Curve smoothOut = Curves.easeOutCubic;

  /// Slight spring overshoot reserved for tactile interactions and pill glides.
  static const Curve springCurve = Curves.easeOutBack;

  static const Duration fastDuration = Duration(milliseconds: 180);
  static const Duration mediumDuration = Duration(milliseconds: 300);
  static const Duration springDuration = Duration(milliseconds: 360);

  /// Snappy 240ms native-feeling slide + fade route transition for 120Hz fluidity.
  static Route<T> pageRoute<T>(WidgetBuilder builder) {
    return PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final slide = Tween<Offset>(
          begin: const Offset(0.06, 0.0),
          end: Offset.zero,
        ).animate(curved);

        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: slide,
            child: child,
          ),
        );
      },
    );
  }
}
