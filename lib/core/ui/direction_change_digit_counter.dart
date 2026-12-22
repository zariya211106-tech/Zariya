import 'dart:ui';

/// Counts a straight segment as one and each deliberate turn as another.
class DirectionChangeDigitCounter {
  DirectionChangeDigitCounter({this.maxDigit = 9}) : assert(maxDigit >= 1);

  static const _minimumSegmentLength = 24.0;
  static const _minimumTurnCosine = 0.5;

  final int maxDigit;

  Offset _anchor = Offset.zero;
  Offset _lastPoint = Offset.zero;
  Offset _lastDirection = Offset.zero;
  double _windowTravel = 0;
  int _count = 0;
  bool _active = false;

  void begin(Offset point) {
    _anchor = point;
    _lastPoint = point;
    _lastDirection = Offset.zero;
    _windowTravel = 0;
    _count = 0;
    _active = true;
  }

  bool addPoint(Offset point) {
    if (!_active) return false;
    _windowTravel += (point - _lastPoint).distance;
    _lastPoint = point;
    if (_windowTravel < _minimumSegmentLength) return false;

    final direction = point - _anchor;
    _anchor = point;
    _windowTravel = 0;
    if (direction == Offset.zero) return false;

    if (_lastDirection == Offset.zero) {
      _lastDirection = direction;
      _count = 1;
      return true;
    }

    final dot =
        _lastDirection.dx * direction.dx + _lastDirection.dy * direction.dy;
    final lengths = _lastDirection.distance * direction.distance;
    if (lengths > 0 && dot / lengths <= _minimumTurnCosine) {
      _count++;
      _lastDirection = direction;
      return true;
    }
    _lastDirection = direction;
    return false;
  }

  int? finish() {
    _active = false;
    return _count > maxDigit ? null : _count;
  }
}
