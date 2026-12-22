import 'dart:math' as math;
import 'dart:ui';

enum Gesture { swipeLeft, swipeRight, swipeDown, doubleTap }

class SwipeConfig {
  const SwipeConfig({
    required this.minSwipeDistance,
    required this.longSwipeDistance,
    required this.maxTapMovement,
    required this.maxDoubleTapDistance,
    this.maxSwipeDurationMs = 1500,
    this.horizontalDominance = 1.5,
    this.maxTapDurationMs = 350,
    this.maxDoubleTapGapMs = 400,
  });

  /// Distances in logical pixels (the same unit as Android dp and iOS points).
  factory SwipeConfig.forWidth(double screenWidth) => SwipeConfig(
    minSwipeDistance: 72,
    longSwipeDistance: math.max(72, screenWidth * 0.4),
    maxTapMovement: 16,
    maxDoubleTapDistance: 96,
  );

  /// Minimum horizontal travel for a swipe.
  final double minSwipeDistance;

  /// Horizontal travel at which a swipe counts regardless of how slow it was.
  final double longSwipeDistance;

  /// Normal swipes must finish within this time.
  final int maxSwipeDurationMs;

  /// Horizontal travel must be at least this many times the vertical travel.
  final double horizontalDominance;

  /// A tap may move at most this far.
  final double maxTapMovement;
  final int maxTapDurationMs;

  /// Max time between the first tap's release and the second tap's press.
  final int maxDoubleTapGapMs;
  final double maxDoubleTapDistance;
}

/// Widget-free recogniser for horizontal swipes and double taps.
///
/// Tuned for users who cannot see the screen:
///  - swipes may start anywhere, may be slow, and may drift diagonally (up to ~34°);
///  - a very long drag counts even if it was slow;
///  - multi-finger touches never count (avoids accidental triggers);
///  - a swipe is decided from the touch-down and touch-up points only, so jitter in between
///    does not matter.
///
/// Feed it raw touch events (see MainShell).
class SwipeDetector {
  SwipeDetector(this.config);

  SwipeConfig config;

  bool _tracking = false;
  bool _multiTouch = false;
  Offset _down = Offset.zero;
  int _downTime = 0;

  int? _lastTapUpTime;
  Offset _lastTap = Offset.zero;

  void onDown(Offset position, int timeMs) {
    _tracking = true;
    _multiTouch = false;
    _down = position;
    _downTime = timeMs;
  }

  /// A second finger touched the screen: this touch sequence can no longer be a gesture.
  void onExtraPointer() {
    _multiTouch = true;
    _lastTapUpTime = null;
  }

  void onCancel() {
    _tracking = false;
    _lastTapUpTime = null;
  }

  /// Returns the recognised gesture, or null.
  Gesture? onUp(Offset position, int timeMs) {
    if (!_tracking) return null;
    _tracking = false;
    if (_multiTouch) return null;

    final travel = position - _down;
    final duration = timeMs - _downTime;

    if (_isSwipe(travel, duration)) {
      _lastTapUpTime = null;
      if (travel.dy >= config.minSwipeDistance &&
          travel.dy >= 2.5 * travel.dx.abs()) {
        return Gesture.swipeDown;
      }
      return travel.dx > 0 ? Gesture.swipeRight : Gesture.swipeLeft;
    }

    if (travel.distance <= config.maxTapMovement &&
        duration <= config.maxTapDurationMs) {
      final lastUp = _lastTapUpTime;
      final isSecondTap =
          lastUp != null &&
          _downTime >= lastUp &&
          _downTime - lastUp <= config.maxDoubleTapGapMs &&
          (_down - _lastTap).distance <= config.maxDoubleTapDistance;
      if (isSecondTap) {
        _lastTapUpTime = null;
        return Gesture.doubleTap;
      }
      _lastTapUpTime = timeMs;
      _lastTap = position;
      return null;
    }

    _lastTapUpTime = null;
    return null;
  }

  bool _isSwipe(Offset travel, int durationMs) {
    final dx = travel.dx.abs();
    final dy = travel.dy.abs();
    final horizontal =
        dx >= config.minSwipeDistance && dx >= config.horizontalDominance * dy;
    final down =
        travel.dy >= config.minSwipeDistance &&
        travel.dy >= 2.5 * dx;
    if (!horizontal && !down) return false;
    return durationMs <= config.maxSwipeDurationMs ||
        math.max(dx, dy) >= config.longSwipeDistance;
  }
}
