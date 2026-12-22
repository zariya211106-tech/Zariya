// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppStringsEn extends AppStrings {
  AppStringsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'ZARIYA';

  @override
  String get splashTagline => 'Technology that listens before it sees';

  @override
  String get titleAmount => 'Amount Entry Screen';

  @override
  String get titlePin => 'PIN Entry Screen';

  @override
  String get titleVoice => 'Voice Payment';

  @override
  String get titleProcessing => 'Processing';

  @override
  String get titleSuccess => 'Transaction Complete';

  @override
  String get titleFailed => 'Transaction Failed';

  @override
  String get homeCardTitle => 'Primary Account';

  @override
  String get homeCardNumber => '•••• •••• •••• 8765';

  @override
  String get homeCardHolder => 'MANSI SINGH';

  @override
  String get homeTileScan => 'Swipe Right\nto Scan QR';

  @override
  String get homeTileVoice => 'Swipe Left\nfor Voice Payment';

  @override
  String get homeRecentActivity => 'Recent Activity';

  @override
  String get homeTx1Title => 'BookMyShow';

  @override
  String get homeTx1Time => 'Today, 9:30 AM';

  @override
  String get homeTx1Amount => '₹640.00';

  @override
  String get homeTx2Title => 'Fuel Station';

  @override
  String get homeTx2Time => 'Yesterday';

  @override
  String get homeTx2Amount => '₹1,500.00';

  @override
  String get payingLabel => 'Paying:';

  @override
  String get hintDraw => 'Draw anywhere, one digit at a time';

  @override
  String get hintReview => '←  Re-enter  Confirm  →';

  @override
  String get voiceBody => 'Voice payment is coming soon.';

  @override
  String get processingBody => 'Processing your payment…\nPlease wait';

  @override
  String get successHeading => 'Payment Successful!';

  @override
  String get successSubtitle => 'Your transaction has been completed.';

  @override
  String get labelRecipient => 'Recipient';

  @override
  String get actionDone => 'Done';

  @override
  String get failedHeading => 'Payment Failed';

  @override
  String get actionRetry => 'Try again';

  @override
  String get biometricTitle => 'Authenticate';

  @override
  String get biometricCancel => 'Cancel';

  @override
  String get vFingerprintRequired => 'Fingerprint required';

  @override
  String get vFingerprintRequiredIos => 'Face ID or Touch ID required';

  @override
  String get vAuthSuccessHome =>
      'Authentication successful. Swipe right to scan QR. Swipe left for voice payment';

  @override
  String get vHome => 'Swipe right to scan QR. Swipe left for voice payment';

  @override
  String get vSosSetupHint =>
      'To choose an emergency contact, press and hold the screen for 2 seconds';

  @override
  String get vSosChooseContact => 'Choose your emergency contact';

  @override
  String vSosContactSet(String name) {
    return 'Emergency contact set to $name. In an emergency, tap the screen 3 times quickly, then keep your finger down. One buzz means the alert has been sent with your location. Nothing is said or shown, so nobody near you will know';
  }

  @override
  String vSosContactSetNoSms(String name) {
    return 'Emergency contact set to $name, but SMS permission was not given, so alerts cannot be sent. Press and hold the screen again to allow it';
  }

  @override
  String get vSosNoContact => 'No contact chosen';

  @override
  String get vAuthFailed => 'Authentication failed';

  @override
  String get vAuthCancelledApp =>
      'Authentication cancelled. Swipe right to try again';

  @override
  String get vBiometricUnavailable =>
      'Fingerprint is not set up on this phone, continuing without it.';

  @override
  String get vBiometricUnavailableIos =>
      'Face ID or Touch ID is not set up on this phone, continuing without it.';

  @override
  String get vScan => 'Opening scanner. Point your camera at the QR code';

  @override
  String get vScanPermissionNeeded =>
      'Camera permission is needed to scan QR codes. Swipe left to go back';

  @override
  String get vScanErrorCamera =>
      'The camera is not available. Swipe left to go back';

  @override
  String get vScanErrorInvalid =>
      'This is not a payment QR code. Keep scanning, or swipe left to cancel';

  @override
  String get vNotPaymentQr =>
      'This is not a payment QR code. Point the camera at a payment QR code, or press back to cancel';

  @override
  String get hintMoveLeft => 'Move left';

  @override
  String get hintMoveRight => 'Move right';

  @override
  String get hintMoveUp => 'Move up';

  @override
  String get hintMoveDown => 'Move down';

  @override
  String get hintMoveCloser => 'Move closer';

  @override
  String get hintMoveBack => 'Move back';

  @override
  String get hintHoldSteady => 'Hold steady';

  @override
  String get hintNotFound => 'QR not found';

  @override
  String vAmountIntro(String payee) {
    return 'You are paying $payee. Draw the amount';
  }

  @override
  String vAmountValue(String rupees) {
    return 'Amount $rupees';
  }

  @override
  String vAmountReview(String rupees) {
    return 'Amount $rupees. Swipe right to confirm or left to re-enter';
  }

  @override
  String get vConfirmOrReenter => 'Swipe right to confirm or left to re-enter';

  @override
  String get vAmountCleared => 'Amount cleared. Draw the amount';

  @override
  String get vNoAmount => 'No amount entered yet';

  @override
  String get vDrawClearer => 'Please draw a clearer digit';

  @override
  String get vAuthenticateToContinue => 'Authenticate to continue';

  @override
  String get vAuthCancelledAmount =>
      'Authentication cancelled. Swipe right to try again or left to re-enter';

  @override
  String get vEnterPin => 'Enter pin. Draw one digit at a time';

  @override
  String vPayingFixedAmount(String money, String payee) {
    return 'You are paying $money to $payee.';
  }

  @override
  String vDigitEntered(int count) {
    return 'Digit $count entered';
  }

  @override
  String vPinProgress(int entered, int total) {
    return '$entered of $total digits entered. Draw the next digit';
  }

  @override
  String get vPinComplete =>
      'Pin complete. Swipe right to confirm or left to re-enter';

  @override
  String get vPinCleared => 'Pin cleared. Please enter again';

  @override
  String vProcessing(String money, String payee) {
    return 'Processing your payment of $money to $payee. Please wait';
  }

  @override
  String get vProcessingWait => 'Please wait, your payment is processing';

  @override
  String vSuccess(String money, String payee) {
    return 'Payment of $money to $payee successful';
  }

  @override
  String vFailed(String reason) {
    return 'Payment failed. $reason Swipe right to try again, or swipe left to go home';
  }

  @override
  String get vVoicePayment =>
      'Voice payment is coming soon. Swipe left to go back';

  @override
  String get failureDeclined => 'The payment was declined.';

  @override
  String get failureIncorrectPin => 'The PIN was incorrect.';

  @override
  String get failureNetwork => 'There was a network problem.';

  @override
  String get failureTimeout => 'The payment timed out.';

  @override
  String get failureUnknown => 'Something went wrong.';

  @override
  String get footerRepeat =>
      'Double tap anywhere to hear the instructions again';

  @override
  String get actionHome => 'Home';

  @override
  String get receiptTitle => 'Receipt';

  @override
  String receiptAnnouncement(String money, String payee, int seconds) {
    return 'Receipt. You paid $money to $payee. Swipe right to go home. Returning home automatically in $seconds seconds.';
  }

  @override
  String receiptReturning(int seconds) {
    return 'Returning home in $seconds seconds';
  }

  @override
  String get labelStatus => 'Status';

  @override
  String get labelPaidTo => 'Paid to';

  @override
  String get labelUpiId => 'UPI ID';

  @override
  String get labelTxnId => 'Transaction ID';

  @override
  String get labelDate => 'Date & time';

  @override
  String get statusSuccess => 'Successful';

  @override
  String spokenRupees(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rupees',
      one: '$count rupee',
    );
    return '$_temp0';
  }

  @override
  String spokenPaise(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paise',
      one: '$count paisa',
    );
    return '$_temp0';
  }

  @override
  String spokenRupeesAndPaise(String rupees, String paise) {
    return '$rupees and $paise';
  }
}
