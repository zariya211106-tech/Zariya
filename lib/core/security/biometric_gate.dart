import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import '../platform.dart';

enum AuthOutcome {
  succeeded,

  /// The user cancelled, or too many attempts.
  cancelled,

  /// No fingerprint / face hardware, or nothing enrolled on this phone.
  unavailable,
}

/// The words shown on the system prompt.
class AuthPromptText {
  const AuthPromptText({required this.title, required this.reason, required this.cancel});
  final String title;
  final String reason;

  /// Android only: iOS words its own cancel button.
  final String cancel;
}

/// Fingerprint (or Face ID) check used on app opening and before PIN entry.
abstract class BiometricGate {
  factory BiometricGate.forPlatform() => defaultTargetPlatform == TargetPlatform.android
      ? AndroidBiometricGate()
      : LocalAuthBiometricGate();

  BiometricGate();

  bool _authenticating = false;
  bool get isAuthenticating => _authenticating;

  /// Shows the prompt. Returns null if one is already showing.
  ///
  /// [onFailedAttempt] is called when a finger was read but not recognised and the prompt stays
  /// open (Android only: iOS handles retries itself and does not report them).
  Future<AuthOutcome?> authenticate(AuthPromptText text, {VoidCallback? onFailedAttempt}) async {
    if (_authenticating) return null;
    _authenticating = true;
    try {
      return await prompt(text, onFailedAttempt ?? () {});
    } finally {
      _authenticating = false;
    }
  }

  @protected
  Future<AuthOutcome> prompt(AuthPromptText text, VoidCallback onFailedAttempt);
}

/// Talks to MainActivity.kt. A small channel of our own rather than the local_auth plug-in,
/// because local_auth does not report failed attempts and the app has to speak them.
class AndroidBiometricGate extends BiometricGate {
  @override
  Future<AuthOutcome> prompt(AuthPromptText text, VoidCallback onFailedAttempt) async {
    androidChannel.setMethodCallHandler((call) async {
      if (call.method == 'failedAttempt') onFailedAttempt();
    });
    final outcome = await androidChannel.invokeMethod<String>('authenticate', {
      'title': text.title,
      'subtitle': text.reason,
      'cancel': text.cancel,
    });
    return AuthOutcome.values.byName(outcome!);
  }
}

/// iOS: Face ID or Touch ID through the local_auth plug-in.
class LocalAuthBiometricGate extends BiometricGate {
  final _auth = LocalAuthentication();

  @override
  Future<AuthOutcome> prompt(AuthPromptText text, VoidCallback onFailedAttempt) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: text.reason,
        biometricOnly: true,
        // An empty fallback title hides the "Enter Password" button.
        authMessages: const [IOSAuthMessages(localizedFallbackTitle: '')],
      );
      return ok ? AuthOutcome.succeeded : AuthOutcome.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable => AuthOutcome.unavailable,
        _ => AuthOutcome.cancelled,
      };
    }
  }
}
