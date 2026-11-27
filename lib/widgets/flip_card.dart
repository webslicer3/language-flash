import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/motion.dart';

/// 3D Y-axis flip driven by an explicit controller.
///
/// Give it a key per word (e.g. `ValueKey(wordId)`): a new card mounts showing
/// whichever side [showBack] asks for with NO animation, so advancing to the
/// next card never replays a flip. Only changes to [showBack] on a mounted
/// card animate.
class FlipCard extends StatefulWidget {
  final Widget front;
  final Widget back;
  final bool showBack;

  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    this.showBack = false,
  });

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.base,
    value: widget.showBack ? 1 : 0,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );

  @override
  void didUpdateWidget(FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showBack != oldWidget.showBack) {
      widget.showBack ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final angle = _curve.value * math.pi;
        final showingBack = angle > math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(showingBack ? angle - math.pi : angle),
          child: showingBack ? widget.back : widget.front,
        );
      },
    );
  }
}
