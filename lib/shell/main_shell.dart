import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/di/app_container.dart';
import '../core/flow/payment_flow.dart';
import '../core/gesture/sos_gesture_detector.dart';
import '../core/gesture/swipe_detector.dart';
import '../core/platform.dart';
import '../core/ui/screen_base.dart';
import '../feature/entry/amount_screen.dart';
import '../feature/entry/pin_screen.dart';
import '../feature/home/home_screen.dart';
import '../feature/processing/processing_screen.dart';
import '../feature/result/failed_screen.dart';
import '../feature/result/receipt_screen.dart';
import '../feature/result/success_screen.dart';
import '../feature/scan/scan_screen.dart';
import '../feature/voicepay/voice_payment_screen.dart';

/// Hosts the whole journey. Responsibilities:
///  - show the current [Screen] from the flow, sliding in the direction of travel;
///  - recognise swipes / double taps anywhere on screen and route them to the visible screen;
///  - recognise the hidden SOS gesture (three taps, then hold) on every screen and send the
///    alert silently;
///  - tell screens when they are showing, and silence speech in the background;
///  - map the system back button onto the flow.
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.services});

  final AppContainer services;

  @override
  State<MainShell> createState() => _MainShellState();
}

/// A screen that is on display (or sliding out).
class _Page {
  _Page(this.screen);
  final Screen screen;
  final key = GlobalKey<ZariyaScreenState>();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Gestures are ignored while a transition is settling (prevents double navigation).
  static const _navigationGestureLock = Duration(milliseconds: 450);

  /// iOS only: a swipe starting this close to the left edge goes back while drawing.
  static const _edgeWidth = 20.0;

  late final PaymentFlow _flow = PaymentFlow(widget.services.paymentGateway);
  late final _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final _slide = CurvedAnimation(parent: _transition, curve: Curves.decelerate);

  late _Page _page = _Page(_flow.current.screen);
  _Page? _outgoing;
  bool _forward = true;
  DateTime _lastNavigationAt = DateTime(0);

  final _swipes = SwipeDetector(SwipeConfig.forWidth(0));
  late final _sosGesture = SosGestureDetector(onSos: _onSos, onLongHold: _onLongHold);
  final Set<int> _pointers = {};
  Offset _downAt = Offset.zero;

  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _flow.addListener(_onFlowChanged);
    _transition.addStatusListener((status) {
      if (status.isCompleted) setState(() => _outgoing = null);
    });
    _resumeAfterBuild();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _swipes.config = SwipeConfig.forWidth(MediaQuery.sizeOf(context).width);
  }

  @override
  void dispose() {
    _sosGesture.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _slide.dispose();
    _transition.dispose();
    _flow.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ lifecycle

  /// "inactive" (a fingerprint prompt, the notification shade…) still counts as visible.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _page.key.currentState?.resume();
    } else {
      _page.key.currentState?.pause();
      // Silence speech in the background and re-announce the screen when the user returns.
      widget.services.voiceGuide
        ..stop()
        ..forgetScreen();
    }
  }

  // ------------------------------------------------------------------ navigation

  void _onFlowChanged() {
    final screen = _flow.current.screen;
    if (screen == _page.screen) return;
    _page.key.currentState?.leave();
    setState(() {
      _forward = screen != Screen.home && screen.depth >= _page.screen.depth;
      _outgoing = _page;
      _page = _Page(screen);
    });
    _lastNavigationAt = clock.now();
    _transition.forward(from: 0);
    _resumeAfterBuild();
  }

  void _resumeAfterBuild() {
    final page = _page;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _visible && identical(page, _page)) page.key.currentState?.resume();
    });
  }

  // ------------------------------------------------------------------ gestures

  /// Gestures are detected from the raw touches, so a swipe works no matter where it starts.
  /// Flutter cancels a tap once the finger moves, so a swipe never also "clicks" a button.
  void _onPointerDown(PointerDownEvent event) {
    _sosGesture.onDown(event.pointer, event.position, event.timeStamp.inMilliseconds);
    _page.key.currentState?.onAnyPointerDown();
    _pointers.add(event.pointer);
    if (_pointers.length > 1) {
      _swipes.onExtraPointer();
    } else {
      _downAt = event.localPosition;
      _swipes.onDown(event.localPosition, event.timeStamp.inMilliseconds);
    }
  }

  void _onPointerMove(PointerMoveEvent event) =>
      _sosGesture.onMove(event.pointer, event.position);

  void _onPointerCancel(PointerCancelEvent event) {
    _sosGesture.onCancel(event.pointer);
    _pointers.remove(event.pointer);
    _swipes.onCancel();
  }

  void _onPointerUp(PointerUpEvent event) {
    _sosGesture.onUp(event.pointer, event.position, event.timeStamp.inMilliseconds);
    _pointers.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    final gesture = _swipes.onUp(event.localPosition, event.timeStamp.inMilliseconds);
    final screen = _page.key.currentState;
    if (gesture == null || screen == null || !screen.isResumed) return;
    if (clock.now().difference(_lastNavigationAt) < _navigationGestureLock) return;

    // While a screen is in drawing mode, horizontal strokes are digits, not swipes.
    if (gesture != Gesture.doubleTap && !screen.swipesEnabled) {
      _backFromEdge(gesture);
      return;
    }
    _buzz(accepted: screen.onGesture(gesture));
  }

  /// iPhones have no back button, so without this there would be no way out of the Amount and
  /// PIN screens while drawing. (All other states have a swipe that leaves the screen.)
  void _backFromEdge(Gesture gesture) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    if (gesture == Gesture.swipeRight && _downAt.dx <= _edgeWidth) _buzz(accepted: _flow.back());
  }

  /// The hidden SOS gesture. Nothing is said or shown, so whoever is watching can't tell; one
  /// ordinary buzz tells the user the alert is on its way (none if no contact is set up).
  void _onSos() {
    _swipes.onCancel(); // the held touch is not a swipe or a tap
    _page.key.currentState?.discardTouch();
    final services = widget.services;
    unawaited(
      services.sos.trigger().then((sent) {
        if (sent) services.haptics.confirm();
      }),
    );
  }

  void _onLongHold() {
    final screen = _page.key.currentState;
    if (screen != null && screen.isResumed) screen.onLongHold();
  }

  void _buzz({required bool accepted}) {
    final haptics = widget.services.haptics;
    accepted ? haptics.confirm() : haptics.reject();
  }

  // ------------------------------------------------------------------ view

  Widget _buildScreen(_Page page) {
    final key = page.key;
    final services = widget.services;
    return switch (page.screen) {
      Screen.home => HomeScreen(key: key, services: services, flow: _flow),
      Screen.voicePayment => VoicePaymentScreen(key: key, services: services, flow: _flow),
      Screen.scan => ScanScreen(key: key, services: services, flow: _flow),
      Screen.amount => AmountScreen(key: key, services: services, flow: _flow),
      Screen.pin => PinScreen(key: key, services: services, flow: _flow),
      Screen.processing => ProcessingScreen(key: key, services: services, flow: _flow),
      Screen.success => SuccessScreen(key: key, services: services, flow: _flow),
      Screen.failed => FailedScreen(key: key, services: services, flow: _flow),
      Screen.receipt => ReceiptScreen(key: key, services: services, flow: _flow),
    };
  }

  /// Slides in over the old screen, which drifts the other way and fades out.
  Widget _buildPage(_Page page) {
    final leaving = identical(page, _outgoing);
    final direction = _forward ? 1.0 : -1.0;
    return IgnorePointer(
      key: ObjectKey(page),
      ignoring: leaving,
      child: ExcludeSemantics(
        excluding: leaving,
        child: SlideTransition(
          position: leaving
              ? Tween(begin: Offset.zero, end: Offset(-0.3 * direction, 0)).animate(_slide)
              : Tween(begin: Offset(direction, 0), end: Offset.zero).animate(_slide),
          child: FadeTransition(
            opacity: leaving
                ? Tween<double>(begin: 1, end: 0).animate(_slide)
                : const AlwaysStoppedAnimation(1),
            child: _buildScreen(page),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final outgoing = _outgoing;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) {
        if (!_flow.back()) unawaited(closeApp()); // on HOME, back leaves the app
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        child: Stack(
          fit: StackFit.expand,
          children: [if (outgoing != null) _buildPage(outgoing), _buildPage(_page)],
        ),
      ),
    );
  }
}
