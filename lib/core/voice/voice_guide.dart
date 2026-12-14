import 'dart:async';
import 'dart:collection';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'speech_engine.dart';

enum _EngineState { initializing, ready, unavailable }

class _Utterance {
  _Utterance(this.text);
  final String text;
}

class _Announcement extends _Utterance {
  _Announcement(this.key, super.text, this.onDone);
  final String key;
  VoidCallback? onDone;
  bool finished = false;
}

/// The one and only Text-to-Speech owner in the app. Screens never touch the engine directly.
///
/// Three kinds of speech:
///  - [announceScreen]: the instructions for a screen. De-duplicated per screen key, so a screen
///    is announced once when it appears, and can be repeated on demand with `force: true`
///    (double tap).
///  - [say]: short feedback ("Amount 100"). Interrupts whatever is playing; identical messages
///    within [_repeatSuppress] are dropped.
///  - [hint]: low-priority scanner guidance. Never talks over anything and is rate-limited.
///
/// `onDone` of [announceScreen] fires exactly once after the user has heard the announcement,
/// even if the speech engine is missing or never reports completion, so auto-advancing screens
/// (Success → Receipt → Home) can never get stuck.
class VoiceGuide {
  VoiceGuide(this._engine) {
    _engine
      ..onStart = _onEngineStart
      ..onDone = _onEngineDone;
    unawaited(_initialize());
  }

  static const _msPerChar = 80;
  static const _watchdogSlack = Duration(seconds: 4);
  static const _initTimeout = Duration(seconds: 10);
  static const _repeatSuppress = Duration(milliseconds: 1500);
  static const _hintMinGap = Duration(milliseconds: 1200);
  static const _hintRepeatGap = Duration(seconds: 3);

  final SpeechEngine _engine;
  _EngineState _state = _EngineState.initializing;

  final Queue<_Utterance> _queue = Queue();
  _Utterance? _speaking;
  bool _started = false;

  /// Covers engines that occasionally never report completion.
  Timer? _watchdog;

  _Announcement? _current;
  String? _lastMessage;
  DateTime _lastMessageAt = DateTime(0);
  String? _lastHint;
  DateTime _lastHintAt = DateTime(0);

  // ------------------------------------------------------------------ public API

  void announceScreen(String key, String text, {bool force = false, VoidCallback? onDone}) {
    final active = _current;
    if (!force && active != null && active.key == key) {
      // Same screen: don't repeat; just re-attach the callback.
      if (active.finished) {
        if (onDone != null) scheduleMicrotask(onDone);
      } else {
        active.onDone = onDone;
      }
      return;
    }
    final announcement = _Announcement(key, text, onDone);
    _current = announcement;
    _speak(announcement, interrupt: true);
  }

  /// Short feedback. With [interrupt] = false it is queued after whatever is playing
  /// (e.g. "Amount 100" followed by "Swipe right to confirm…").
  void say(String text, {bool interrupt = true}) {
    final now = clock.now();
    if (text == _lastMessage && now.difference(_lastMessageAt) < _repeatSuppress) return;
    _lastMessage = text;
    _lastMessageAt = now;
    if (interrupt) {
      // The user has moved on; treat an interrupted screen announcement as heard.
      final active = _current;
      if (active != null) _finish(active);
    }
    _speak(_Utterance(text), interrupt: interrupt);
  }

  void hint(String text) {
    if (_state != _EngineState.ready || _speaking != null) return;
    if (_current?.finished == false) return;
    final sinceLast = clock.now().difference(_lastHintAt);
    if (sinceLast < _hintMinGap) return;
    if (text == _lastHint && sinceLast < _hintRepeatGap) return;
    _lastHint = text;
    _lastHintAt = clock.now();
    _speak(_Utterance(text), interrupt: false);
  }

  /// Silences speech (e.g. app going to background).
  void stop() {
    _queue.clear();
    _clearSpeaking();
    if (_state == _EngineState.ready) unawaited(_engine.stop());
  }

  /// Forget which screen was announced, so it is announced again next time it is shown.
  void forgetScreen() => _current = null;

  // ------------------------------------------------------------------ internals

  Future<void> _initialize() async {
    // A slow engine must not hold the app up, but is still used as soon as it is ready.
    final slow = Timer(_initTimeout, _continueWithoutVoice);
    var ok = false;
    try {
      ok = await _engine.initialize();
    } catch (e) {
      debugPrint('VoiceGuide: $e');
    }
    slow.cancel();
    if (!ok) return _continueWithoutVoice();
    _state = _EngineState.ready;
    if (_speaking == null) _startNext();
  }

  void _continueWithoutVoice() {
    debugPrint('VoiceGuide: Text-to-Speech unavailable; continuing without voice');
    _state = _EngineState.unavailable;
    if (_speaking == null) _startNext();
  }

  void _speak(_Utterance utterance, {required bool interrupt}) {
    if (interrupt) {
      _queue.clear();
      if (_speaking != null && _state == _EngineState.ready) unawaited(_engine.stop());
      _clearSpeaking();
    }
    _queue.add(utterance);
    if (_speaking == null) _startNext();
  }

  void _startNext() {
    if (_state == _EngineState.initializing || _queue.isEmpty) return;
    final next = _queue.removeFirst();
    _speaking = next;
    _started = false;

    final estimate = Duration(milliseconds: (next.text.length * _msPerChar).clamp(1000, 25000));
    if (_state == _EngineState.unavailable) {
      _endAfter(next, estimate); // silent, but keeps the same rhythm
      return;
    }
    if (kDebugMode) debugPrint('VoiceGuide: speak "${next.text}"');
    _endAfter(next, estimate + _watchdogSlack);
    unawaited(
      _engine.speak(next.text).catchError((Object _) => false).then((accepted) {
        if (!accepted && identical(_speaking, next)) _endAfter(next, estimate);
      }),
    );
  }

  void _endAfter(_Utterance utterance, Duration delay) {
    _watchdog?.cancel();
    _watchdog = Timer(delay, () => _onUtteranceEnded(utterance));
  }

  void _clearSpeaking() {
    _watchdog?.cancel();
    _watchdog = null;
    _speaking = null;
  }

  void _onEngineStart() => _started = true;

  void _onEngineDone() {
    // A completion that arrives before the current text has started belongs to the text it
    // interrupted.
    final speaking = _speaking;
    if (speaking != null && _started) _onUtteranceEnded(speaking);
  }

  void _onUtteranceEnded(_Utterance utterance) {
    if (!identical(_speaking, utterance)) return;
    _clearSpeaking();
    if (identical(utterance, _current)) _finish(_current!);
    if (_speaking == null) _startNext();
  }

  void _finish(_Announcement announcement) {
    if (announcement.finished) return;
    announcement.finished = true;
    final callback = announcement.onDone;
    announcement.onDone = null;
    if (callback != null) scheduleMicrotask(callback);
  }
}
