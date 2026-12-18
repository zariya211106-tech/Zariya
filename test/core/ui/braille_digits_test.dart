import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/ui/braille_digits.dart';

void main() {
  group('brailleDigit', () {
    test('every digit 0-9 has its own dots, and reads back', () {
      expect(brailleDigitDots.keys.toSet(), {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      for (final MapEntry(key: digit, value: dots) in brailleDigitDots.entries) {
        expect(brailleDigit(dots), digit, reason: 'dots $dots');
      }
    });

    test('the standard braille patterns', () {
      expect(brailleDigit({1}), 1);
      expect(brailleDigit({1, 2}), 2);
      expect(brailleDigit({1, 4}), 3);
      expect(brailleDigit({1, 4, 5}), 4);
      expect(brailleDigit({1, 5}), 5);
      expect(brailleDigit({1, 2, 4}), 6);
      expect(brailleDigit({1, 2, 4, 5}), 7);
      expect(brailleDigit({1, 2, 5}), 8);
      expect(brailleDigit({2, 4}), 9);
      expect(brailleDigit({2, 4, 5}), 0);
    });

    test('other patterns are not digits', () {
      expect(brailleDigit({}), isNull);
      expect(brailleDigit({2}), isNull);
      expect(brailleDigit({4}), isNull);
      expect(brailleDigit({5}), isNull);
      expect(brailleDigit({4, 5}), isNull);
      expect(brailleDigit({2, 5}), isNull);
      expect(brailleDigit({2, 4, 5, 6}), isNull);
    });
  });

  group('brailleDots', () {
    const pad = Size(400, 800);

    test('one finger uses its quarter of the screen', () {
      expect(brailleDots([const Offset(100, 200)], pad), {1});
      expect(brailleDots([const Offset(100, 600)], pad), {2});
      expect(brailleDots([const Offset(300, 200)], pad), {4});
      expect(brailleDots([const Offset(300, 600)], pad), {5});
    });

    test('fingers side by side are one row; the screen half says which', () {
      expect(brailleDots([const Offset(120, 300), const Offset(280, 340)], pad), {1, 4});
      expect(brailleDots([const Offset(120, 500), const Offset(280, 470)], pad), {2, 5});
    });

    test('fingers one above the other are one column; the screen half says which', () {
      expect(brailleDots([const Offset(100, 300), const Offset(130, 500)], pad), {1, 2});
      expect(brailleDots([const Offset(300, 300), const Offset(280, 500)], pad), {4, 5});
    });

    test('a column is read from the fingers, even if both land in the top half', () {
      expect(brailleDots([const Offset(100, 100), const Offset(110, 350)], pad), {1, 2});
    });

    test('diagonals', () {
      expect(brailleDots([const Offset(120, 300), const Offset(280, 500)], pad), {1, 5});
      expect(brailleDots([const Offset(120, 500), const Offset(280, 300)], pad), {2, 4});
    });

    test('three and four fingers', () {
      // Digit 4: top left, top right, bottom right.
      expect(
        brailleDots([const Offset(110, 280), const Offset(290, 300), const Offset(300, 520)], pad),
        {1, 4, 5},
      );
      // Digit 7: all four, a little untidy.
      expect(
        brailleDots([
          const Offset(100, 290),
          const Offset(115, 510),
          const Offset(285, 270),
          const Offset(300, 490),
        ], pad),
        {1, 2, 4, 5},
      );
    });

    test('two fingers on almost the same spot are one dot', () {
      expect(brailleDots([const Offset(100, 200), const Offset(110, 210)], pad), {1});
    });

    test('no fingers, no dots', () {
      expect(brailleDots(const [], pad), isEmpty);
    });
  });
}
