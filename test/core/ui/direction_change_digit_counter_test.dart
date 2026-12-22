import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/ui/direction_change_digit_counter.dart';

void main() {
  test('a straight line counts as one', () {
    final counter = DirectionChangeDigitCounter()..begin(const Offset(0, 0));
    counter
      ..addPoint(const Offset(24, 0))
      ..addPoint(const Offset(48, 0));
    expect(counter.finish(), 1);
  });

  test('each deliberate turn increments the digit', () {
    final counter = DirectionChangeDigitCounter()..begin(const Offset(0, 0));
    counter
      ..addPoint(const Offset(24, 0))
      ..addPoint(const Offset(48, 0))
      ..addPoint(const Offset(48, 24))
      ..addPoint(const Offset(48, 48))
      ..addPoint(const Offset(24, 48));
    expect(counter.finish(), 3);
  });

  test('a tap with no movement counts as zero', () {
    final counter = DirectionChangeDigitCounter()..begin(const Offset(12, 12));
    expect(counter.finish(), 0);
  });

  test('more than nine segments is rejected', () {
    final counter = DirectionChangeDigitCounter()..begin(const Offset(0, 0));
    var point = const Offset(24, 0);
    counter
      ..addPoint(point)
      ..addPoint(const Offset(48, 0));
    const turns = [
      Offset(0, 48),
      Offset(-48, 0),
      Offset(0, -48),
      Offset(48, 0),
    ];
    for (var turn = 0; turn < 10; turn++) {
      point += turns[turn % turns.length];
      counter.addPoint(point);
    }
    expect(counter.finish(), isNull);
  });
}
