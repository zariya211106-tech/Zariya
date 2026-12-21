import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/ui/direction_digit_counter.dart';

void main() {
  int? digit(List<Offset> points) {
    final counter = DirectionDigitCounter(Offset.zero);
    for (final point in points) {
      counter.addPoint(point);
    }
    return counter.finish();
  }

  test('dots tolerate jitter and ambiguous short marks are rejected', () {
    expect(digit([]), 0);
    expect(digit([const Offset(2, -4), Offset.zero]), 0);
    expect(digit([const Offset(14, 0), Offset.zero]), isNull);
  });

  test('count straight segments, right angles and reversals', () {
    expect(digit([for (var i = 1; i < 81; i++) Offset(i.toDouble(), i.isOdd ? 1 : -1)]), 1);
    expect(digit([const Offset(40, 40), const Offset(80, 0)]), 2);
    for (var n = 1; n <= 10; n++) {
      expect(digit([for (var i = 0; i < n; i++) Offset(i.isEven ? 50 : 0, 0)]),
          n <= 9 ? n : isNull);
    }
  });
}
