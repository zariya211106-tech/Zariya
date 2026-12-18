import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../l10n/app_localizations.dart';

/// Every sentence the app speaks, in one place, built from lib/l10n/app_en.arb
/// (so an `app_mr.arb` is all that is needed for Marathi).
class Prompts {
  Prompts(this.strings, {this.dateLocale = 'en'});

  final AppStrings strings;

  /// Locale used to format dates. The phone's own locale, which may not be one we translate.
  final String dateLocale;

  static final _rupeeFormat = NumberFormat('#,##,##0', 'en_IN');

  // iPhones use Face ID or Touch ID, so "fingerprint" would mislead someone who can't see the prompt.
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  // ---- app opening / home
  String fingerprintRequired() =>
      _ios ? strings.vFingerprintRequiredIos : strings.vFingerprintRequired;
  String authSuccessHome() => strings.vAuthSuccessHome;
  String home() => strings.vHome;
  String authFailed() => strings.vAuthFailed;
  String authCancelledApp() => strings.vAuthCancelledApp;
  String biometricUnavailableThenHome() =>
      '${_ios ? strings.vBiometricUnavailableIos : strings.vBiometricUnavailable} ${home()}';
  String voicePayment() => strings.vVoicePayment;

  // ---- scanner
  String scan() => strings.vScan;
  String scanPermissionNeeded() => strings.vScanPermissionNeeded;
  String scanError(ScanError error) => switch (error) {
    ScanError.cameraUnavailable => strings.vScanErrorCamera,
    ScanError.cancelled => strings.vScan,
    ScanError.permissionDenied => strings.vScanPermissionNeeded,
    ScanError.invalidQr => strings.vScanErrorInvalid,
  };

  String hint(ScanHint hint) => switch (hint) {
    ScanHint.moveLeft => strings.hintMoveLeft,
    ScanHint.moveRight => strings.hintMoveRight,
    ScanHint.moveUp => strings.hintMoveUp,
    ScanHint.moveDown => strings.hintMoveDown,
    ScanHint.moveCloser => strings.hintMoveCloser,
    ScanHint.moveBack => strings.hintMoveBack,
    ScanHint.holdSteady => strings.hintHoldSteady,
    ScanHint.notFound => strings.hintNotFound,
  };

  // ---- amount (drawn or braille)
  String amountIntro(String payeeName) => strings.vAmountIntro(payeeName);
  String amountValue(int rupees) => strings.vAmountValue('$rupees');
  String amountReview(int rupees) => strings.vAmountReview('$rupees');
  String confirmOrReenter() => strings.vConfirmOrReenter;
  String amountCleared() => strings.vAmountCleared;
  String noAmount() => strings.vNoAmount;
  String drawClearer() => strings.vDrawClearer;
  String amountIntroBraille(String payeeName) => strings.vAmountIntroBraille(payeeName);
  String amountClearedBraille() => strings.vAmountClearedBraille;
  String notBrailleDigit() => strings.vNotBrailleDigit;
  String authenticateToContinue() => strings.vAuthenticateToContinue;
  String authCancelledAmount() => strings.vAuthCancelledAmount;

  // ---- PIN (drawn or braille)
  String enterPin() => strings.vEnterPin;
  String digitEntered(int count) => strings.vDigitEntered(count);
  String pinProgress(int entered, int total) => strings.vPinProgress(entered, total);
  String enterPinBraille() => strings.vEnterPinBraille;
  String pinProgressBraille(int entered, int total) => strings.vPinProgressBraille(entered, total);
  String pinComplete() => strings.vPinComplete;
  String pinCleared() => strings.vPinCleared;

  // ---- payment
  String processing(String payeeName, Money amount) =>
      strings.vProcessing(spokenMoney(amount), payeeName);
  String processingWait() => strings.vProcessingWait;
  String success(PaymentSuccess result) =>
      strings.vSuccess(spokenMoney(result.amount), result.payee.name);
  String failed(PaymentFailure failure) => strings.vFailed(failureReason(failure.code));

  String failureReason(FailureCode code) => switch (code) {
    FailureCode.declined => strings.failureDeclined,
    FailureCode.incorrectPin => strings.failureIncorrectPin,
    FailureCode.network => strings.failureNetwork,
    FailureCode.timeout => strings.failureTimeout,
    FailureCode.unknown => strings.failureUnknown,
  };

  // ---- receipt (transaction ID and date are shown on screen but not spoken)
  String receipt(PaymentSuccess result, int autoHomeSeconds) =>
      strings.receiptAnnouncement(spokenMoney(result.amount), result.payee.name, autoHomeSeconds);

  // ---- formatting helpers (shared by speech and display)

  /// "150 rupees", "1 rupee and 50 paise".
  String spokenMoney(Money money) {
    final rupees = strings.spokenRupees(money.rupees);
    if (money.paiseRemainder == 0) return rupees;
    return strings.spokenRupeesAndPaise(rupees, strings.spokenPaise(money.paiseRemainder));
  }

  /// "₹1,250.00"
  String displayMoney(Money money) =>
      '₹${_rupeeFormat.format(money.rupees)}.${money.paiseRemainder.toString().padLeft(2, '0')}';

  /// "Dec 12, 2026 6:22 PM" (exact form depends on the phone's locale).
  String displayDateTime(DateTime time) {
    final local = time.toLocal();
    return '${DateFormat.yMMMd(dateLocale).format(local)} ${DateFormat.jm(dateLocale).format(local)}';
  }
}
