import 'package:flutter/material.dart';
import '../theme/motion.dart';

/// IndexedStack that keeps every visited tab alive (scroll positions survive)
/// and plays a quick fade + scale when the selected tab changes.
///
/// Tabs are built lazily: a tab's widget is only created the first time it is
/// selected, so unvisited tabs don't open Firestore listeners at startup.
class FadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget Function()> builders;

  const FadeIndexedStack({super.key, required this.index, required this.builders});

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: Motion.fast, value: 1);
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Motion.enter);
  late final List<Widget?> _built = List<Widget?>.filled(widget.builders.length, null);

  @override
  void didUpdateWidget(FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _built[widget.index] ??= widget.builders[widget.index]();
    return FadeTransition(
      opacity: _curve,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.985, end: 1).animate(_curve),
        child: IndexedStack(
          index: widget.index,
          children: [
            for (final w in _built) w ?? const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }
}
