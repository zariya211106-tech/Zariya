import 'package:zariya_contracts/zariya_contracts.dart';
import 'package:flutter/foundation.dart';

import '../../mock/mock_digit_recognizer.dart';
import '../../mock/mock_payment_gateway.dart';
import '../../scanner/camera_qr_scanner.dart';
import '../../scanner/guided_android_qr_scanner.dart';
import '../gesture/haptics.dart';
import '../security/biometric_gate.dart';
import '../sos/sos_service.dart';
import '../voice/prompts.dart';
import '../voice/speech_engine.dart';
import '../voice/voice_guide.dart';

/// Which screen a digit recogniser is being created for. Real recognisers can ignore it.
enum DigitField { amount, pin }

/// The single place where services are wired together.
///
/// To plug in a real implementation, change ONLY the matching default below (e.g.
/// `(field) => TfliteDigitRecognizer()`). No screen code needs to change. Tests pass fakes to
/// the constructor.
class AppContainer {
  AppContainer({
    required this.prompts,
    VoiceGuide? voiceGuide,
    BiometricGate? biometric,
    SosService? sos,
    this.haptics = const Haptics(),
    this.qrScannerFactory = _qrScanner,
    this.digitRecognizerFactory = _digitRecognizer,
    this.paymentGateway = _paymentGateway,
  }) : voiceGuide = voiceGuide ?? VoiceGuide(FlutterTtsEngine()),
       biometric = biometric ?? BiometricGate.forPlatform(),
       sos = sos ?? SosService();

  // ---- Plug-in points ----

  /// The phone's camera, reading UPI QR codes. A fresh instance is created each time the scan screen starts.
  static QrScanner _qrScanner() => defaultTargetPlatform == TargetPlatform.android
      ? GuidedAndroidQrScanner()
      : CameraQrScanner();

  /// Legacy handwritten classifier hook. Amount and PIN screens now use line-crossing input;
  /// this factory remains available for experiments that restore an image-based recognizer.
  ///
  /// The mock does not read the drawing. It "recognises" a fixed sequence: any 3 drawn amount
  /// digits read as 1, 0, 0 (₹100); PIN digits read as 1, 2, 3, 4.
  static DigitRecognizer _digitRecognizer(DigitField field) =>
      MockDigitRecognizer(field == DigitField.amount ? '100' : '1234');

  /// Payment team: UPI payment execution.
  static const PaymentGateway _paymentGateway = MockPaymentGateway();

  // ---- Services ----

  final Prompts prompts;
  final VoiceGuide voiceGuide;
  final BiometricGate biometric;

  /// The hidden emergency alert (three taps, then hold).
  final SosService sos;
  final Haptics haptics;
  final QrScanner Function() qrScannerFactory;
  final DigitRecognizer Function(DigitField field) digitRecognizerFactory;
  final PaymentGateway paymentGateway;
}
