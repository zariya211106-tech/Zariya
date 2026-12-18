import 'package:flutter/widgets.dart';

import 'braille_digits.dart';
import 'drawing_pad.dart';

/// Captures one braille digit per press: the user puts down the fingers for the digit's dots
/// (see [brailleDigitDots]) and lifts them. The press ends when the last finger lifts.
///
/// Fingers don't land at exactly the same moment, so every finger that touches down while
/// another is still on the screen belongs to the same press. A press in which any finger slides
/// is not a digit (it was probably meant as a swipe) and is dropped.
class BraillePad extends StatefulWidget {
  const BraillePad({
    super.key,
    required this.enabled,
    required this.showTouches,
    required this.onTouchStarted,
    required this.onTouchCancelled,
    required this.onFingerDown,
    required this.onDigitEntered,
  });

  final bool enabled;

  /// Mark where fingers are on screen. Off on the PIN screen, so nobody can read the PIN.
  final bool showTouches;

  /// The first finger of a press touched down.
  final VoidCallback onTouchStarted;

  /// The press was dropped (a finger slid, or the system took the touch).
  final VoidCallback onTouchCancelled;

  /// Any finger of a press touched down.
  final VoidCallback onFingerDown;

  /// The press ended. `digit` is null if the dots are not a braille digit. `wasTap` is true for
  /// a quick one-finger press, which might be the first half of a double tap.
  final DigitCountCallback onDigitEntered;

  @override
  State<BraillePad> createState() => _BraillePadState();
}

class _BraillePadState extends State<BraillePad> {
  /// A finger that moves further than this has slid, not pressed.
  static const _maxSlide = 40.0;
  static const _maxTapMovement = 16.0;
  static const _maxTapDurationMs = 350;

  /// Fingers still on the screen, by pointer.
  final _down = <int, Offset>{};

  /// Where each finger of this press landed.
  final _landed = <Offset>[];
  final _touches = ValueNotifier<List<Offset>>(const []);
  double _furthestMove = 0;
  int _startMs = 0;
  bool _dropped = false;

  @override
  void didUpdateWidget(BraillePad old) {
    super.didUpdateWidget(old);
    if (old.enabled && !widget.enabled) _reset();
  }

  @override
  void dispose() {
    _touches.dispose();
    super.dispose();
  }

  void _reset() {
    _down.clear();
    _landed.clear();
    _touches.value = const [];
    _furthestMove = 0;
    _dropped = false;
  }

  void _onDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    if (_down.isEmpty) {
      _reset();
      _startMs = event.timeStamp.inMilliseconds;
      widget.onTouchStarted();
    }
    _down[event.pointer] = event.localPosition;
    _landed.add(event.localPosition);
    _touches.value = _down.values.toList();
    widget.onFingerDown();
  }

  void _onMove(PointerMoveEvent event) {
    final start = _down[event.pointer];
    if (start == null) return;
    final moved = (event.localPosition - start).distance;
    if (moved > _furthestMove) _furthestMove = moved;
    if (moved > _maxSlide && !_dropped) {
      _dropped = true;
      widget.onTouchCancelled();
    }
  }

  void _onUp(PointerUpEvent event) {
    if (_down.remove(event.pointer) == null) return;
    _touches.value = _down.values.toList();
    if (_down.isNotEmpty || _dropped) return; // the press isn't over, or was dropped

    final size = context.size;
    if (size == null) return;
    final dots = brailleDots(_landed, size);
    final wasTap =
        _landed.length == 1 &&
        _furthestMove <= _maxTapMovement &&
        event.timeStamp.inMilliseconds - _startMs <= _maxTapDurationMs;
    widget.onDigitEntered(brailleDigit(dots), wasTap);
  }

  void _onCancel(PointerCancelEvent event) {
    if (_down.remove(event.pointer) == null) return;
    _touches.value = _down.values.toList();
    if (!_dropped) {
      _dropped = true;
      widget.onTouchCancelled();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onUp,
    onPointerCancel: _onCancel,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BrailleGridPainter(
          touches: _touches,
          showTouches: widget.showTouches,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        ),
      ),
    ),
  );
}

/// A faint 2 × 2 grid with the dot numbers, for users with some sight.
class _BrailleGridPainter extends CustomPainter {
  _BrailleGridPainter({
    required this.touches,
    required this.showTouches,
    required this.textDirection,
  }) : super(repaint: touches);

  final ValueNotifier<List<Offset>> touches;
  final bool showTouches;
  final TextDirection textDirection;

  static const _line = Color(0x33FFFFFF);
  static const _label = Color(0x40FFFFFF);
  static const _touch = Color(0x8067E8F9);

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = _line
      ..strokeWidth = 2;
    canvas
      ..drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), linePaint)
      ..drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), linePaint);

    for (final (dot, x, y) in const [
      (1, 0.25, 0.25),
      (2, 0.25, 0.75),
      (4, 0.75, 0.25),
      (5, 0.75, 0.75),
    ]) {
      final text = TextPainter(
        text: TextSpan(
          text: '$dot',
          style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w700, color: _label),
        ),
        textDirection: textDirection,
      )..layout();
      text.paint(
        canvas,
        Offset(size.width * x - text.width / 2, size.height * y - text.height / 2),
      );
      text.dispose();
    }

    if (!showTouches) return;
    final touchPaint = Paint()..color = _touch;
    for (final touch in touches.value) {
      canvas.drawCircle(touch, 44, touchPaint);
    }
  }

  @override
  bool shouldRepaint(_BrailleGridPainter old) =>
      old.touches != touches || old.showTouches != showTouches;
}
