import 'package:flutter/widgets.dart';

import 'direction_digit_counter.dart';
import 'line_crossing_digit_counter.dart';

typedef DigitCountCallback = void Function(int? digit, bool wasTap);

/// Captures one touch per digit, using either direction changes or horizontal line crossings.
class DrawingPad extends StatefulWidget {
  const DrawingPad({
    super.key,
    required this.enabled,
    required this.showInk,
    required this.lineCount,
    this.countDirections = false,
    required this.onTouchStarted,
    required this.onTouchCancelled,
    required this.onLineCrossed,
    required this.onDigitDrawn,
  });

  final bool enabled;
  final bool showInk;
  final int lineCount;
  final bool countDirections;
  final VoidCallback onTouchStarted;
  final VoidCallback onTouchCancelled;
  final VoidCallback onLineCrossed;
  final DigitCountCallback onDigitDrawn;

  @override
  State<DrawingPad> createState() => _DrawingPadState();
}

class _DrawingPadState extends State<DrawingPad> {
  static const _maxTapMovement = 16.0;
  static const _maxTapDurationMs = 350;

  final _ink = _Ink();
  int? _pointer;
  LineCrossingDigitCounter? _lines;
  DirectionDigitCounter? _directions;
  Offset _downPosition = Offset.zero;
  int _downTimeMs = 0;
  int _crossings = 0;

  @override
  void didUpdateWidget(DrawingPad old) {
    super.didUpdateWidget(old);
    if ((old.enabled && !widget.enabled) || old.lineCount != widget.lineCount ||
        old.countDirections != widget.countDirections) {
      _pointer = null;
      _lines = null;
      _directions = null;
      _ink.clear();
    }
  }

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  void _onDown(PointerDownEvent event) {
    if (!widget.enabled || _pointer != null || widget.lineCount <= 0) return;
    final height = context.size?.height ?? 0;
    if (height <= 0) return;

    _pointer = event.pointer;
    _downPosition = event.localPosition;
    _downTimeMs = event.timeStamp.inMilliseconds;
    _crossings = 0;
    if (widget.countDirections) {
      _directions = DirectionDigitCounter(event.localPosition);
    } else {
      _lines = LineCrossingDigitCounter(lineCount: widget.lineCount)
        ..begin(y: event.localPosition.dy, height: height);
    }
    _ink.begin(event.localPosition);
    widget.onTouchStarted();
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _ink.extend(event.localPosition);
    _countSegments(event.localPosition);
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _ink.extend(event.localPosition);
    _countSegments(event.localPosition);
    final directions = _directions;
    final digit = directions == null ? _lines?.finish() : directions.finish();
    _lines = null;
    _directions = null;
    final durationMs = event.timeStamp.inMilliseconds - _downTimeMs;
    final wasTap =
        digit == 0 &&
        _crossings == 0 &&
        (event.localPosition - _downPosition).distance <= _maxTapMovement &&
        durationMs <= _maxTapDurationMs;

    _pointer = null;
    _ink.clear();
    // A tap is held briefly by the owner so the app can distinguish it from a double tap.
    widget.onDigitDrawn(digit, wasTap);
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _lines = null;
    _directions = null;
    _ink.clear();
    widget.onTouchCancelled();
  }

  void _countSegments(Offset point) {
    final directions = _directions;
    if (directions != null) {
      if (directions.addPoint(point)) widget.onLineCrossed();
      return;
    }
    final crossings = _lines?.addPoint(point.dy) ?? 0;
    _crossings += crossings;
    for (var i = 0; i < crossings; i++) {
      widget.onLineCrossed();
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
        painter: widget.showInk ? _InkPainter(_ink) : null,
      ),
    ),
  );
}

class _Ink extends ChangeNotifier {
  Path? current;

  void begin(Offset point) {
    current = Path()..moveTo(point.dx, point.dy);
    notifyListeners();
  }

  void extend(Offset point) {
    current?.lineTo(point.dx, point.dy);
    notifyListeners();
  }

  void clear() {
    current = null;
    notifyListeners();
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink) : super(repaint: ink);

  final _Ink ink;

  @override
  void paint(Canvas canvas, Size size) {
    final current = ink.current;
    if (current == null) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF67E8F9), Color(0xFFC084FC)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(current, paint);
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}
