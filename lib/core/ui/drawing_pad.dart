import 'package:flutter/widgets.dart';

import 'line_crossing_digit_counter.dart';

typedef DigitCountCallback = void Function(int? digit, bool wasTap);

/// Captures one touch as a digit by counting its crossings of invisible horizontal lines.
class DrawingPad extends StatefulWidget {
  const DrawingPad({
    super.key,
    required this.enabled,
    required this.showInk,
    required this.lineCount,
    required this.onTouchStarted,
    required this.onTouchCancelled,
    required this.onLineCrossed,
    required this.onDigitDrawn,
  });

  final bool enabled;
  final bool showInk;
  final int lineCount;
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
  late LineCrossingDigitCounter _counter;
  Offset _downPosition = Offset.zero;
  int _downTimeMs = 0;
  int _crossings = 0;

  @override
  void initState() {
    super.initState();
    _counter = LineCrossingDigitCounter(lineCount: widget.lineCount);
  }

  @override
  void didUpdateWidget(DrawingPad old) {
    super.didUpdateWidget(old);
    if ((old.enabled && !widget.enabled) || old.lineCount != widget.lineCount) {
      _pointer = null;
      _counter.finish();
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
    _counter = LineCrossingDigitCounter(lineCount: widget.lineCount)
      ..begin(y: event.localPosition.dy, height: height);
    _ink.begin(event.localPosition);
    widget.onTouchStarted();
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _ink.extend(event.localPosition);
    _countCrossings(event.localPosition.dy);
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _ink.extend(event.localPosition);
    _countCrossings(event.localPosition.dy);
    final digit = _counter.finish();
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
    _counter.finish();
    _ink.clear();
    widget.onTouchCancelled();
  }

  void _countCrossings(double y) {
    final crossings = _counter.addPoint(y);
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
