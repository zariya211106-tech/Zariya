import 'dart:ui';

/// A straight stroke is one. Each deliberate change in heading adds one.
class DirectionDigitCounter {
  DirectionDigitCounter(this._anchor);

  // Logical pixels. The gap between a dot and a line rejects ambiguous marks.
  static const dotRadius = 10.0;
  static const segmentLength = 18.0;
  static const _cosTurn = 0.5; // 60 degrees

  Offset _anchor;
  Offset? _heading;
  int _segments = 0;
  bool _insideDot = true;

  /// Returns true when a segment is accepted, for tactile feedback.
  bool addPoint(Offset point) {
    final travel = point - _anchor;
    final length = travel.distance;
    if (length > dotRadius) _insideDot = false;
    if (length < segmentLength || _segments > 9) return false;

    final heading = travel / length;
    _anchor = point;
    final previous = _heading;
    if (previous != null &&
        previous.dx * heading.dx + previous.dy * heading.dy > _cosTurn) {
      return false;
    }
    _heading = heading;
    _segments++;
    return _segments <= 9;
  }

  int? finish() {
    if (_insideDot) return 0;
    return _segments >= 1 && _segments <= 9 ? _segments : null;
  }
}
