import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/gesture/swipe_detector.dart';

void main() {
  late SwipeDetector detector;

  setUp(() {
    detector = SwipeDetector(
      const SwipeConfig(
        minSwipeDistance: 100,
        longSwipeDistance: 400,
        maxTapMovement: 10,
        maxDoubleTapDistance: 50,
      ),
    );
  });

  Gesture? drag(Offset from, Offset to, {int start = 0, int duration = 200}) {
    detector.onDown(from, start);
    return detector.onUp(to, start + duration);
  }

  Gesture? tap(Offset at, {required int start}) =>
      drag(at, at, start: start, duration: 80);

  test('left to right is swipe right', () {
    expect(
      drag(const Offset(100, 500), const Offset(300, 520)),
      Gesture.swipeRight,
    );
  });

  test('right to left is swipe left', () {
    expect(
      drag(const Offset(500, 500), const Offset(300, 480)),
      Gesture.swipeLeft,
    );
  });

  test('top to bottom is swipe down', () {
    expect(
      drag(const Offset(200, 100), const Offset(210, 300)),
      Gesture.swipeDown,
    );
  });

  test('short drag is ignored', () {
    expect(drag(const Offset(100, 500), const Offset(180, 500)), isNull);
  });

  test('mostly vertical drag is ignored', () {
    expect(drag(const Offset(100, 100), const Offset(250, 400)), isNull);
  });

  test('moderately diagonal swipe still counts', () {
    expect(
      drag(const Offset(100, 100), const Offset(250, 195)),
      Gesture.swipeRight,
    );
  });

  test('slow short drag is ignored', () {
    expect(
      drag(const Offset(100, 500), const Offset(300, 500), duration: 3000),
      isNull,
    );
  });

  test('slow but long drag counts', () {
    expect(
      drag(const Offset(600, 500), const Offset(100, 500), duration: 3000),
      Gesture.swipeLeft,
    );
  });

  test('two quick taps are a double tap', () {
    expect(
      drag(const Offset(200, 200), const Offset(202, 201), duration: 80),
      isNull,
    );
    expect(tap(const Offset(205, 210), start: 250), Gesture.doubleTap);
  });

  test('two taps far apart in time are not a double tap', () {
    expect(tap(const Offset(200, 200), start: 0), isNull);
    expect(tap(const Offset(200, 200), start: 1000), isNull);
  });

  test('two taps far apart in space are not a double tap', () {
    expect(tap(const Offset(100, 100), start: 0), isNull);
    expect(tap(const Offset(400, 600), start: 200), isNull);
  });

  test('a swipe between taps resets double tap', () {
    expect(tap(const Offset(200, 200), start: 0), isNull);
    expect(
      drag(
        const Offset(100, 200),
        const Offset(400, 200),
        start: 150,
        duration: 100,
      ),
      Gesture.swipeRight,
    );
    expect(tap(const Offset(200, 200), start: 300), isNull);
  });

  test('multi finger touch is never a gesture', () {
    detector.onDown(const Offset(100, 500), 0);
    detector.onExtraPointer();
    expect(detector.onUp(const Offset(400, 500), 200), isNull);
  });

  test('cancelled touch is not a gesture', () {
    detector.onDown(const Offset(100, 500), 0);
    detector.onCancel();
    expect(detector.onUp(const Offset(400, 500), 200), isNull);
  });
}
