import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/fyle_haptics.dart';

/// Instant pointer-down scale feedback driven by a physical spring.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.965,
    this.hapticOnTap = false,
    this.hapticOnLongPress = true,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool hapticOnTap;
  final bool hapticOnLongPress;
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _springPress = SpringDescription(
    mass: 1.0,
    stiffness: 620.0,
    damping: 36.0,
  );
  static const _springRelease = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 26.0,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  void _animateTo(double target, SpringDescription spring) {
    final simulation = SpringSimulation(
      spring,
      _controller.value,
      target,
      _controller.velocity,
    );
    _controller.animateWith(simulation);
  }

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    _animateTo(widget.pressedScale, _springPress);
  }

  void _handleTapUp(TapUpDetails _) {
    _animateTo(1.0, _springRelease);
  }

  void _handleTapCancel() {
    _animateTo(1.0, _springRelease);
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    if (widget.hapticOnTap) {
      FyleHaptics.selection();
    }
    widget.onTap!();
  }

  void _handleLongPress() {
    if (widget.onLongPress == null) return;
    _animateTo(1.0, _springRelease);
    if (widget.hapticOnLongPress) {
      FyleHaptics.medium();
    }
    widget.onLongPress!();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      onTap: widget.onTap != null ? _handleTap : null,
      onLongPress: widget.onLongPress != null ? _handleLongPress : null,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.scale(
            scale: _controller.value,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
