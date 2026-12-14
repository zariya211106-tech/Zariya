import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/di/app_container.dart';
import '../../core/ui/drawing_pad.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

enum EntryMode { drawing, review }

/// Shared behaviour of the Amount and PIN screens:
///
///  DRAWING: the user draws digits anywhere on screen, one at a time. Swipes are off (a
///           horizontal stroke is part of a digit, not a swipe). Each digit is sent to the
///           [DigitRecognizer] and the result is spoken.
///  REVIEW:  reached when input is complete, or after a pause in drawing. Drawing is off;
///           "Swipe right to confirm or left to re-enter".
abstract class DrawingScreenState<T extends ZariyaScreen> extends ZariyaScreenState<T> {
  /// Pause in drawing before asking to confirm.
  static const idleBeforeReview = Duration(seconds: 4);

  late EntryMode _mode;
  EntryMode get mode => _mode;

  late final DigitRecognizer _recognizer;
  Timer? _idleReview;

  /// Recognition is asynchronous, so digits are handled strictly one after the other.
  Future<void> _recognition = Future.value();

  /// Changes whenever the input is cleared; results for older drawings are then ignored.
  int _session = 0;

  /// Counts touches, so a late result never starts the idle timer while the user is drawing.
  int _touches = 0;

  DigitField get field;
  String get title;
  IconData get bottomIcon;
  bool get showInk;

  /// Move to REVIEW automatically after the user stops drawing (amount), or only when complete
  /// (PIN).
  bool get reviewWhenIdle;

  /// Called with each recognised digit; update the value and speak it.
  void onDigit(int digit);
  bool get hasInput;
  bool get isComplete;

  /// Large on-screen readout (never the PIN digits themselves).
  String get readout;
  void clearInput();
  String clearedPrompt();
  String reviewPrompt();

  /// Swipe right in REVIEW mode.
  bool confirm();

  @override
  bool get swipesEnabled => _mode == EntryMode.review;

  @override
  ScreenAction? get leftAction => swipesEnabled ? _reenter : null;

  @override
  ScreenAction? get rightAction => swipesEnabled ? confirm : null;

  @override
  void initState() {
    super.initState();
    _recognizer = services.digitRecognizerFactory(field);
    _mode = isComplete || (reviewWhenIdle && hasInput) ? EntryMode.review : EntryMode.drawing;
  }

  @override
  void onLeave() {
    _idleReview?.cancel();
    _session++;
  }

  @override
  void dispose() {
    _idleReview?.cancel();
    _session++;
    unawaited(_recognition.whenComplete(_recognizer.close));
    super.dispose();
  }

  void _onDigitDrawn(ui.Image image) {
    final session = _session;
    final touches = _touches;
    _recognition = _recognition.then((_) async {
      int? digit;
      try {
        if (session == _session) digit = await _recognizer.recognize(image);
      } catch (e) {
        debugPrint('Digit recogniser failed: $e'); // treated as "not recognised"
      } finally {
        image.dispose();
      }
      if (mounted && session == _session && _mode == EntryMode.drawing) {
        _handleDigit(digit, stillIdle: touches == _touches);
      }
    });
  }

  void _handleDigit(int? digit, {required bool stillIdle}) {
    if (digit == null || digit < 0 || digit > 9) {
      voice.say(prompts.drawClearer());
      if (stillIdle) _startIdleTimer();
      return;
    }
    setState(() => onDigit(digit));
    if (isComplete) {
      _enterReview();
    } else if (stillIdle) {
      _startIdleTimer();
    }
  }

  void _startIdleTimer() {
    if (!reviewWhenIdle || !hasInput || _mode != EntryMode.drawing) return;
    _idleReview?.cancel();
    _idleReview = Timer(idleBeforeReview, _enterReview);
  }

  void _enterReview() {
    _idleReview?.cancel();
    setState(() => _mode = EntryMode.review);
    voice.say(reviewPrompt(), interrupt: false);
  }

  /// Swipe left in REVIEW mode: clear and draw again.
  bool _reenter() {
    _session++;
    setState(() {
      clearInput();
      _mode = EntryMode.drawing;
    });
    voice.say(clearedPrompt());
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final s = prompts.strings;
    final payee = entry.payee;
    return ZariyaBackground(
      child: Column(
        children: [
          TopBar(title),
          if (payee != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: ShapeBox(
                style: ShapeStyle.glass,
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Text(
                      s.payingLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        letterSpacing: 1.04,
                        color: ZariyaColors.textMuted,
                      ),
                    ),
                    Text(
                      payee.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          readout,
                          style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Spacer(),
                      ShapeBox(
                        style: ShapeStyle.hintChip,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        child: Text(
                          _mode == EntryMode.drawing ? s.hintDraw : s.hintReview,
                          style: const TextStyle(fontSize: 15, color: ZariyaColors.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 16),
                      BottomIcon(bottomIcon),
                    ],
                  ),
                ),
                DrawingPad(
                  enabled: _mode == EntryMode.drawing,
                  showInk: showInk,
                  onTouchStarted: () {
                    _touches++;
                    _idleReview?.cancel();
                  },
                  // A tap (e.g. the double tap that repeats the instructions) must not cancel
                  // the move to REVIEW for good, or there would be no way to confirm.
                  onTouchWithoutInk: _startIdleTimer,
                  onDigitDrawn: _onDigitDrawn,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
