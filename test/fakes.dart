import 'dart:async';
import 'dart:ui';

import 'package:zariya/core/gesture/haptics.dart';
import 'package:zariya/core/security/biometric_gate.dart';
import 'package:zariya/core/sos/sos_service.dart';
import 'package:zariya/core/voice/speech_engine.dart';

/// Records what is spoken. Each text takes [duration], then completes like a real engine.
class FakeSpeechEngine extends SpeechEngine {
  FakeSpeechEngine({this.available = true, this.reportsCompletion = true});

  static const duration = Duration(seconds: 1);

  final bool available;
  final bool reportsCompletion;
  final List<String> spoken = [];
  Timer? _timer;

  @override
  Future<bool> initialize() async => available;

  @override
  Future<bool> speak(String text) async {
    spoken.add(text);
    onStart?.call();
    _timer = Timer(duration, () {
      if (reportsCompletion) onDone?.call();
    });
    return true;
  }

  @override
  Future<void> stop() async => _timer?.cancel();
}

/// Answers each prompt with the next of [outcomes] (then keeps repeating the last one).
class FakeBiometricGate extends BiometricGate {
  FakeBiometricGate([this.outcomes = const [AuthOutcome.succeeded]]);

  final List<AuthOutcome> outcomes;
  int failedAttempts = 0;
  int prompts = 0;

  @override
  Future<AuthOutcome> prompt(AuthPromptText text, VoidCallback onFailedAttempt) async {
    for (var i = 0; i < failedAttempts; i++) {
      onFailedAttempt();
    }
    final outcome = outcomes[prompts.clamp(0, outcomes.length - 1)];
    prompts++;
    return outcome;
  }
}

class FakeHaptics implements Haptics {
  final List<String> buzzes = [];

  @override
  void confirm() => buzzes.add('confirm');

  @override
  void reject() => buzzes.add('reject');

  @override
  void digitInput() => buzzes.add('digitInput');
}

/// Records SOS alerts instead of sending them. Starts with a contact set, so the home screen
/// doesn't add the "choose an emergency contact" hint unless a test asks for that.
class FakeSosService extends SosService {
  FakeSosService({this.contact = 'Asha', this.pickResult, this.canSend = true});

  String? contact;
  final String? pickResult;
  final bool canSend;
  int alerts = 0;
  int picks = 0;

  @override
  String? get contactName => contact;

  @override
  Future<void> load() async {}

  @override
  Future<SosContactChoice?> pickContact() async {
    picks++;
    final name = pickResult;
    if (name == null) return null;
    contact = name;
    return SosContactChoice(name: name, canSend: canSend);
  }

  @override
  Future<bool> trigger() async {
    alerts++;
    return contact != null && canSend;
  }
}
