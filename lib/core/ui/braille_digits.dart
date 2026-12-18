import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Braille digits use only the top four dots of the cell (they are the letters a to j):
///
///     1 ● ● 4
///     2 ● ● 5
///
/// So a digit is one press of up to four fingers on a 2 × 2 grid.
const brailleDigitDots = <int, Set<int>>{
  1: {1},
  2: {1, 2},
  3: {1, 4},
  4: {1, 4, 5},
  5: {1, 5},
  6: {1, 2, 4},
  7: {1, 2, 4, 5},
  8: {1, 2, 5},
  9: {2, 4},
  0: {2, 4, 5},
};

/// The digit these dots spell, or null if they are not a braille digit.
int? brailleDigit(Set<int> dots) {
  for (final MapEntry(key: digit, value: pattern) in brailleDigitDots.entries) {
    if (setEquals(pattern, dots)) return digit;
  }
  return null;
}

/// Works out which dots a press of [touches] (where each finger landed) meant, on a pad of
/// [size].
///
/// A blind user can't see the screen's middle, so fingers that clearly sit apart are read
/// relative to each other: two fingers one above the other on the left are dots 1 and 2, even
/// if both landed in the top half. Only when all fingers are in one column (or one row) does the
/// screen half decide which column (or row) that is. A single finger uses its quarter of the
/// screen.
Set<int> brailleDots(List<Offset> touches, Size size, {double minSeparation = 40}) {
  if (touches.isEmpty) return const {};
  final xs = touches.map((t) => t.dx);
  final ys = touches.map((t) => t.dy);
  final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
  final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
  final spreadX = maxX - minX, spreadY = maxY - minY;

  // Fingers in a row are rarely level, so a column split must be clearly wider than the
  // fingers' vertical scatter (and vice versa).
  final twoColumns = spreadX >= minSeparation && spreadX >= spreadY / 2;
  final twoRows = spreadY >= minSeparation && spreadY >= spreadX / 2;
  final meanX = xs.reduce((a, b) => a + b) / touches.length;
  final meanY = ys.reduce((a, b) => a + b) / touches.length;

  return {
    for (final t in touches)
      _dot(
        right: twoColumns ? t.dx > minX + spreadX / 2 : meanX >= size.width / 2,
        bottom: twoRows ? t.dy > minY + spreadY / 2 : meanY >= size.height / 2,
      ),
  };
}

int _dot({required bool right, required bool bottom}) => switch ((right, bottom)) {
  (false, false) => 1,
  (false, true) => 2,
  (true, false) => 4,
  (true, true) => 5,
};
