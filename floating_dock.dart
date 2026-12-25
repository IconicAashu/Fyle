import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/fyle_colors.dart';
import '../utils/fyle_haptics.dart';

class FloatingDock extends StatefulWidget {
  const FloatingDock({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  static const List<_DockItem> _items = [
    _DockItem(
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      semanticLabel: 'Overview',
    ),
    _DockItem(
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder_rounded,
      semanticLabel: 'Browse',
    ),
    _DockItem(
      icon: Icons.auto_awesome_mosaic_outlined,
      activeIcon: Icons.auto_awesome_mosaic_rounded,
      semanticLabel: 'Tools',
    ),
  ];

  @override
  State<FloatingDock> createState() => _FloatingDockState();
}

class _FloatingDockState extends State<FloatingDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snapController;
  double _currentSlot = 0.0;
  bool _isDragging = false;
  int _lastHapticIndex = 0;

  static const SpringDescription _snapSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 29.0,
  );

  @override
  void initState() {
    super.initState();
    _currentSlot = widget.currentIndex.toDouble();
    _lastHapticIndex = widget.currentIndex;
    _snapController = AnimationController.unbounded(
      vsync: this,
      value: _currentSlot,
    )..addListener(() {
        if (!_isDragging && mounted) {
          setState(() => _currentSlot = _snapController.value);
        }
      });
  }

  @override
  void didUpdateWidget(covariant FloatingDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && !_isDragging) {
      _lastHapticIndex = widget.currentIndex;
      _animateToSlot(widget.currentIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _animateToSlot(double target, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      _snapSpring,
      _currentSlot,
      target,
      velocity,
    );
    _snapController.animateWith(simulation);
  }

  double _applyRubberBand(double raw) {
    final maxSlot = (FloatingDock._items.length - 1).toDouble();
    if (raw < 0.0) {
      return (raw * 0.25).clamp(-0.08, 0.0);
    }
    if (raw > maxSlot) {
      return maxSlot + ((raw - maxSlot) * 0.25).clamp(0.0, 0.08);
    }
    return raw;
  }

  void _beginDrag(double localDx, double slotWidth) {
    _snapController.stop();
    setState(() => _isDragging = true);
    _updateFromDx(localDx, slotWidth);
  }

  void _updateFromDx(double localDx, double slotWidth) {
    if (slotWidth <= 0) return;
    final raw = (localDx / slotWidth) - 0.5;
    final clamped = _applyRubberBand(raw);
    final nearest = raw.round().clamp(0, FloatingDock._items.length - 1);

    setState(() {
      _currentSlot = clamped;
    });

    if (nearest != _lastHapticIndex) {
      _lastHapticIndex = nearest;
      FyleHaptics.selection();
      widget.onSelect(nearest);
    }
  }

  void _endDrag({double velocitySlotsPerSec = 0.0}) {
    if (!_isDragging) return;
    final targetIndex =
        _currentSlot.round().clamp(0, FloatingDock._items.length - 1);
    setState(() => _isDragging = false);
    if (targetIndex != widget.currentIndex) {
      _lastHapticIndex = targetIndex;
      widget.onSelect(targetIndex);
    }
    _animateToSlot(
      targetIndex.toDouble(),
      velocity: velocitySlotsPerSec.clamp(-4.0, 4.0),
    );
  }

  void _handleTapAt(double localDx, double slotWidth) {
    if (slotWidth <= 0) return;
    final index =
        (localDx / slotWidth).floor().clamp(0, FloatingDock._items.length - 1);
    FyleHaptics.selection();
    _lastHapticIndex = index;
    if (index != widget.currentIndex) {
      widget.onSelect(index);
    }
    _animateToSlot(index.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = bottomInset > 0 ? bottomInset + 10.0 : 18.0;

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomMargin),
        child: Center(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.isDark ? 0.55 : 0.10),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                  spreadRadius: -4,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                child: Container(
                  width: 216,
                  height: 60,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: p.glass,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: p.isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slotWidth =
                          constraints.maxWidth / FloatingDock._items.length;

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) =>
                            _handleTapAt(d.localPosition.dx, slotWidth),
                        onHorizontalDragStart: (d) =>
                            _beginDrag(d.localPosition.dx, slotWidth),
                        onHorizontalDragUpdate: (d) =>
                            _updateFromDx(d.localPosition.dx, slotWidth),
                        onHorizontalDragEnd: (d) => _endDrag(
                          velocitySlotsPerSec:
                              (d.primaryVelocity ?? 0.0) / slotWidth,
                        ),
                        onHorizontalDragCancel: _endDrag,
                        onLongPressStart: (d) =>
                            _beginDrag(d.localPosition.dx, slotWidth),
                        onLongPressMoveUpdate: (d) =>
                            _updateFromDx(d.localPosition.dx, slotWidth),
                        onLongPressEnd: (_) => _endDrag(),
                        onLongPressCancel: _endDrag,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Continuous 1:1 sliding active indicator pill with tactile 1.05x scale
                            Positioned(
                              left: _currentSlot * slotWidth,
                              top: 0,
                              bottom: 0,
                              width: slotWidth,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 120),
                                curve: Curves.easeOutCubic,
                                scale: _isDragging ? 1.05 : 1.0,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: p.isDark
                                        ? Colors.white.withValues(
                                            alpha: _isDragging ? 0.19 : 0.14,
                                          )
                                        : Colors.black.withValues(
                                            alpha: _isDragging ? 0.11 : 0.08,
                                          ),
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                ),
                              ),
                            ),

                            // 3 icon-only tabs with live interpolated color/scale
                            Row(
                              children: List.generate(
                                FloatingDock._items.length,
                                (index) {
                                  final item = FloatingDock._items[index];
                                  final distance =
                                      (index - _currentSlot).abs().clamp(0.0, 1.0);
                                  final proximity = 1.0 - distance;
                                  final isActiveVisual = proximity >= 0.5;
                                  final isSelected =
                                      index == widget.currentIndex;
                                  final iconColor = Color.lerp(
                                    p.textSecondary,
                                    p.textPrimary,
                                    proximity,
                                  )!;
                                  final iconScale = lerpDouble(
                                    0.96,
                                    _isDragging ? 1.12 : 1.08,
                                    proximity,
                                  )!;

                                  return Expanded(
                                    child: Semantics(
                                      label: item.semanticLabel,
                                      selected: isSelected,
                                      button: true,
                                      child: Center(
                                        child: Transform.scale(
                                          scale: iconScale,
                                          child: Icon(
                                            isActiveVisual
                                                ? item.activeIcon
                                                : item.icon,
                                            size: 24,
                                            color: iconColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem {
  const _DockItem({
    required this.icon,
    required this.activeIcon,
    required this.semanticLabel,
  });

  final IconData icon;
  final IconData activeIcon;
  final String semanticLabel;
}
