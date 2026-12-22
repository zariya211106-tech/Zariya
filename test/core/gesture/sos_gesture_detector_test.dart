import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/gesture/sos_gesture_detector.dart';

void main() {
  late int sos;
  late int longHolds;
  late SosGestureDetector detector;
  late FakeAsync time;
  var pointer = 0;

  int now() => time.elapsed.inMilliseconds;

  void tap({Offset at = const Offset(100, 100)}) {
    final p = ++pointer;
    detector.onDown(p, at, now());
    time.elapse(const Duration(milliseconds: 80));
    detector.onUp(p, at, now());
    time.elapse(const Duration(milliseconds: 150));
  }

  /// Holds one finger down for [ms], then lifts it.
  void hold(int ms, {Offset drift = Offset.zero}) {
    final p = ++pointer;
    const at = Offset(100, 100);
    detector.onDown(p, at, now());
    time.elapse(const Duration(milliseconds: 100));
    detector.onMove(p, at + drift);
    time.elapse(Duration(milliseconds: ms - 100));
    detector.onUp(p, at + drift, now());
  }

  void run(void Function() body) => fakeAsync((async) {
    time = async;
    sos = 0;
    longHolds = 0;
    detector = SosGestureDetector(onSos: () => sos++, onLongHold: () => longHolds++);
    body();
    async.flushTimers();
  });

  test('three quick taps, then a hold, is SOS', () {
    run(() {
      tap();
      tap();
      tap();
      hold(1600);
      expect(sos, 1);
      expect(longHolds, 0);
    });
  });

  test('fires while the finger is still down', () {
    run(() {
      tap();
      tap();
      tap();
      detector.onDown(99, const Offset(100, 100), now());
      time.elapse(const Duration(milliseconds: 1400));
      expect(sos, 0);
      time.elapse(const Duration(milliseconds: 200));
      expect(sos, 1);
    });
  });

  test('a short final press, or too few taps, is not SOS', () {
    run(() {
      tap();
      tap();
      tap();
      hold(1000);
      tap();
      tap();
      hold(1600);
      expect(sos, 0);
    });
  });

  test('a long pause between taps starts again', () {
    run(() {
      tap();
      tap();
      time.elapse(const Duration(milliseconds: 800));
      tap();
      hold(1600);
      expect(sos, 0);
    });
  });

  test('a held finger that slides is not SOS', () {
    run(() {
      tap();
      tap();
      tap();
      hold(1600, drift: const Offset(0, 80));
      expect(sos, 0);
    });
  });

  test('a natural wobble while holding still counts', () {
    run(() {
      tap();
      tap();
      tap();
      hold(1600, drift: const Offset(12, 20));
      expect(sos, 1);
    });
  });

  test('a touch with several fingers never counts', () {
    run(() {
      tap();
      tap();
      tap();
      detector.onDown(50, const Offset(100, 100), now());
      detector.onDown(51, const Offset(200, 100), now());
      time.elapse(const Duration(seconds: 3));
      detector.onUp(50, const Offset(100, 100), now());
      detector.onUp(51, const Offset(200, 100), now());
      expect(sos, 0);
      expect(longHolds, 0);
    });
  });

  test('a long hold without taps is reported separately', () {
    run(() {
      hold(1600);
      expect(longHolds, 0);
      hold(2100);
      expect(longHolds, 1);
      expect(sos, 0);
    });
  });
}
