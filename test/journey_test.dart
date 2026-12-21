// Drives the real UI from splash to receipt with touches, as a user would. Only speech,
// fingerprint and vibration are faked.
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zariya/app.dart';
import 'package:zariya/core/di/app_container.dart';
import 'package:zariya/core/security/biometric_gate.dart';
import 'package:zariya/core/ui/braille_digits.dart';
import 'package:zariya/core/ui/braille_pad.dart';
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
  Future<PaymentResult> pay(PaymentRequest request, PinCredential credential) async =>
      const PaymentFailure(FailureCode.incorrectPin);
}

class NoPermissionScanner extends QrScanner {
  @override
  Future<bool> hasPermissions() async => false;
  @override
  Future<bool> requestPermissions() async => false;
  @override
  Widget buildPreview(BuildContext context) => const SizedBox();
  @override
  void start(QrScanListener listener) => fail('must not start without permission');
  @override
  void stop() {}
}

class App {
  App(this.tester);

  final WidgetTester tester;
  final speech = FakeSpeechEngine();
  final haptics = FakeHaptics();
  late FakeBiometricGate biometric;
  late DigitInputMethod digitInput;

  String get lastSpoken => speech.spoken.last;

  Future<void> open({
    FakeBiometricGate? biometric,
    PaymentGateway gateway = const MockPaymentGateway(),
    QrScanner Function() scanner = MockQrScanner.new,
    DigitInputMethod digitInput = DigitInputMethod.lineCrossing,
  }) async {
    this.digitInput = digitInput;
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
      digitInput: digitInput,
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

  Future<void> doubleTap() async {
    await tester.tapAt(const Offset(200, 500));
    await tester.tapAt(const Offset(200, 500));
    await tester.pump();
  }

  /// Enters one digit with the app's input method.
  Future<void> enterDigit(int digit) => digitInput == DigitInputMethod.braille
      ? pressBraille(brailleDigitDots[digit]!)
      : crossLines(digit);

  /// One braille press: a finger on each of [dots], roughly where a user would put them.
  Future<void> pressBraille(Set<int> dots) {
    final pad = tester.getRect(find.byType(BraillePad));
    Offset spot(double x, double y) => pad.topLeft + Offset(pad.width * x, pad.height * y);
    return press([
      for (final dot in dots)
        switch (dot) {
          1 => spot(0.3, 0.35),
          2 => spot(0.3, 0.65),
          4 => spot(0.7, 0.35),
          _ => spot(0.7, 0.65),
        },
    ]);
  }

  /// Puts a finger down at each of [fingers], one just after another, then lifts them all.
  ///
  /// Touches are time-stamped (test touches otherwise all happen at time 0), so two presses in
  /// a row aren't mistaken for a double tap.
  Future<void> press(List<Offset> fingers) async {
    Duration now() => Duration(microseconds: clock.now().microsecondsSinceEpoch);
    final gestures = <TestGesture>[];
    for (final finger in fingers) {
      final gesture = await tester.createGesture();
      await gesture.down(finger, timeStamp: now());
      gestures.add(gesture);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 60));
    for (final gesture in gestures) {
      await gesture.up(timeStamp: now());
    }
    await wait(0.8);
  }

  /// One touch that crosses [digit] of the invisible lines, as the user would: start above
  /// the first line and slide down past [digit] of them. For 0, a sideways slide that crosses
  /// none (it would be a swipe anywhere but on a drawing screen).
  Future<void> crossLines(int digit) async {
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
    expect(app.lastSpoken, startsWith('Authentication successful. Swipe right to scan QR.'));

    await app.goToAmount();
    expect(app.speech.spoken, contains('Opening scanner. Point your camera at the QR code'));
    expect(app.lastSpoken, 'You are paying Sharma General Store. Draw the amount');

    await app.enterDigit(1);
    expect(app.lastSpoken, 'Amount 1');
    await app.enterDigit(0);
    expect(find.text('Amount Entry Screen'), findsOneWidget, reason: 'strokes are not swipes');
    await app.enterDigit(0);
    expect(app.lastSpoken, 'Amount 100');
    expect(find.text('₹ 100'), findsOneWidget);
    await app.wait(5);
    expect(app.lastSpoken, _confirmOrReenter);

    await app.swipeRight();
    expect(app.biometric.prompts, 2, reason: 'fingerprint again before the PIN');
    expect(app.lastSpoken, 'Enter pin. Draw one digit at a time');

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
    expect(app.lastSpoken, 'Payment of 100 rupees to Sharma General Store successful');

    await app.wait(5);
    expect(find.text('₹100.00'), findsOneWidget);
    expect(find.text('sharmastore@mockupi'), findsOneWidget);
    expect(find.textContaining('Returning home in'), findsOneWidget);

    await app.wait(12);
    expect(find.text('Recent Activity'), findsOneWidget);
    expect(app.lastSpoken, 'Swipe right to scan QR. Swipe left for voice payment');
  });

  journey('the PIN is never spoken or shown', (app) async {
    await app.open();
    await app.goToPin();
    app.speech.spoken.clear();
    await app.enterDigit(7);
    expect(find.text('●  ○  ○  ○'), findsOneWidget);
    expect(app.speech.spoken, ['Digit 1 entered']);
    expect(app.tester.widget<DrawingPad>(find.byType(DrawingPad)).showInk, isFalse);
  });

  journey('a wrong PIN can be retried', (app) async {
    await app.open(gateway: FailingGateway());
    await app.goToPin();
    await app.pay();
    await app.wait(2);
    expect(find.text('Payment Failed'), findsOneWidget);
    expect(app.lastSpoken, startsWith('Payment failed. The PIN was incorrect.'));
    await app.swipeRight();
    expect(find.text('PIN Entry Screen'), findsOneWidget);
    expect(find.text('○  ○  ○  ○'), findsOneWidget);
  });

  journey('swipe left re-enters; a double tap does not lose the confirm step', (app) async {
    await app.open();
    await app.goToAmount();
    await app.enterDigit(5);
    await app.wait(5);
    await app.swipeLeft();
    expect(app.lastSpoken, 'Amount cleared. Draw the amount');
    expect(find.text('₹ 0'), findsOneWidget);

    await app.enterDigits('2');
    await app.doubleTap();
    expect(app.speech.spoken.last, 'Amount 2', reason: 'the two taps are not two zeros');
    expect(app.haptics.buzzes.last, 'confirm');
    await app.wait(5);
    expect(app.lastSpoken, _confirmOrReenter);
  });

  journey('failed and cancelled fingerprints are spoken and keep the app locked', (app) async {
    final biometric = FakeBiometricGate([AuthOutcome.cancelled, AuthOutcome.succeeded])
      ..failedAttempts = 1;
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
    expect(find.text('Recent Activity'), findsOneWidget, reason: 'unlocking does not navigate');
  });

  journey('without a fingerprint the app says so and continues', (app) async {
    await app.open(biometric: FakeBiometricGate([AuthOutcome.unavailable]));
    expect(app.lastSpoken, startsWith('Fingerprint is not set up on this phone'));
    await app.swipeLeft();
    expect(find.text('Voice payment is coming soon.'), findsOneWidget);
    await app.swipeRight();
    expect(app.haptics.buzzes.last, 'reject');
    await app.swipeLeft();
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  journey('camera permission refused is spoken, and swipe left goes back', (app) async {
    await app.open(scanner: NoPermissionScanner.new);
    await app.swipeRight();
    await app.wait(1);
    expect(app.lastSpoken, startsWith('Camera permission is needed'));
    await app.swipeLeft();
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  journey('a payment cannot be left midway; back steps through the rest', (app) async {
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

  journey('going to the background and back announces the screen again', (app) async {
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
    expect(app.speech.spoken, ['You are paying Sharma General Store. Draw the amount']);
  });

  journey('on iPhone, a swipe from the left edge goes back while drawing', (app) async {
    await app.open();
    expect(app.speech.spoken, contains('Face ID or Touch ID required'));
    await app.goToAmount();
    await app.swipeRight(fromX: 100);
    expect(find.text('Amount Entry Screen'), findsOneWidget);
    await app.swipeRight(fromX: 5);
    expect(find.text('Amount Entry Screen'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  journey('direction strokes and dots enter an amount and a masked PIN', (app) async {
    await app.open(digitInput: DigitInputMethod.directionChanges);
    await app.goToAmount();

    Future<void> draw(int digit) async {
      final gesture = await app.tester.startGesture(const Offset(140, 450));
      for (var i = 0; i < digit; i++) {
        await gesture.moveBy(Offset(i.isEven ? 50 : -50, 0));
      }
      await gesture.up();
      await app.wait(0.6);
    }

    await draw(2);
    await app.doubleTap();
    await app.wait(0.6);
    expect(find.text('₹ 2'), findsOneWidget);
    await draw(0);
    expect(find.text('₹ 20'), findsOneWidget);
    await app.wait(5);
    await app.swipeRight();
    expect(app.tester.widget<DrawingPad>(find.byType(DrawingPad)).showInk, isFalse);
    for (final digit in [0, 1, 3, 9]) {
      await draw(digit);
    }
    expect(find.text('●  ●  ●  ●'), findsOneWidget);
    await app.swipeRight();
    await app.wait(2.5);
    expect(find.text('Payment Successful!'), findsOneWidget);
  });

  group('braille', () {
    const braille = DigitInputMethod.braille;

    journey('splash to receipt, entering digits in braille', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      expect(
        app.lastSpoken,
        'You are paying Sharma General Store. Enter the amount in braille, one digit at a time. '
        'Dots 1 and 2 are on the left half of the screen, dots 4 and 5 on the right',
      );
      expect(find.text("Braille: press all of a digit's dots at once"), findsOneWidget);

      await app.enterDigit(1);
      expect(app.lastSpoken, 'Amount 1');
      await app.enterDigit(0);
      await app.enterDigit(7);
      expect(app.lastSpoken, 'Amount 107');
      expect(find.text('₹ 107'), findsOneWidget);
      await app.wait(5);
      expect(app.lastSpoken, _confirmOrReenter);

      await app.swipeRight();
      expect(app.lastSpoken, 'Enter pin in braille, one digit at a time');
      for (var i = 1; i <= 4; i++) {
        await app.enterDigit(i + 5);
        expect(app.speech.spoken, contains('Digit $i entered'));
      }
      expect(find.text('●  ●  ●  ●'), findsOneWidget);
      await app.swipeRight();
      await app.wait(2.5);
      expect(find.text('Payment Successful!'), findsOneWidget);
    });

    journey('every digit can be entered', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      await app.enterDigits('123456');
      expect(find.text('₹ 123456'), findsOneWidget);
      await app.swipeLeft();
      expect(app.lastSpoken, 'Amount cleared. Enter the amount in braille');
      await app.enterDigits('789012');
      expect(find.text('₹ 789012'), findsOneWidget);
    });

    journey('each finger buzzes as it lands', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      app.haptics.buzzes.clear();
      await app.enterDigit(7); // all four dots
      expect(app.haptics.buzzes, List.filled(4, 'digitInput'));
    });

    journey('a pattern that is not a digit is spoken and not entered', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      await app.pressBraille({4, 5});
      expect(app.lastSpoken, 'That is not a braille number. Try again');
      await app.pressBraille({4}); // a quick one-finger tap, held back for a moment first
      expect(app.lastSpoken, 'That is not a braille number. Try again');
      expect(find.text('₹ 0'), findsOneWidget);
    });

    journey('dots are read from where the fingers are, not only the screen half', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      final pad = app.tester.getRect(find.byType(BraillePad));
      // Dots 1 and 2 (digit 2), both fingers in the top half of the screen.
      await app.press([
        pad.topLeft + Offset(pad.width * 0.25, pad.height * 0.15),
        pad.topLeft + Offset(pad.width * 0.3, pad.height * 0.4),
      ]);
      expect(app.lastSpoken, 'Amount 2');
    });

    journey('a double tap repeats the instructions and enters nothing', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      await app.enterDigit(1);
      await app.enterDigit(1); // with a pause, the same dot twice is "11"
      expect(app.lastSpoken, 'Amount 11');
      await app.doubleTap();
      await app.wait(1);
      expect(app.lastSpoken, 'Amount 11', reason: 'the instructions again');
      expect(find.text('₹ 11'), findsOneWidget);
      expect(app.speech.spoken, isNot(contains('That is not a braille number. Try again')));
    });

    journey('a slide is not a digit', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      final spoken = app.speech.spoken.length;
      final gesture = await app.tester.startGesture(const Offset(100, 300));
      await gesture.moveBy(const Offset(0, 60));
      await gesture.moveBy(const Offset(0, 60));
      await gesture.up();
      await app.wait(1);
      expect(app.speech.spoken.length, spoken);
      expect(find.text('₹ 0'), findsOneWidget);
    });

    journey('fingers are shown on the Amount screen but never on the PIN screen', (app) async {
      await app.open(digitInput: braille);
      await app.goToAmount();
      expect(app.tester.widget<BraillePad>(find.byType(BraillePad)).showTouches, isTrue);
      await app.enterDigits('100');
      await app.wait(5);
      await app.swipeRight();
      expect(find.text('PIN Entry Screen'), findsOneWidget);
      expect(app.tester.widget<BraillePad>(find.byType(BraillePad)).showTouches, isFalse);
      app.speech.spoken.clear();
      await app.enterDigit(9);
      expect(app.speech.spoken, ['Digit 1 entered'], reason: 'the PIN digit is never spoken');
    });
  });
}
