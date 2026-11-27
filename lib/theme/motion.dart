import 'package:flutter/animation.dart';

/// The app's motion vocabulary. Every animation should pull its duration and
/// curve from here so the whole app moves with one consistent personality.
class Motion {
  Motion._();

  // Durations
  static const Duration xfast = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration base = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 450);

  // Curves
  /// Things arriving on screen: fast start, gentle settle.
  static const Curve enter = Curves.easeOutCubic;

  /// Things leaving the screen: gentle start, fast finish.
  static const Curve exit = Curves.easeInCubic;

  /// Playful overshoot for small pops (badges, chips, scale-ins).
  static const Curve spring = Curves.easeOutBack;

  /// Card fling: keeps the release velocity, then eases out offscreen.
  static const Curve emphasis = Cubic(0.2, 0.7, 0.3, 1.0);
}
