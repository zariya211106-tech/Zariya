import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Surface for drawing digits with a finger (thick, bright ink).
///
/// One digit may use several strokes (e.g. "4", "7"): the digit is finished when the user lifts
/// their finger and does not start a new stroke within [digitPause]. The finished digit is
/// rendered as black-on-white, cropped with padding, and handed to [onDigitDrawn]; the screen
/// passes it to the ML team's DigitRecognizer. The ink is then cleared.
class DrawingPad extends StatefulWidget {
  const DrawingPad({
    super.key,
    required this.enabled,
    required this.showInk,
    required this.onTouchStarted,
    required this.onTouchWithoutInk,
    required this.onDigitDrawn,
  });

  static const digitPause = Duration(milliseconds: 700);

  /// When false, touches are ignored and any unfinished ink is dropped.
  final bool enabled;

  /// Whether ink is painted on screen. (Digits are captured either way.)
  final bool showInk;

  final VoidCallback onTouchStarted;

  /// The touch was only a tap, so no digit will follow from it.
  final VoidCallback onTouchWithoutInk;

  /// The receiver owns the image and must dispose it.
  final ValueChanged<ui.Image> onDigitDrawn;

  @override
  State<DrawingPad> createState() => _DrawingPadState();
}

class _DrawingPadState extends State<DrawingPad> {
  static const _strokeWidth = 18.0;
  static const _minStrokeLength = 12.0;

  final _ink = _Ink();
  int? _pointer;
  Timer? _finishDigit;

  @override
  void didUpdateWidget(DrawingPad old) {
    super.didUpdateWidget(old);
    if (old.enabled && !widget.enabled) {
      _finishDigit?.cancel();
      _pointer = null;
      _ink.clear();
    }
  }

  @override
  void dispose() {
    _finishDigit?.cancel();
    _ink.dispose();
    super.dispose();
  }

  void _onDown(PointerDownEvent event) {
    if (!widget.enabled || _pointer != null) return; // only the first finger draws
    _finishDigit?.cancel();
    _pointer = event.pointer;
    _ink.begin(event.localPosition);
    widget.onTouchStarted();
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _pointer) _ink.extend(event.localPosition);
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _ink.extend(event.localPosition);
    // A tap (tiny stroke) is not ink: it is left for double-tap detection.
    _endStroke(keep: _ink.currentLength >= _minStrokeLength);
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer == _pointer) _endStroke(keep: false);
  }

  void _endStroke({required bool keep}) {
    _pointer = null;
    _ink.end(keep: keep);
    if (_ink.strokes.isEmpty) {
      widget.onTouchWithoutInk();
    } else {
      _finishDigit = Timer(DrawingPad.digitPause, _emitDigit);
    }
  }

  void _emitDigit() {
    final image = _renderDigit();
    _ink.clear();
    widget.onDigitDrawn(image);
  }

  /// Black ink on white, cropped around the digit with padding (what digit classifiers expect).
  ui.Image _renderDigit() {
    final scale = MediaQuery.devicePixelRatioOf(context);
    final path = Path();
    for (final stroke in _ink.strokes) {
      path.addPath(stroke, Offset.zero);
    }
    final bounds = path.getBounds().inflate(_strokeWidth + 16);
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(scale)
      ..translate(-bounds.left, -bounds.top)
      ..drawRect(bounds.inflate(1), Paint()..color = const Color(0xFFFFFFFF))
      ..drawPath(path, _inkPaint()..color = const Color(0xFF000000));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (bounds.width * scale).floor(),
      (bounds.height * scale).floor(),
    );
    picture.dispose();
    return image;
  }

  static Paint _inkPaint() => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onUp,
    onPointerCancel: _onCancel,
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: widget.showInk ? _InkPainter(_ink) : null),
    ),
  );
}

class _Ink extends ChangeNotifier {
  final List<Path> strokes = [];
  Path? current;
  double currentLength = 0;
  Offset _last = Offset.zero;

  void begin(Offset p) {
    current = Path()..moveTo(p.dx, p.dy);
    currentLength = 0;
    _last = p;
    notifyListeners();
  }

  void extend(Offset p) {
    current?.lineTo(p.dx, p.dy);
    currentLength += (p - _last).distance;
    _last = p;
    notifyListeners();
  }

  void end({required bool keep}) {
    final stroke = current;
    current = null;
    if (keep && stroke != null) strokes.add(stroke);
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    current = null;
    notifyListeners();
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink) : super(repaint: ink);

  final _Ink ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = _DrawingPadState._inkPaint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF67E8F9), Color(0xFFC084FC)],
      ).createShader(Offset.zero & size);
    for (final stroke in ink.strokes) {
      canvas.drawPath(stroke, paint);
    }
    final current = ink.current;
    if (current != null) canvas.drawPath(current, paint);
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}
