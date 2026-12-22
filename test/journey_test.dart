// Drives the real UI from splash to receipt with touches, as a user would. Only speech,
// fingerprint and vibration are faked.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zariya/app.dart';
import 'package:zariya/core/di/app_container.dart';
import 'package:zariya/core/security/biometric_gate.dart';
import 'package:zariya/core/ui/drawing_pad.dart';
import 'package:zariya/feature/entry/drawing_screen.dart';
import 'package:zariya/core/voice/prompts.dart';
import 'package:zariya/core/voice/voice_guide.dart';
import 'package:zariya/l10n/app_localizations.dart';
import 'package:zariya/mock/mock_digit_recognizer.dart';
import 'package:zariya/mock/mock_payment_gateway.dart';
import 'package:zariya/mock/mock_qr_scanner.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import 'fakes.dart';

const _confirmOrReenter = 'Swipe right to confirm or left to re-enter';

class FailingGateway implements PaymentGateway {
  @override
  Future<PaymentResult> pay(
    PaymentRequest request,
    PinCredential credential,
  ) async => const PaymentFailure(FailureCode.incorrectPin);
}

class NoPermissionScanner extends QrScanner {
  @override
  Future<bool> hasPermissions() async => false;
  @override
  Future<bool> requestPermissions() async => false;
  @override
  Widget buildPreview(BuildContext context) => const SizedBox();
  @override
  void start(QrScanListener listener) =>
      fail('must not start without permission');
  @override
  void stop() {}
}

class App {
  App(this.tester);

  final WidgetTester tester;
  final speech = FakeSpeechEngine();
  final haptics = FakeHaptics();
  late FakeBiometricGate biometric;

  String get lastSpoken => speech.spoken.last;

  Future<void> open({
    FakeBiometricGate? biometric,
    PaymentGateway gateway = const MockPaymentGateway(),
    QrScanner Function() scanner = MockQrScanner.new,
  }) async {
    await initializeDateFormatting();
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    this.biometric = biometric ?? FakeBiometricGate();
    final services = AppContainer(
      prompts: Prompts(lookupAppStrings(const Locale('en'))),
      voiceGuide: VoiceGuide(speech),
      biometric: this.biometric,
      haptics: haptics,
      paymentGateway: gateway,
      qrScannerFactory: scanner,
      digitRecognizerFactory: (field) =>
          MockDigitRecognizer(field == DigitField.amount ? '100' : '1234'),
    );
    await tester.pumpWidget(ZariyaApp(services: services));
    expect(find.text('Technology that listens before it sees'), findsOneWidget);
    await wait(3);
  }

  /// Lets time pass in small steps, so animations and timers run in their natural order.
  Future<void> wait(double seconds) async {
    for (var ms = 0; ms < seconds * 1000; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> _swipe(double dx, double fromX) async {
    final gesture = await tester.startGesture(Offset(fromX, 600));
    await gesture.moveBy(Offset(dx / 2, 5));
    await gesture.moveBy(Offset(dx / 2, 5));
    await gesture.up();
    await wait(0.6);
  }

  Future<void> swipeRight({double fromX = 200}) => _swipe(150, fromX);
  Future<void> swipeLeft() => _swipe(-150, 200);

  Future<void> swipeDown() async {
    final gesture = await tester.startGesture(const Offset(200, 350));
    await gesture.moveBy(const Offset(5, 80));
    await gesture.moveBy(const Offset(5, 80));
    await gesture.up();
    await wait(0.6);
  }

  Future<void> doubleTap() async {
    await tester.tapAt(const Offset(200, 500));
    await tester.tapAt(const Offset(200, 500));
    await tester.pump();
  }

  /// One touch that crosses [digit] of the invisible lines, as the user would: start above
  /// the first line and slide down past [digit] of them. For 0, a sideways slide that crosses
  /// none (it would be a swipe anywhere but on a drawing screen).
  Future<void> enterDigit(int digit) async {
    final pad = find.byType(DrawingPad);
    final topLeft = tester.getTopLeft(pad);
    final size = tester.getSize(pad);
    final gap = size.height / (DrawingScreenState.crossingLineCount + 1);
    final start = topLeft + Offset(size.width / 4, gap / 2);
    final gesture = await tester.startGesture(start);
    if (digit == 0) {
      await gesture.moveBy(Offset(size.width / 4, 0));
      await gesture.moveBy(Offset(size.width / 4, 0));
    } else {
      for (var i = 0; i < digit; i++) {
        await gesture.moveBy(Offset(0, gap));
      }
    }
    await gesture.up();
    await wait(0.8);
  }

  Future<void> enterDigits(String digits) async {
    for (final digit in digits.split('')) {
      await enterDigit(int.parse(digit));
    }
  }

  Future<void> goToAmount() async {
    await swipeRight();
    await wait(5);
    expect(find.text('Choose Input Method'), findsOneWidget);
    await swipeRight();
    await wait(4);
    expect(find.text('Amount Entry Screen'), findsOneWidget);
  }

  Future<void> goToPin() async {
    await goToAmount();
    await enterDigits('100');
    await wait(5);
    await swipeRight();
    expect(find.text('PIN Entry Screen'), findsOneWidget);
  }

  Future<void> pay() async {
    await enterDigits('1234');
    await swipeRight();
  }

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await wait(0.6);
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }
}

void main() {
  void journey(
    String name,
    Future<void> Function(App app) body, {
    TestVariant<Object?> variant = const DefaultTestVariant(),
  }) {
    testWidgets(name, variant: variant, (tester) async {
      final app = App(tester);
      await body(app);
      await app.close();
    });
  }

  journey('splash to receipt and home again', (app) async {
    await app.open();
    expect(app.speech.spoken, contains('Fingerprint required'));
    expect(
      app.lastSpoken,
      startsWith('Authentication successful. Swipe right to scan QR.'),
    );

    await app.goToAmount();
    expect(
      app.speech.spoken,
      contains('Opening scanner. Point your camera at the QR code'),
    );
    expect(
      app.lastSpoken,
      startsWith('You are paying Sharma General Store. Draw the amount'),
    );

    await app.enterDigit(1);
    expect(app.lastSpoken, 'Amount 1');
    await app.enterDigit(0);
    expect(
      find.text('Amount Entry Screen'),
      findsOneWidget,
      reason: 'strokes are not swipes',
    );
    await app.enterDigit(0);
    expect(app.lastSpoken, 'Amount 100');
    expect(find.text('₹ 100'), findsOneWidget);
    await app.wait(5);
    expect(app.lastSpoken, _confirmOrReenter);

    await app.swipeRight();
    expect(
      app.biometric.prompts,
      2,
      reason: 'fingerprint again before the PIN',
    );
    expect(app.lastSpoken, startsWith('Enter pin. Draw one digit at a time'));

    for (var i = 1; i <= 4; i++) {
      await app.enterDigit(i);
      expect(app.speech.spoken, contains('Digit $i entered'));
    }
    expect(find.text('●  ●  ●  ●'), findsOneWidget);
    await app.swipeRight();
    expect(
      app.lastSpoken,
      'Processing your payment of 100 rupees to Sharma General Store. Please wait',
    );

    await app.wait(2.5);
    expect(find.text('Payment Successful!'), findsOneWidget);
    expect(
      app.lastSpoken,
      'Payment of 100 rupees to Sharma General Store successful',
    );

    await app.wait(5);
    expect(find.text('₹100.00'), findsOneWidget);
    expect(find.text('sharmastore@mockupi'), findsOneWidget);
    expect(find.textContaining('Returning home in'), findsOneWidget);

    await app.wait(12);
    expect(find.text('Recent Activity'), findsOneWidget);
    expect(
      app.lastSpoken,
      'Swipe right to scan QR. Swipe left for voice payment',
    );
  });

  journey('after scanning, swipe down selects line drawing input', (app) async {
    await app.open();
    await app.swipeRight();
    await app.wait(5);
    expect(find.text('Choose Input Method'), findsOneWidget);
    expect(
      app.lastSpoken,
      contains('Swipe down to give input by drawing lines'),
    );
    await app.swipeDown();
    expect(find.text('Amount Entry Screen'), findsOneWidget);
    expect(
      find.text('One line is 1; add one turn per number. Tap for 0'),
      findsOneWidget,
    );
  });

  journey('the PIN is never spoken or shown', (app) async {
    await app.open();
    await app.goToPin();
    app.speech.spoken.clear();
    await app.enterDigit(7);
    expect(find.text('●  ○  ○  ○'), findsOneWidget);
    expect(app.speech.spoken, ['Digit 1 entered']);
    expect(
      app.tester.widget<DrawingPad>(find.byType(DrawingPad)).showInk,
      isFalse,
    );
  });

  journey('a wrong PIN can be retried', (app) async {
    await app.open(gateway: FailingGateway());
    await app.goToPin();
    await app.pay();
    await app.wait(2);
    expect(find.text('Payment Failed'), findsOneWidget);
    expect(
      app.lastSpoken,
      startsWith('Payment failed. The PIN was incorrect.'),
    );
    await app.swipeRight();
    expect(find.text('PIN Entry Screen'), findsOneWidget);
    expect(find.text('○  ○  ○  ○'), findsOneWidget);
  });

  journey('swipe left re-enters; a double tap does not lose the confirm step', (
    app,
  ) async {
    await app.open();
    await app.goToAmount();
    await app.enterDigit(5);
    await app.wait(5);
    await app.swipeLeft();
    expect(app.lastSpoken, 'Amount cleared. Draw the amount');
    expect(find.text('₹ 0'), findsOneWidget);

    await app.enterDigits('2');
    await app.doubleTap();
    expect(
      app.speech.spoken.last,
      'Amount 2',
      reason: 'the two taps are not two zeros',
    );
    expect(app.haptics.buzzes.last, 'confirm');
    await app.wait(5);
    expect(app.lastSpoken, _confirmOrReenter);
  });

  journey(
    'failed and cancelled fingerprints are spoken and keep the app locked',
    (app) async {
      final biometric = FakeBiometricGate([
        AuthOutcome.cancelled,
        AuthOutcome.succeeded,
      ])..failedAttempts = 1;
      await app.open(biometric: biometric);
      expect(
        app.speech.spoken,
        containsAllInOrder([
          'Fingerprint required',
          'Authentication failed',
          'Authentication cancelled. Swipe right to try again',
        ]),
      );
      await app.swipeRight();
      expect(app.lastSpoken, startsWith('Authentication successful.'));
      expect(
        find.text('Recent Activity'),
        findsOneWidget,
        reason: 'unlocking does not navigate',
      );
    },
  );

  journey('without a fingerprint the app says so and continues', (app) async {
    await app.open(biometric: FakeBiometricGate([AuthOutcome.unavailable]));
    expect(
      app.lastSpoken,
      startsWith('Fingerprint is not set up on this phone'),
    );
    await app.swipeLeft();
    expect(find.text('Voice payment is coming soon.'), findsOneWidget);
    await app.swipeRight();
    expect(app.haptics.buzzes.last, 'reject');
    await app.swipeLeft();
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  journey('camera permission refused is spoken, and swipe left goes back', (
    app,
  ) async {
    await app.open(scanner: NoPermissionScanner.new);
    await app.swipeRight();
    await app.wait(1);
    expect(app.lastSpoken, startsWith('Camera permission is needed'));
    await app.swipeLeft();
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  journey('a payment cannot be left midway; back steps through the rest', (
    app,
  ) async {
    await app.open();
    await app.goToPin();
    await app.systemBack();
    expect(app.lastSpoken, 'Amount 100. $_confirmOrReenter');
    await app.swipeRight();
    await app.pay();
    await app.systemBack();
    expect(find.text('Processing'), findsOneWidget);
    await app.wait(3);
    expect(find.text('Payment Successful!'), findsOneWidget);
  });

  journey('back on Home closes the app', (app) async {
    final calls = <String>[];
    app.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.zariya.app/platform'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    await app.open();
    await app.systemBack();
    expect(calls, ['closeApp']);
  });

  journey('going to the background and back announces the screen again', (
    app,
  ) async {
    await app.open();
    await app.goToAmount();
    app.speech.spoken.clear();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
    }
    await app.tester.pump();
    expect(app.speech.spoken, hasLength(1));
    expect(
      app.speech.spoken.single,
      startsWith('You are paying Sharma General Store. Draw the amount'),
    );
  });

  journey('on iPhone, a swipe from the left edge goes back while drawing', (
    app,
  ) async {
    await app.open();
    expect(app.speech.spoken, contains('Face ID or Touch ID required'));
    await app.goToAmount();
    await app.swipeRight(fromX: 100);
    expect(find.text('Amount Entry Screen'), findsOneWidget);
    await app.swipeRight(fromX: 5);
    expect(find.text('Amount Entry Screen'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
