import 'dart:async';
import 'dart:ui';

/// Thresholds for [SosGestureDetector]. Distances are logical pixels.
class SosGestureConfig {
  const SosGestureConfig({
    this.tapsBeforeHold = 3,
    this.maxTapDurationMs = 300,
    this.maxTapGapMs = 500,
    this.maxTapMovement = 24,
    this.maxHoldMovement = 40,
    this.sosHold = const Duration(milliseconds: 1500),
    this.longHold = const Duration(seconds: 2),
  });

  /// Quick taps needed before the held touch. More taps also count.
  final int tapsBeforeHold;
  final int maxTapDurationMs;

  /// Longest pause between one tap lifting and the next touch landing.
  final int maxTapGapMs;
  final double maxTapMovement;

  /// A held finger may drift this far and still count as still.
  final double maxHoldMovement;

  /// How long the touch after the taps must be held for SOS.
  final Duration sosHold;

  /// How long a lone touch (no taps before it) must be held for [SosGestureDetector.onLongHold].
  final Duration longHold;
}

/// Recognises the hidden SOS gesture: three quick taps with one finger, then a fourth touch held
/// still ([SosGestureConfig.sosHold]). To someone watching it looks like ordinary tapping.
///
/// Also reports a plain long hold (one finger held still with no taps before it), which the home
/// screen uses to choose the SOS contact.
///
/// It only observes touches; the caller decides what the touch does once a gesture fires.
/// Touches with more than one finger never count.
class SosGestureDetector {
  SosGestureDetector({
    required this.onSos,
    required this.onLongHold,
    this.config = const SosGestureConfig(),
  });

  final VoidCallback onSos;
  final VoidCallback onLongHold;
  final SosGestureConfig config;

  final Set<int> _pointers = {};

  /// Quick taps in a row so far.
  int _taps = 0;
  int? _lastTapUpMs;

  Offset _downAt = Offset.zero;
  int _downMs = 0;

  /// This touch can no longer be a tap or a hold: it moved, or a second finger landed.
  bool _spoiled = false;

  /// A hold already fired for this touch.
  bool _fired = false;
  Timer? _hold;

  void onDown(int pointer, Offset position, int timeMs) {
    _pointers.add(pointer);
    if (_pointers.length > 1) {
      _spoil();
      return;
    }
    final lastUp = _lastTapUpMs;
    if (lastUp == null || timeMs - lastUp > config.maxTapGapMs) _taps = 0;
    _downAt = position;
    _downMs = timeMs;
    _spoiled = false;
    _fired = false;
    final sos = _taps >= config.tapsBeforeHold;
    _hold = Timer(sos ? config.sosHold : config.longHold, () {
      _hold = null;
      if (_spoiled) return;
      _fired = true;
      _taps = 0;
      _lastTapUpMs = null;
      sos ? onSos() : onLongHold();
    });
  }

  void onMove(int pointer, Offset position) {
    if (!_pointers.contains(pointer) || _spoiled) return;
    // A held finger drifts a little; taps are checked more strictly when they lift.
    if ((position - _downAt).distance > config.maxHoldMovement) _spoil();
  }

  void onUp(int pointer, Offset position, int timeMs) {
    if (!_pointers.remove(pointer)) return;
    if (_pointers.isNotEmpty) return; // the multi-finger touch isn't over
    _hold?.cancel();
    _hold = null;
    final isTap =
        !_spoiled &&
        !_fired &&
        timeMs - _downMs <= config.maxTapDurationMs &&
        (position - _downAt).distance <= config.maxTapMovement;
    if (isTap) {
      _taps++;
      _lastTapUpMs = timeMs;
    } else {
      _taps = 0;
      _lastTapUpMs = null;
    }
  }

  void onCancel(int pointer) {
    _pointers.remove(pointer);
    _spoil();
  }

  void _spoil() {
    _hold?.cancel();
    _hold = null;
    _spoiled = true;
    _taps = 0;
    _lastTapUpMs = null;
  }

  void dispose() => _hold?.cancel();
}
