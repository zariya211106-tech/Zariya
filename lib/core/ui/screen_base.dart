import 'dart:async';

import 'package:flutter/widgets.dart';

import '../di/app_container.dart';
import '../flow/payment_flow.dart';
import '../gesture/swipe_detector.dart';
import '../security/biometric_gate.dart';
import '../voice/prompts.dart';
import '../voice/voice_guide.dart';

/// Something the user can do on a screen by swiping (and, on some screens, by tapping).
/// Returns true if the action was accepted.
typedef ScreenAction = bool Function();

abstract class ZariyaScreen extends StatefulWidget {
  const ZariyaScreen({super.key, required this.services, required this.flow});

  final AppContainer services;
  final PaymentFlow flow;
}

/// Behaviour shared by every screen. Swipe LEFT runs [leftAction], swipe RIGHT runs
/// [rightAction], double tap repeats the voice instructions. Screens only *describe* what to
/// say ([announcement]); [VoiceGuide] speaks it.
///
/// MainShell calls [resume] when the screen is showing and the app is in the foreground,
/// [pause] when either stops being true, and [leave] when the flow has moved to another screen
/// (this one may still be sliding out).
abstract class ZariyaScreenState<T extends ZariyaScreen> extends State<T> {
  AppContainer get services => widget.services;
  PaymentFlow get flow => widget.flow;
  VoiceGuide get voice => services.voiceGuide;
  Prompts get prompts => services.prompts;

  /// The flow as it was when this screen opened. Use this for what is shown, so the content
  /// doesn't change while the screen slides out.
  late final FlowState entry;

  bool _resumed = false;
  bool get isResumed => _resumed;

  /// Announcements are de-duplicated per key; change the key to announce a new state of the
  /// same screen.
  String get announcementKey => entry.screen.name;

  /// The instructions spoken when this screen appears (and on double tap).
  String announcement();

  ScreenAction? get leftAction => null;
  ScreenAction? get rightAction => null;

  /// When false, horizontal swipes are not treated as gestures (e.g. while drawing digits).
  bool get swipesEnabled => true;

  void onAnnouncementStarted() {}

  /// Called once the announcement has been heard; used by screens that auto-advance.
  void onAnnouncementFinished() {}

  @override
  void initState() {
    super.initState();
    entry = flow.current;
  }

  void resume() {
    if (_resumed) return;
    _resumed = true;
    onResume();
  }

  void pause() {
    if (!_resumed) return;
    _resumed = false;
    onPause();
  }

  void leave() {
    pause();
    onLeave();
  }

  @protected
  @mustCallSuper
  void onResume() => announce();

  @protected
  void onPause() {}

  @protected
  void onLeave() {}

  bool onGesture(Gesture gesture) {
    switch (gesture) {
      case Gesture.swipeLeft:
        return leftAction?.call() ?? false;
      case Gesture.swipeRight:
        return rightAction?.call() ?? false;
      case Gesture.doubleTap:
        // MainShell sees the second tap lift before a button does: it must not press it.
        _dropTap = true;
        announce(force: true);
        return true;
    }
  }

  @protected
  void announce({bool force = false}) {
    onAnnouncementStarted();
    voice.announceScreen(
      announcementKey,
      announcement(),
      force: force,
      onDone: () {
        if (mounted && isResumed) onAnnouncementFinished();
      },
    );
  }

  /// Runs an action from a tap, with the same haptic feedback as a swipe.
  ///
  /// The action waits [tapDelay] and is dropped if another touch lands first, so the first taps
  /// of a double tap or of the hidden SOS gesture never press a button.
  @protected
  void tap(ScreenAction? action) {
    if (_dropTap) {
      _dropTap = false;
      return;
    }
    if (!isResumed) return;
    _pendingTapAction?.cancel();
    _pendingTapAction = Timer(tapDelay, () {
      _pendingTapAction = null;
      if (!mounted || !isResumed) return;
      if (action?.call() ?? false) {
        services.haptics.confirm();
      } else {
        services.haptics.reject();
      }
    });
  }

  /// How long a tapped button waits for a second touch before acting.
  static const tapDelay = Duration(milliseconds: 550);

  Timer? _pendingTapAction;

  /// The touch now in progress belongs to a gesture (double tap, SOS), so the button under it
  /// must not react when it lifts.
  bool _dropTap = false;

  /// MainShell calls this for every finger that touches the screen.
  void onAnyPointerDown() {
    _pendingTapAction?.cancel();
    _pendingTapAction = null;
    _dropTap = false;
  }

  /// The hidden SOS gesture fired during the touch in progress: that touch, and the taps just
  /// before it, must not count as input (digits, or the button under the finger).
  @mustCallSuper
  void discardTouch() => _dropTap = true;

  /// One finger was held still for a while, with no taps just before (see SosGestureDetector).
  void onLongHold() {}

  @override
  void dispose() {
    _pendingTapAction?.cancel();
    super.dispose();
  }

  @protected
  AuthPromptText get authPromptText => AuthPromptText(
    title: prompts.strings.biometricTitle,
    reason: prompts.fingerprintRequired(),
    cancel: prompts.strings.biometricCancel,
  );
}
