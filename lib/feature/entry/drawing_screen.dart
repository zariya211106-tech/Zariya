import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/gesture/swipe_detector.dart';
import '../../core/ui/drawing_pad.dart';
import '../../core/ui/digit_input_method.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

enum EntryMode { drawing, review }

/// Shared behaviour of the Amount and PIN screens:
///
///  DRAWING: one touch is one digit. Each side-to-side crossing of an invisible horizontal line
///           increments the digit; a touch with no crossings is zero.
///  REVIEW:  reached when input is complete, or after a pause in drawing. Drawing is off;
///           "Swipe right to confirm or left to re-enter".
abstract class DrawingScreenState<T extends ZariyaScreen>
    extends ZariyaScreenState<T> {
  /// Pause in drawing before asking to confirm.
  static const idleBeforeReview = Duration(seconds: 4);

  late EntryMode _mode;
  EntryMode get mode => _mode;

  Timer? _idleReview;
  Timer? _pendingTap;
  int _pendingTapCount = 0;

  /// Change this single value while experimenting with the invisible thresholds.
  static int crossingLineCount = 7;

  String get title;
  IconData get bottomIcon;
  bool get showInk;
  bool get _usingDirectionChanges =>
      services.digitInputMethod == DigitInputMethod.directionChanges;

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
    if (gesture == Gesture.swipeDown) {
      if (_mode != EntryMode.drawing) return false;
      services.digitInputMethod = _usingDirectionChanges
          ? DigitInputMethod.lineCrossings
          : DigitInputMethod.directionChanges;
      setState(() {});
      voice.say(prompts.lineInputModeChanged(_usingDirectionChanges));
      return true;
    }
    if (gesture == Gesture.doubleTap) {
      _pendingTap?.cancel();
      _pendingTap = null;
      _pendingTapCount = 0;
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
    _mode = isComplete || (reviewWhenIdle && hasInput)
        ? EntryMode.review
        : EntryMode.drawing;
  }

  @override
  void onResume() {
    super.onResume();
    if (_pendingTapCount > 0) {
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
    _pendingTapCount = 0;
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
      _pendingTapCount++;
      _pendingTap = Timer(const Duration(milliseconds: 400), _flushPendingTaps);
      return;
    }
    _flushPendingTaps();
    _handleDigit(digit);
  }

  void _onTouchCancelled() => _flushPendingTaps();

  void _flushPendingTaps() {
    _pendingTap?.cancel();
    _pendingTap = null;
    final tapCount = _pendingTapCount;
    _pendingTapCount = 0;
    for (
      var i = 0;
      i < tapCount && mounted && _mode == EntryMode.drawing;
      i++
    ) {
      _handleDigit(0);
    }
  }

  void _handleDigit(int? digit) {
    if (!mounted || _mode != EntryMode.drawing) return;
    if (digit == null || digit < 0 || digit > 9) {
      voice.say(prompts.drawClearer());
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
    _pendingTapCount = 0;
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
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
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
                          style: const TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      ShapeBox(
                        style: ShapeStyle.hintChip,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Text(
                          _mode == EntryMode.drawing
                              ? (_usingDirectionChanges
                                    ? s.hintDirectionInput
                                    : s.hintDraw)
                              : s.hintReview,
                          style: const TextStyle(
                            fontSize: 15,
                            color: ZariyaColors.textSecondary,
                          ),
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
          DrawingPad(
            enabled: _mode == EntryMode.drawing,
            showInk: showInk,
            lineCount: crossingLineCount,
            inputMethod: services.digitInputMethod,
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
