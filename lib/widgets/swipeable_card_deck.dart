import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';

enum SwipeDirection { left, right, up, down }

/// Tinder-style deck: the top card follows the finger, rotates around its
/// bottom-centre, and on release either flings offscreen (rating) or springs
/// back. Right = Easy, left = Hard, up = Good, down = Again (didn't know).
///
/// The next card renders underneath at 0.95 scale and grows to 1.0 as the top
/// card departs. One GestureDetector carries both tap (flip) and pan (swipe);
/// touch slop disambiguates them.
class SwipeableCardDeck extends StatefulWidget {
  /// Identifies the current top card. When it changes the deck resets.
  final Object topId;
  final Widget topCard;
  final Widget? nextCard;
  final VoidCallback onTap;

  /// Called once the fling animation finishes. The caller must synchronously
  /// promote the next card (setState) so the frame after shows the new top
  /// card centred.
  final ValueChanged<SwipeDirection> onSwiped;

  const SwipeableCardDeck({
    super.key,
    required this.topId,
    required this.topCard,
    required this.onTap,
    required this.onSwiped,
    this.nextCard,
  });

  @override
  State<SwipeableCardDeck> createState() => _SwipeableCardDeckState();
}

enum _Mode { idle, dragging, springing, flinging }

class _SwipeableCardDeckState extends State<SwipeableCardDeck>
    with SingleTickerProviderStateMixin {
  static const double _rotationFactor = 0.26; // rad at a full card width
  static const double _flingVelocity = 700; // px/s
  static const double _horizontalCommit = 0.35; // of width
  static const double _upCommit = 0.25; // of height (up and down)

  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
  )..addListener(_tick);

  Offset _offset = Offset.zero;
  _Mode _mode = _Mode.idle;
  Size _size = Size.zero;

  // Animation endpoints
  Offset _animFrom = Offset.zero;
  Offset _animTo = Offset.zero;
  SwipeDirection? _flingDir;

  @override
  void didUpdateWidget(SwipeableCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topId != widget.topId && _mode != _Mode.flinging) {
      _controller.stop();
      _offset = Offset.zero;
      _mode = _Mode.idle;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tick() {
    switch (_mode) {
      case _Mode.springing:
        // Spring simulation runs 1 -> 0; scale the release offset by it.
        setState(() => _offset = _animFrom * _controller.value);
        break;
      case _Mode.flinging:
        final t = Motion.emphasis.transform(_controller.value.clamp(0.0, 1.0));
        setState(() => _offset = Offset.lerp(_animFrom, _animTo, t)!);
        break;
      default:
        break;
    }
  }

  void _onPanStart(DragStartDetails d) {
    if (_mode == _Mode.flinging) return;
    _controller.stop();
    _mode = _Mode.dragging;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_mode != _Mode.dragging) return;
    setState(() => _offset += d.delta);
  }

  void _onPanEnd(DragEndDetails d) {
    if (_mode != _Mode.dragging) return;
    final v = d.velocity.pixelsPerSecond;
    final w = _size.width, h = _size.height;
    final horizontalDominant = _offset.dx.abs() >= _offset.dy.abs();

    SwipeDirection? dir;
    if (horizontalDominant) {
      final fast = v.dx.abs() > _flingVelocity;
      final far = _offset.dx.abs() > w * _horizontalCommit;
      if (fast || far) {
        // Direction from velocity, falling back to offset on slow releases.
        final sign = fast ? v.dx.sign : _offset.dx.sign;
        if (sign != 0) {
          dir = sign > 0 ? SwipeDirection.right : SwipeDirection.left;
        }
      }
    } else {
      final fastUp = v.dy < -_flingVelocity;
      final farUp = _offset.dy < -h * _upCommit;
      final fastDown = v.dy > _flingVelocity;
      final farDown = _offset.dy > h * _upCommit;
      // A far drag thrown back the other way springs back instead.
      if (fastUp || (farUp && v.dy <= _flingVelocity)) {
        dir = SwipeDirection.up;
      } else if (fastDown || (farDown && v.dy >= -_flingVelocity)) {
        dir = SwipeDirection.down;
      }
    }

    if (dir != null) {
      _fling(dir, v);
    } else {
      _springBack(v);
    }
  }

  void _springBack(Offset velocity) {
    if (_offset == Offset.zero) {
      _mode = _Mode.idle;
      return;
    }
    _mode = _Mode.springing;
    _animFrom = _offset;
    // Project release velocity onto the offset direction (normalised to 1 -> 0).
    final dist = _offset.distance;
    final along =
        dist == 0
            ? 0.0
            : (velocity.dx * _offset.dx + velocity.dy * _offset.dy) /
                (dist * dist);
    final sim = SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 500, damping: 30),
      1,
      0,
      along,
    );
    _controller.animateWith(sim).whenCompleteOrCancel(() {
      if (_mode == _Mode.springing) {
        setState(() {
          _offset = Offset.zero;
          _mode = _Mode.idle;
        });
      }
    });
  }

  void _fling(SwipeDirection dir, [Offset velocity = Offset.zero]) {
    final screen = MediaQuery.sizeOf(context);
    final w = math.max(_size.width, 1.0), h = math.max(_size.height, 1.0);
    Offset target;
    switch (dir) {
      case SwipeDirection.right:
      case SwipeDirection.left:
        final sign = dir == SwipeDirection.right ? 1.0 : -1.0;
        final dx = sign * (screen.width + w);
        // Keep the vertical drift the finger had.
        final dy = _offset.dy + (velocity.dy * 0.15).clamp(-h, h);
        target = Offset(dx, dy);
        break;
      case SwipeDirection.up:
      case SwipeDirection.down:
        final sign = dir == SwipeDirection.down ? 1.0 : -1.0;
        target = Offset(
          _offset.dx + (velocity.dx * 0.1).clamp(-w, w),
          sign * (screen.height + h),
        );
        break;
    }
    final distance = (target - _offset).distance;
    final speed = math.max(velocity.distance, 1600.0);
    final ms = (distance / speed * 1000).clamp(120.0, 320.0).round();

    if (dir == SwipeDirection.down) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    _mode = _Mode.flinging;
    _flingDir = dir;
    _animFrom = _offset;
    _animTo = target;
    _controller.value = 0;
    _controller
        .animateTo(
          1,
          duration: Duration(milliseconds: ms),
          curve: Curves.linear,
        )
        .whenComplete(_finishFling);
  }

  void _finishFling() {
    if (!mounted || _mode != _Mode.flinging) return;
    final dir = _flingDir!;
    // Reset synchronously, in the same frame the parent promotes the next
    // card, so the new top card never flashes off-centre.
    setState(() {
      _offset = Offset.zero;
      _mode = _Mode.idle;
      _flingDir = null;
    });
    widget.onSwiped(dir);
  }

  /// Programmatic rating (used by accessibility actions).
  void _rate(SwipeDirection dir) {
    if (_mode == _Mode.flinging) return;
    _controller.stop();
    _fling(dir);
  }

  double get _progress {
    if (_size == Size.zero) return 0;
    final hx = (_offset.dx.abs() / (_size.width * _horizontalCommit));
    final hy = (_offset.dy.abs() / (_size.height * _upCommit));
    return math.max(hx, hy).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        final w = _size.width, h = _size.height;
        final angle = w == 0 ? 0.0 : (_offset.dx / w) * _rotationFactor;
        final horizontalDominant = _offset.dx.abs() >= _offset.dy.abs();
        final easyO =
            horizontalDominant && _offset.dx > 0
                ? (_offset.dx / (w * _horizontalCommit)).clamp(0.0, 1.0)
                : 0.0;
        final hardO =
            horizontalDominant && _offset.dx < 0
                ? (-_offset.dx / (w * _horizontalCommit)).clamp(0.0, 1.0)
                : 0.0;
        final goodO =
            !horizontalDominant && _offset.dy < 0
                ? (-_offset.dy / (h * _upCommit)).clamp(0.0, 1.0)
                : 0.0;
        final againO =
            !horizontalDominant && _offset.dy > 0
                ? (_offset.dy / (h * _upCommit)).clamp(0.0, 1.0)
                : 0.0;
        final nextScale = 0.95 + 0.05 * _progress;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.nextCard != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: nextScale,
                    child: Opacity(
                      opacity: 0.6 + 0.4 * _progress,
                      child: widget.nextCard,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: 'Flashcard. Double tap to flip.',
                customSemanticsActions: {
                  const CustomSemanticsAction(label: 'Rate easy'):
                      () => _rate(SwipeDirection.right),
                  const CustomSemanticsAction(label: 'Rate good'):
                      () => _rate(SwipeDirection.up),
                  const CustomSemanticsAction(label: 'Rate hard'):
                      () => _rate(SwipeDirection.left),
                  const CustomSemanticsAction(label: "Didn't know it"):
                      () => _rate(SwipeDirection.down),
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                  if (_mode == _Mode.idle) widget.onTap();
                },
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  child: Transform.translate(
                    offset: _offset,
                    child: Transform.rotate(
                      angle: angle,
                      alignment: Alignment.bottomCenter,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          widget.topCard,
                          _Badge(
                            label: 'EASY',
                            color: AppTheme.mint,
                            opacity: easyO,
                            alignment: const Alignment(-0.85, -0.9),
                            angle: -0.25,
                          ),
                          _Badge(
                            label: 'HARD',
                            color: AppTheme.amber,
                            opacity: hardO,
                            alignment: const Alignment(0.85, -0.9),
                            angle: 0.25,
                          ),
                          _Badge(
                            label: 'GOOD',
                            color: AppTheme.indigo,
                            opacity: goodO,
                            alignment: const Alignment(0, 0.82),
                            angle: 0,
                          ),
                          // Top of the card, clear of the thumb dragging down.
                          _Badge(
                            label: 'AGAIN',
                            color: AppTheme.coral,
                            opacity: againO,
                            alignment: const Alignment(0, -0.85),
                            angle: 0,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  final double opacity;
  final Alignment alignment;
  final double angle;

  const _Badge({
    required this.label,
    required this.color,
    required this.opacity,
    required this.alignment,
    required this.angle,
  });

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: 0.85 + 0.15 * opacity,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color, width: 3),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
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
