import 'dart:async';

import 'package:vibration/vibration.dart';

/// Tactile confirmation so users know a gesture was (or was not) understood.
class Haptics {
  const Haptics();

  /// One short pulse: gesture accepted.
  void confirm() => _vibrate(const [0, 35]);

  /// A stronger, longer pulse for each touch and line crossing in digit input.
  void digitInput() => _vibrate(const [0, 105], intensities: const [0, 255]);

  /// Two short pulses: gesture not available here.
  void reject() => _vibrate(const [0, 30, 90, 30]);

  void _vibrate(List<int> pattern, {List<int> intensities = const []}) =>
      unawaited(Vibration.vibrate(pattern: pattern, intensities: intensities).catchError((Object _) {}));
}
