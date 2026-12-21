import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/di/app_container.dart';
import '../../core/gesture/swipe_detector.dart';
import '../../core/ui/braille_pad.dart';
import '../../core/ui/drawing_pad.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

enum EntryMode { drawing, review }

/// Shared behaviour of the Amount and PIN screens:
///
///  DRAWING: digits are entered one at a time, by the app's [DigitInputMethod]:
///           - direction changes: a dot is zero, otherwise count straight segments;
///           - braille: one press of up to four fingers spells a digit (see [BraillePad]);
///           - line crossing: one touch is one digit. Each crossing of an invisible horizontal
///             line increments the digit; a touch with no crossings is zero.
///  REVIEW:  reached when input is complete, or after a pause in drawing. Drawing is off;
///           "Swipe right to confirm or left to re-enter".
abstract class DrawingScreenState<T extends ZariyaScreen> extends ZariyaScreenState<T> {
  /// Pause in drawing before asking to confirm.
  static const idleBeforeReview = Duration(seconds: 4);

  late EntryMode _mode;
  EntryMode get mode => _mode;

  Timer? _idleReview;
  Timer? _pendingTap;

  /// Quick one-finger touches, held back briefly: two of them may turn out to be a double tap.
  final _pendingTaps = <int?>[];

  /// Change this single value while experimenting with the invisible thresholds.
  static int crossingLineCount = 7;

  String get title;
  IconData get bottomIcon;
  bool get showInk;

  bool get directionChanges => services.digitInput == DigitInputMethod.directionChanges;

  bool get braille => services.digitInput == DigitInputMethod.braille;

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
  bool onGesture(Gesture gesture) {
    if (gesture == Gesture.doubleTap) {
      _pendingTap?.cancel();
      _pendingTap = null;
      _pendingTaps.clear();
      _startIdleTimer();
    }
    return super.onGesture(gesture);
  }

  @override
  ScreenAction? get leftAction => swipesEnabled ? _reenter : null;

  @override
  ScreenAction? get rightAction => swipesEnabled ? confirm : null;

  @override
  void initState() {
    super.initState();
    _mode = isComplete || (reviewWhenIdle && hasInput) ? EntryMode.review : EntryMode.drawing;
  }

  @override
  void onResume() {
    super.onResume();
    if (_pendingTaps.isNotEmpty) {
      _pendingTap = Timer(const Duration(milliseconds: 400), _flushPendingTaps);
    } else {
      _startIdleTimer();
    }
  }

  @override
  void onPause() {
    _pendingTap?.cancel();
    _pendingTap = null;
    _idleReview?.cancel();
    super.onPause();
  }

  @override
  void onLeave() {
    _idleReview?.cancel();
    _pendingTap?.cancel();
    _pendingTaps.clear();
  }

  @override
  void dispose() {
    _idleReview?.cancel();
    _pendingTap?.cancel();
    super.dispose();
  }

  void _onTouchStarted() {
    _pendingTap?.cancel();
    _pendingTap = null;
    _idleReview?.cancel();
  }

  void _onDigitDrawn(int? digit, bool wasTap) {
    if (wasTap) {
      _pendingTaps.add(digit);
      _pendingTap = Timer(const Duration(milliseconds: 400), _flushPendingTaps);
      return;
    }
    _flushPendingTaps();
    _handleDigit(digit);
  }

  void _onTouchCancelled() {
    _flushPendingTaps();
    _startIdleTimer(); // the touch that stopped it was dropped
  }

  void _flushPendingTaps() {
    _pendingTap?.cancel();
    _pendingTap = null;
    final taps = List.of(_pendingTaps);
    _pendingTaps.clear();
    for (final digit in taps) {
      if (!mounted || _mode != EntryMode.drawing) break;
      _handleDigit(digit);
    }
  }

  void _handleDigit(int? digit) {
    if (!mounted || _mode != EntryMode.drawing) return;
    if (digit == null || digit < 0 || digit > 9) {
      voice.say(braille ? prompts.notBrailleDigit() : prompts.drawClearer());
      _startIdleTimer();
      return;
    }
    setState(() => onDigit(digit));
    if (isComplete) {
      _enterReview();
    } else {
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
    _pendingTap?.cancel();
    _pendingTap = null;
    _pendingTaps.clear();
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
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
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
                child: ExcludeSemantics(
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
                          _mode == EntryMode.review
                              ? s.hintReview
                              : switch (services.digitInput) {
                                  DigitInputMethod.directionChanges => s.hintDirections,
                                  DigitInputMethod.braille => s.hintBraille,
                                  DigitInputMethod.lineCrossing => s.hintDraw,
                                },
                          style: const TextStyle(fontSize: 15, color: ZariyaColors.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 16),
                      BottomIcon(bottomIcon),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (braille)
            BraillePad(
              enabled: _mode == EntryMode.drawing,
              showTouches: showInk,
              onTouchStarted: _onTouchStarted,
              onTouchCancelled: _onTouchCancelled,
              onFingerDown: services.haptics.digitInput,
              onDigitEntered: _onDigitDrawn,
            )
          else
            DrawingPad(
              enabled: _mode == EntryMode.drawing,
              showInk: showInk,
              countDirections: directionChanges,
              lineCount: crossingLineCount,
              onTouchStarted: () {
                services.haptics.digitInput();
                _onTouchStarted();
              },
              onTouchCancelled: _onTouchCancelled,
              onLineCrossed: services.haptics.digitInput,
              onDigitDrawn: _onDigitDrawn,
            ),
        ],
      ),
    );
  }
}
