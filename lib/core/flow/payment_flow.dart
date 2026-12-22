import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

/// [depth] is the position in the journey; used to pick forward/backward transition animations.
enum Screen {
  home(0),
  voicePayment(1),
  scan(1),
  amount(2),
  pin(3),
  processing(4),
  success(5),
  failed(5),
  receipt(6);

  const Screen(this.depth);
  final int depth;
}

@immutable
class FlowState {
  const FlowState({
    this.appUnlocked = false,
    this.screen = Screen.home,
    this.payee,
    this.amount,
    this.amountFromQr = false,
    this.result,
  });

  /// False until the fingerprint check on app opening succeeds.
  final bool appUnlocked;
  final Screen screen;
  final Payee? payee;
  final Money? amount;

  /// The amount was written in the QR code, so the Amount screen is skipped and the amount
  /// can't be changed.
  final bool amountFromQr;
  final PaymentResult? result;

  @override
  bool operator ==(Object other) =>
      other is FlowState &&
      other.appUnlocked == appUnlocked &&
      other.screen == screen &&
      other.payee == payee &&
      other.amount == amount &&
      other.amountFromQr == amountFromQr &&
      other.result == result;

  @override
  int get hashCode => Object.hash(appUnlocked, screen, payee, amount, amountFromQr, result);
}

/// The application state machine:
///
///     (fingerprint) HOME -> SCAN -> AMOUNT -(fingerprint)-> PIN -> PROCESSING -> SUCCESS -> RECEIPT -> HOME
///                     │       └───(QR with amount)──────────┘                 └──> FAILED -> PIN (retry) / HOME
///                     └──> VOICE_PAYMENT
///
/// Every event is only accepted from the screen(s) where it makes sense, so duplicate or late
/// events (double swipes, slow callbacks) can never corrupt the flow. Each method returns true
/// if the event was accepted.
///
/// The fingerprint prompts themselves are UI (see BiometricGate); this class only records that
/// the app was unlocked, and refuses to leave HOME until it is.
class PaymentFlow extends ChangeNotifier {
  PaymentFlow(this._gateway);

  final PaymentGateway _gateway;

  FlowState _current = const FlowState();
  FlowState get current => _current;

  /// Whether the Processing screen has finished speaking (the result is not revealed before that).
  bool _processingAnnounced = false;

  void _set(FlowState next) {
    if (next == _current) return;
    _current = next;
    notifyListeners();
  }

  bool unlockApp() {
    final s = _current;
    if (s.appUnlocked) return false;
    _set(
      FlowState(
        appUnlocked: true,
        screen: s.screen,
        payee: s.payee,
        amount: s.amount,
        amountFromQr: s.amountFromQr,
        result: s.result,
      ),
    );
    return true;
  }

  bool openScanner() => _moveFromHome(Screen.scan);

  bool openVoicePayment() => _moveFromHome(Screen.voicePayment);

  /// [amount] is the amount written in the QR code, if any: then the Amount screen (and the
  /// fingerprint check that follows it) is skipped and the user goes straight to the PIN.
  bool onPayeeScanned(Payee payee, {Money? amount}) {
    if (_current.screen != Screen.scan) return false;
    if (amount != null && !amount.isZero) {
      _go(Screen.pin, payee: payee, amount: amount, amountFromQr: true);
    } else {
      _go(Screen.amount, payee: payee);
    }
    return true;
  }

  /// Call after the fingerprint check that precedes PIN entry has succeeded.
  bool confirmAmount(Money amount) {
    if (amount.isZero || _current.screen != Screen.amount) return false;
    _go(Screen.pin, payee: _current.payee, amount: amount);
    return true;
  }

  /// Ownership of [credential] passes to the flow; it is wiped once the payment attempt ends.
  bool submitPin(PinCredential credential) {
    final payee = _current.payee;
    final amount = _current.amount;
    if (_current.screen != Screen.pin || payee == null || amount == null) return false;

    _processingAnnounced = false;
    _go(Screen.processing, payee: payee, amount: amount, amountFromQr: _current.amountFromQr);
    unawaited(_pay(PaymentRequest(payee: payee, amount: amount), credential));
    return true;
  }

  Future<void> _pay(PaymentRequest request, PinCredential credential) async {
    PaymentResult result;
    try {
      result = await _gateway.pay(request, credential);
    } catch (e) {
      result = PaymentFailure(FailureCode.unknown, detail: '$e');
    } finally {
      credential.wipe();
    }
    if (_disposed || _current.screen != Screen.processing) return;
    _go(
      Screen.processing,
      payee: request.payee,
      amount: request.amount,
      amountFromQr: _current.amountFromQr,
      result: result,
    );
    _revealResultIfReady();
  }

  /// Called when "Processing your payment…" has been spoken completely. The result screen is
  /// only shown after that, so "Payment successful" never cuts the processing message short.
  void onProcessingAnnounced() {
    _processingAnnounced = true;
    _revealResultIfReady();
  }

  void _revealResultIfReady() {
    final s = _current;
    final result = s.result;
    if (s.screen != Screen.processing || result == null || !_processingAnnounced) return;
    _go(
      result is PaymentSuccess ? Screen.success : Screen.failed,
      payee: s.payee,
      amount: s.amount,
      amountFromQr: s.amountFromQr,
      result: result,
    );
  }

  bool showReceipt() {
    final s = _current;
    if (s.screen != Screen.success) return false;
    _go(Screen.receipt, payee: s.payee, amount: s.amount, result: s.result);
    return true;
  }

  bool retryPin() {
    final s = _current;
    if (s.screen != Screen.failed) return false;
    _go(Screen.pin, payee: s.payee, amount: s.amount, amountFromQr: s.amountFromQr);
    return true;
  }

  /// Ends the journey and clears all payment data. Not allowed while a payment is in flight.
  bool goHome() {
    if (_current.screen == Screen.processing) return false;
    _go(Screen.home);
    return true;
  }

  /// One step back (system back button / swipe left). Returns false only on HOME, meaning
  /// "nothing to go back to, let the system handle it".
  bool back() {
    final s = _current;
    switch (s.screen) {
      case Screen.home:
        return false;
      case Screen.processing:
        break; // a payment cannot be abandoned mid-flight
      case Screen.amount:
        _go(Screen.scan);
      case Screen.pin:
        // A QR code's own amount can't be changed: go back to scanning instead.
        s.amountFromQr ? _go(Screen.scan) : _go(Screen.amount, payee: s.payee, amount: s.amount);
      case Screen.voicePayment || Screen.scan || Screen.success || Screen.failed || Screen.receipt:
        goHome();
    }
    return true;
  }

  bool _moveFromHome(Screen to) {
    if (!_current.appUnlocked || _current.screen != Screen.home) return false;
    _go(to);
    return true;
  }

  /// Moves to [screen] keeping only the payment data that is passed on explicitly.
  void _go(
    Screen screen, {
    Payee? payee,
    Money? amount,
    bool amountFromQr = false,
    PaymentResult? result,
  }) {
    _set(
      FlowState(
        appUnlocked: _current.appUnlocked,
        screen: screen,
        payee: payee,
        amount: amount,
        amountFromQr: amountFromQr,
        result: result,
      ),
    );
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
