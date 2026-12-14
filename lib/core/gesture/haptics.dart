import 'dart:async';

import 'package:vibration/vibration.dart';

/// Tactile confirmation so users know a gesture was (or was not) understood.
class Haptics {
  const Haptics();

  /// One short pulse: gesture accepted.
  void confirm() => _vibrate(const [0, 35]);

  /// Two short pulses: gesture not available here.
  void reject() => _vibrate(const [0, 30, 90, 30]);

  void _vibrate(List<int> pattern) =>
      unawaited(Vibration.vibrate(pattern: pattern).catchError((Object _) {}));
}
