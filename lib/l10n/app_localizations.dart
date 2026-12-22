import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppStrings
/// returned by `AppStrings.of(context)`.
///
/// Applications need to include `AppStrings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppStrings.localizationsDelegates,
///   supportedLocales: AppStrings.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppStrings.supportedLocales
/// property.
abstract class AppStrings {
  AppStrings(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings)!;
  }

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'ZARIYA'**
  String get appName;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Technology that listens before it sees'**
  String get splashTagline;

  /// No description provided for @titleAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount Entry Screen'**
  String get titleAmount;

  /// No description provided for @titlePin.
  ///
  /// In en, this message translates to:
  /// **'PIN Entry Screen'**
  String get titlePin;

  /// No description provided for @titleVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice Payment'**
  String get titleVoice;

  /// No description provided for @titleProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get titleProcessing;

  /// No description provided for @titleSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transaction Complete'**
  String get titleSuccess;

  /// No description provided for @titleFailed.
  ///
  /// In en, this message translates to:
  /// **'Transaction Failed'**
  String get titleFailed;

  /// No description provided for @homeCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Primary Account'**
  String get homeCardTitle;

  /// No description provided for @homeCardNumber.
  ///
  /// In en, this message translates to:
  /// **'•••• •••• •••• 8765'**
  String get homeCardNumber;

  /// No description provided for @homeCardHolder.
  ///
  /// In en, this message translates to:
  /// **'MANSI SINGH'**
  String get homeCardHolder;

  /// No description provided for @homeTileScan.
  ///
  /// In en, this message translates to:
  /// **'Swipe Right\nto Scan QR'**
  String get homeTileScan;

  /// No description provided for @homeTileVoice.
  ///
  /// In en, this message translates to:
  /// **'Swipe Left\nfor Voice Payment'**
  String get homeTileVoice;

  /// No description provided for @homeRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent Activity'**
  String get homeRecentActivity;

  /// No description provided for @homeTx1Title.
  ///
  /// In en, this message translates to:
  /// **'BookMyShow'**
  String get homeTx1Title;

  /// No description provided for @homeTx1Time.
  ///
  /// In en, this message translates to:
  /// **'Today, 9:30 AM'**
  String get homeTx1Time;

  /// No description provided for @homeTx1Amount.
  ///
  /// In en, this message translates to:
  /// **'₹640.00'**
  String get homeTx1Amount;

  /// No description provided for @homeTx2Title.
  ///
  /// In en, this message translates to:
  /// **'Fuel Station'**
  String get homeTx2Title;

  /// No description provided for @homeTx2Time.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get homeTx2Time;

  /// No description provided for @homeTx2Amount.
  ///
  /// In en, this message translates to:
  /// **'₹1,500.00'**
  String get homeTx2Amount;

  /// No description provided for @payingLabel.
  ///
  /// In en, this message translates to:
  /// **'Paying:'**
  String get payingLabel;

  /// No description provided for @hintDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw anywhere, one digit at a time'**
  String get hintDraw;

  /// No description provided for @hintReview.
  ///
  /// In en, this message translates to:
  /// **'←  Re-enter  Confirm  →'**
  String get hintReview;

  /// No description provided for @voiceBody.
  ///
  /// In en, this message translates to:
  /// **'Voice payment is coming soon.'**
  String get voiceBody;

  /// No description provided for @processingBody.
  ///
  /// In en, this message translates to:
  /// **'Processing your payment…\nPlease wait'**
  String get processingBody;

  /// No description provided for @successHeading.
  ///
  /// In en, this message translates to:
  /// **'Payment Successful!'**
  String get successHeading;

  /// No description provided for @successSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your transaction has been completed.'**
  String get successSubtitle;

  /// No description provided for @labelRecipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get labelRecipient;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @failedHeading.
  ///
  /// In en, this message translates to:
  /// **'Payment Failed'**
  String get failedHeading;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// No description provided for @biometricTitle.
  ///
  /// In en, this message translates to:
  /// **'Authenticate'**
  String get biometricTitle;

  /// No description provided for @biometricCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get biometricCancel;

  /// No description provided for @vFingerprintRequired.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint required'**
  String get vFingerprintRequired;

  /// No description provided for @vFingerprintRequiredIos.
  ///
  /// In en, this message translates to:
  /// **'Face ID or Touch ID required'**
  String get vFingerprintRequiredIos;

  /// No description provided for @vAuthSuccessHome.
  ///
  /// In en, this message translates to:
  /// **'Authentication successful. Swipe right to scan QR. Swipe left for voice payment'**
  String get vAuthSuccessHome;

  /// No description provided for @vHome.
  ///
  /// In en, this message translates to:
  /// **'Swipe right to scan QR. Swipe left for voice payment'**
  String get vHome;

  /// No description provided for @vSosSetupHint.
  ///
  /// In en, this message translates to:
  /// **'To choose an emergency contact, press and hold the screen for 2 seconds'**
  String get vSosSetupHint;

  /// No description provided for @vSosChooseContact.
  ///
  /// In en, this message translates to:
  /// **'Choose your emergency contact'**
  String get vSosChooseContact;

  /// No description provided for @vSosContactSet.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact set to {name}. In an emergency, tap the screen 3 times quickly, then keep your finger down. One buzz means the alert has been sent with your location. Nothing is said or shown, so nobody near you will know'**
  String vSosContactSet(String name);

  /// No description provided for @vSosContactSetNoSms.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact set to {name}, but SMS permission was not given, so alerts cannot be sent. Press and hold the screen again to allow it'**
  String vSosContactSetNoSms(String name);

  /// No description provided for @vSosNoContact.
  ///
  /// In en, this message translates to:
  /// **'No contact chosen'**
  String get vSosNoContact;

  /// No description provided for @vAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get vAuthFailed;

  /// No description provided for @vAuthCancelledApp.
  ///
  /// In en, this message translates to:
  /// **'Authentication cancelled. Swipe right to try again'**
  String get vAuthCancelledApp;

  /// No description provided for @vBiometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint is not set up on this phone, continuing without it.'**
  String get vBiometricUnavailable;

  /// No description provided for @vBiometricUnavailableIos.
  ///
  /// In en, this message translates to:
  /// **'Face ID or Touch ID is not set up on this phone, continuing without it.'**
  String get vBiometricUnavailableIos;

  /// No description provided for @vScan.
  ///
  /// In en, this message translates to:
  /// **'Opening scanner. Point your camera at the QR code'**
  String get vScan;

  /// No description provided for @vScanPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Camera permission is needed to scan QR codes. Swipe left to go back'**
  String get vScanPermissionNeeded;

  /// No description provided for @vScanErrorCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera is not available. Swipe left to go back'**
  String get vScanErrorCamera;

  /// No description provided for @vScanErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a payment QR code. Keep scanning, or swipe left to cancel'**
  String get vScanErrorInvalid;

  /// No description provided for @vNotPaymentQr.
  ///
  /// In en, this message translates to:
  /// **'This is not a payment QR code. Point the camera at a payment QR code, or press back to cancel'**
  String get vNotPaymentQr;

  /// No description provided for @hintMoveLeft.
  ///
  /// In en, this message translates to:
  /// **'Move left'**
  String get hintMoveLeft;

  /// No description provided for @hintMoveRight.
  ///
  /// In en, this message translates to:
  /// **'Move right'**
  String get hintMoveRight;

  /// No description provided for @hintMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get hintMoveUp;

  /// No description provided for @hintMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get hintMoveDown;

  /// No description provided for @hintMoveCloser.
  ///
  /// In en, this message translates to:
  /// **'Move closer'**
  String get hintMoveCloser;

  /// No description provided for @hintMoveBack.
  ///
  /// In en, this message translates to:
  /// **'Move back'**
  String get hintMoveBack;

  /// No description provided for @hintHoldSteady.
  ///
  /// In en, this message translates to:
  /// **'Hold steady'**
  String get hintHoldSteady;

  /// No description provided for @hintNotFound.
  ///
  /// In en, this message translates to:
  /// **'QR not found'**
  String get hintNotFound;

  /// No description provided for @vAmountIntro.
  ///
  /// In en, this message translates to:
  /// **'You are paying {payee}. Draw the amount'**
  String vAmountIntro(String payee);

  /// No description provided for @vAmountValue.
  ///
  /// In en, this message translates to:
  /// **'Amount {rupees}'**
  String vAmountValue(String rupees);

  /// No description provided for @vAmountReview.
  ///
  /// In en, this message translates to:
  /// **'Amount {rupees}. Swipe right to confirm or left to re-enter'**
  String vAmountReview(String rupees);

  /// No description provided for @vConfirmOrReenter.
  ///
  /// In en, this message translates to:
  /// **'Swipe right to confirm or left to re-enter'**
  String get vConfirmOrReenter;

  /// No description provided for @vAmountCleared.
  ///
  /// In en, this message translates to:
  /// **'Amount cleared. Draw the amount'**
  String get vAmountCleared;

  /// No description provided for @vNoAmount.
  ///
  /// In en, this message translates to:
  /// **'No amount entered yet'**
  String get vNoAmount;

  /// No description provided for @vDrawClearer.
  ///
  /// In en, this message translates to:
  /// **'Please draw a clearer digit'**
  String get vDrawClearer;

  /// No description provided for @vAuthenticateToContinue.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to continue'**
  String get vAuthenticateToContinue;

  /// No description provided for @vAuthCancelledAmount.
  ///
  /// In en, this message translates to:
  /// **'Authentication cancelled. Swipe right to try again or left to re-enter'**
  String get vAuthCancelledAmount;

  /// No description provided for @vEnterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter pin. Draw one digit at a time'**
  String get vEnterPin;

  /// No description provided for @vPayingFixedAmount.
  ///
  /// In en, this message translates to:
  /// **'You are paying {money} to {payee}.'**
  String vPayingFixedAmount(String money, String payee);

  /// No description provided for @vDigitEntered.
  ///
  /// In en, this message translates to:
  /// **'Digit {count} entered'**
  String vDigitEntered(int count);

  /// No description provided for @vPinProgress.
  ///
  /// In en, this message translates to:
  /// **'{entered} of {total} digits entered. Draw the next digit'**
  String vPinProgress(int entered, int total);

  /// No description provided for @vPinComplete.
  ///
  /// In en, this message translates to:
  /// **'Pin complete. Swipe right to confirm or left to re-enter'**
  String get vPinComplete;

  /// No description provided for @vPinCleared.
  ///
  /// In en, this message translates to:
  /// **'Pin cleared. Please enter again'**
  String get vPinCleared;

  /// No description provided for @vProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing your payment of {money} to {payee}. Please wait'**
  String vProcessing(String money, String payee);

  /// No description provided for @vProcessingWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait, your payment is processing'**
  String get vProcessingWait;

  /// No description provided for @vSuccess.
  ///
  /// In en, this message translates to:
  /// **'Payment of {money} to {payee} successful'**
  String vSuccess(String money, String payee);

  /// No description provided for @vFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment failed. {reason} Swipe right to try again, or swipe left to go home'**
  String vFailed(String reason);

  /// No description provided for @vVoicePayment.
  ///
  /// In en, this message translates to:
  /// **'Voice payment is coming soon. Swipe left to go back'**
  String get vVoicePayment;

  /// No description provided for @failureDeclined.
  ///
  /// In en, this message translates to:
  /// **'The payment was declined.'**
  String get failureDeclined;

  /// No description provided for @failureIncorrectPin.
  ///
  /// In en, this message translates to:
  /// **'The PIN was incorrect.'**
  String get failureIncorrectPin;

  /// No description provided for @failureNetwork.
  ///
  /// In en, this message translates to:
  /// **'There was a network problem.'**
  String get failureNetwork;

  /// No description provided for @failureTimeout.
  ///
  /// In en, this message translates to:
  /// **'The payment timed out.'**
  String get failureTimeout;

  /// No description provided for @failureUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get failureUnknown;

  /// No description provided for @footerRepeat.
  ///
  /// In en, this message translates to:
  /// **'Double tap anywhere to hear the instructions again'**
  String get footerRepeat;

  /// No description provided for @actionHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get actionHome;

  /// No description provided for @receiptTitle.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receiptTitle;

  /// No description provided for @receiptAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'Receipt. You paid {money} to {payee}. Swipe right to go home. Returning home automatically in {seconds} seconds.'**
  String receiptAnnouncement(String money, String payee, int seconds);

  /// No description provided for @receiptReturning.
  ///
  /// In en, this message translates to:
  /// **'Returning home in {seconds} seconds'**
  String receiptReturning(int seconds);

  /// No description provided for @labelStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get labelStatus;

  /// No description provided for @labelPaidTo.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get labelPaidTo;

  /// No description provided for @labelUpiId.
  ///
  /// In en, this message translates to:
  /// **'UPI ID'**
  String get labelUpiId;

  /// No description provided for @labelTxnId.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID'**
  String get labelTxnId;

  /// No description provided for @labelDate.
  ///
  /// In en, this message translates to:
  /// **'Date & time'**
  String get labelDate;

  /// No description provided for @statusSuccess.
  ///
  /// In en, this message translates to:
  /// **'Successful'**
  String get statusSuccess;

  /// No description provided for @spokenRupees.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} rupee} other{{count} rupees}}'**
  String spokenRupees(int count);

  /// No description provided for @spokenPaise.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} paisa} other{{count} paise}}'**
  String spokenPaise(int count);

  /// No description provided for @spokenRupeesAndPaise.
  ///
  /// In en, this message translates to:
  /// **'{rupees} and {paise}'**
  String spokenRupeesAndPaise(String rupees, String paise);
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture<AppStrings>(lookupAppStrings(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

AppStrings lookupAppStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppStringsEn();
  }

  throw FlutterError(
    'AppStrings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
