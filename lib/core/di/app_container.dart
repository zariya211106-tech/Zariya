import 'package:zariya_contracts/zariya_contracts.dart';

import '../../mock/mock_digit_recognizer.dart';
import '../../mock/mock_payment_gateway.dart';
import '../../scanner/camera_qr_scanner.dart';
import '../gesture/haptics.dart';
import '../security/biometric_gate.dart';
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
    this.haptics = const Haptics(),
    this.qrScannerFactory = _qrScanner,
    this.digitRecognizerFactory = _digitRecognizer,
    this.paymentGateway = _paymentGateway,
  }) : voiceGuide = voiceGuide ?? VoiceGuide(FlutterTtsEngine()),
       biometric = biometric ?? BiometricGate.forPlatform();

  // ---- Plug-in points (digits and payment are mocks until those services are ready) ----

  /// The phone's camera, reading UPI QR codes. A fresh instance is created each time the scan screen starts.
  static QrScanner _qrScanner() => CameraQrScanner();

  /// ML team: handwritten digit recognition for the Amount and PIN drawing screens.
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
  final Haptics haptics;
  final QrScanner Function() qrScannerFactory;
  final DigitRecognizer Function(DigitField field) digitRecognizerFactory;
  final PaymentGateway paymentGateway;
}
