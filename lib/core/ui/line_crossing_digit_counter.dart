/// Counts side-to-side crossings of evenly spaced horizontal thresholds.
///
/// Thresholds are distributed through the drawing surface's height. They are input geometry
/// only and are never painted.
class LineCrossingDigitCounter {
  LineCrossingDigitCounter({required this.lineCount, this.maxDigit = 9})
    : assert(lineCount > 0),
      assert(maxDigit >= 0);

  final int lineCount;
  final int maxDigit;

  late double _height;
  late List<int> _lastSides;
  int _count = 0;
  bool _active = false;

  void begin({required double y, required double height}) {
    assert(height > 0);
    _height = height;
    _count = 0;
    _active = true;
    _lastSides = List<int>.generate(
      lineCount,
      (index) => _side(y, _lineY(index)),
      growable: false,
    );
  }

  /// Adds a pointer sample and returns how many thresholds were crossed since the last sample.
  int addPoint(double y) {
    if (!_active) return 0;
    var crossings = 0;
    for (var index = 0; index < lineCount; index++) {
      final side = _side(y, _lineY(index));
      if (side == 0) continue; // touching/tracing a line is not a crossing

      final lastSide = _lastSides[index];
      if (lastSide != 0 && side != lastSide) {
        crossings++;
        _count++;
      }
      _lastSides[index] = side;
    }
    return crossings;
  }

  /// Returns null when this touch crossed more than [maxDigit] lines.
  int? finish() {
    _active = false;
    return _count > maxDigit ? null : _count;
  }

  double _lineY(int index) => _height * (index + 1) / (lineCount + 1);

  static int _side(double y, double lineY) =>
      y < lineY ? -1 : (y > lineY ? 1 : 0);
}
