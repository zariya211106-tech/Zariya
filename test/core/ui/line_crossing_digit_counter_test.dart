import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/ui/line_crossing_digit_counter.dart';

void main() {
  // 7 lines on a 800-high pad: lines at y = 100, 200, ... 700.
  LineCrossingDigitCounter start(double y) =>
      LineCrossingDigitCounter(lineCount: 7)..begin(y: y, height: 800);

  test('a touch that crosses no line is 0', () {
    final counter = start(150)
      ..addPoint(160)
      ..addPoint(190);
    expect(counter.finish(), 0);
  });

  test('each line crossed adds one, in either direction', () {
    final counter = start(50);
    expect(counter.addPoint(250), 2);
    expect(counter.addPoint(150), 1);
    expect(counter.finish(), 3);
  });

  test('resting exactly on a line is not a crossing', () {
    final counter = start(150)
      ..addPoint(200)
      ..addPoint(150);
    expect(counter.finish(), 0);
  });

  test('more than 9 crossings is not a digit', () {
    final counter = start(50)
      ..addPoint(750)
      ..addPoint(50);
    expect(counter.finish(), isNull);
  });

  test('a new touch starts from 0', () {
    final counter = start(50)..addPoint(450);
    expect(counter.finish(), 4);
    counter.begin(y: 50, height: 800);
    expect(counter.finish(), 0);
  });
}
