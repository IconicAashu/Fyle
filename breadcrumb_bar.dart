import 'package:material_ui/material_ui.dart';

import '../../../../state/browse_controller.dart';
import '../../../core/motion/fyle_physics.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/theme/fyle_colors.dart';

class BreadcrumbBar extends StatefulWidget {
  const BreadcrumbBar({
    super.key,
    required this.segments,
    required this.onTapSegment,
  });

  final List<BreadcrumbSegment> segments;
  final ValueChanged<String> onTapSegment;

  @override
  State<BreadcrumbBar> createState() => _BreadcrumbBarState();
}

class _BreadcrumbBarState extends State<BreadcrumbBar> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant BreadcrumbBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segments.length != widget.segments.length ||
        (oldWidget.segments.isNotEmpty &&
            widget.segments.isNotEmpty &&
            oldWidget.segments.last.path != widget.segments.last.path)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients) return;
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: FylePhysics.mediumDuration,
          curve: FylePhysics.smoothOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: FylePhysics.scrollPhysics,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: widget.segments.length,
        separatorBuilder: (_, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: p.textTertiary,
          ),
        ),
        itemBuilder: (context, index) {
          final seg = widget.segments[index];
          final isLast = index == widget.segments.length - 1;
          return Center(
            child: PressableScale(
              hapticOnTap: true,
              pressedScale: 0.94,
              onTap: isLast ? null : () => widget.onTapSegment(seg.path),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isLast ? p.surfaceElevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  border: isLast
                      ? Border.all(color: p.border, width: 0.7)
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (index == 0) ...[
                      Icon(
                        Icons.smartphone_rounded,
                        size: 14,
                        color: isLast ? p.textPrimary : p.textSecondary,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      seg.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: isLast ? p.textPrimary : p.textSecondary,
                            fontWeight:
                                isLast ? FontWeight.w600 : FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
