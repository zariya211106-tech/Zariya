import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/flow/payment_flow.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

class FakeGateway implements PaymentGateway {
  FakeGateway(this.outcome);

  final PaymentResult Function(PaymentRequest request) outcome;
  int calls = 0;

  @override
  Future<PaymentResult> pay(PaymentRequest request, PinCredential credential) async {
    calls++;
    await Future<void>.delayed(const Duration(seconds: 1));
    return outcome(request);
  }
}

PaymentResult success(PaymentRequest r) => PaymentSuccess(
  transactionId: 'TXN1',
  payee: r.payee,
  amount: r.amount,
  completedAt: DateTime(2026),
);

void main() {
  const payee = Payee(vpa: 'shop@test', name: 'Test Shop');
  final hundred = Money.ofRupees(100);
  late FakeGateway succeed;

  setUp(() => succeed = FakeGateway(success));

  PinCredential pin() => PinCredential('1234'.codeUnits);

  PaymentFlow unlockedFlow([PaymentGateway? gateway]) {
    final flow = PaymentFlow(gateway ?? succeed);
    expect(flow.unlockApp(), isTrue);
    return flow;
  }

  PaymentFlow flowAtPin([PaymentGateway? gateway]) {
    final flow = unlockedFlow(gateway);
    expect(flow.openScanner(), isTrue);
    expect(flow.onPayeeScanned(payee), isTrue);
    expect(flow.confirmAmount(hundred), isTrue);
    return flow;
  }

  void waitForGateway(FakeAsync async) => async.elapse(const Duration(seconds: 2));

  test('app starts locked and cannot leave home until unlocked', () {
    final flow = PaymentFlow(succeed);
    expect(flow.current.appUnlocked, isFalse);
    expect(flow.openScanner(), isFalse);
    expect(flow.openVoicePayment(), isFalse);
    expect(flow.current.screen, Screen.home);

    expect(flow.unlockApp(), isTrue);
    expect(flow.unlockApp(), isFalse, reason: 'unlocking twice is a no-op');
    expect(flow.openScanner(), isTrue);
  });

  test('happy path goes Home - Scan - Amount - Pin - Processing - Success - Receipt - Home', () {
    fakeAsync((async) {
      final flow = unlockedFlow();
      flow.openScanner();
      expect(flow.current.screen, Screen.scan);
      flow.onPayeeScanned(payee);
      expect(flow.current.screen, Screen.amount);
      flow.confirmAmount(hundred);
      expect(flow.current.screen, Screen.pin);

      final credential = pin();
      expect(flow.submitPin(credential), isTrue);
      expect(flow.current.screen, Screen.processing);

      waitForGateway(async);
      expect(
        flow.current.screen,
        Screen.processing,
        reason: 'stays on Processing until its message has been spoken',
      );
      flow.onProcessingAnnounced();
      expect(flow.current.screen, Screen.success);
      final result = flow.current.result! as PaymentSuccess;
      expect(result.amount, hundred);
      expect(result.payee, payee);
      expect(credential.isWiped, isTrue, reason: 'PIN must be wiped after payment');

      expect(flow.showReceipt(), isTrue);
      expect(flow.current.screen, Screen.receipt);
      expect(flow.goHome(), isTrue);
      expect(
        flow.current,
        const FlowState(appUnlocked: true),
        reason: 'home again, still unlocked, payment data cleared',
      );
    });
  });

  test('zero amount is rejected', () {
    final flow = unlockedFlow()
      ..openScanner()
      ..onPayeeScanned(payee);
    expect(flow.confirmAmount(Money(0)), isFalse);
    expect(flow.current.screen, Screen.amount);
  });

  test('events from the wrong screen are ignored', () {
    final flow = unlockedFlow();
    expect(flow.onPayeeScanned(payee), isFalse);
    expect(flow.confirmAmount(hundred), isFalse);
    expect(flow.submitPin(pin()), isFalse);
    expect(flow.showReceipt(), isFalse);
    expect(flow.current.screen, Screen.home);
  });

  test('double submit only pays once', () {
    fakeAsync((async) {
      final flow = flowAtPin();
      expect(flow.submitPin(pin()), isTrue);
      expect(flow.submitPin(pin()), isFalse);
      waitForGateway(async);
      expect(succeed.calls, 1);
    });
  });

  test('declined payment goes to Failed and retry returns to Pin', () {
    fakeAsync((async) {
      final flow = flowAtPin(FakeGateway((_) => const PaymentFailure(FailureCode.declined)))
        ..submitPin(pin())
        ..onProcessingAnnounced();
      waitForGateway(async);
      expect(flow.current.screen, Screen.failed);
      expect(flow.retryPin(), isTrue);
      expect(flow.current.screen, Screen.pin);
      expect(flow.current.result, isNull);
      expect(flow.current.amount, hundred);
    });
  });

  test('gateway exception becomes an unknown failure and still wipes the PIN', () {
    fakeAsync((async) {
      final credential = pin();
      final flow = flowAtPin(FakeGateway((_) => throw StateError('boom')))
        ..submitPin(credential)
        ..onProcessingAnnounced();
      waitForGateway(async);
      expect(flow.current.screen, Screen.failed);
      expect((flow.current.result! as PaymentFailure).code, FailureCode.unknown);
      expect(credential.isWiped, isTrue);
    });
  });

  test('cannot leave while processing', () {
    fakeAsync((async) {
      final flow = flowAtPin()..submitPin(pin());
      expect(flow.back(), isTrue);
      expect(flow.goHome(), isFalse);
      expect(flow.current.screen, Screen.processing);
      waitForGateway(async);
      flow.onProcessingAnnounced();
      expect(flow.current.screen, Screen.success);
    });
  });

  test('if the processing message finishes first, the result shows as soon as it arrives', () {
    fakeAsync((async) {
      final flow = flowAtPin()
        ..submitPin(pin())
        ..onProcessingAnnounced();
      expect(flow.current.screen, Screen.processing, reason: 'no result yet');
      waitForGateway(async);
      expect(flow.current.screen, Screen.success);
    });
  });

  test('a retried payment waits for the processing message again', () {
    fakeAsync((async) {
      var attempt = 0;
      final gateway = FakeGateway(
        (r) => ++attempt == 1 ? const PaymentFailure(FailureCode.network) : success(r),
      );
      final flow = flowAtPin(gateway)
        ..submitPin(pin())
        ..onProcessingAnnounced();
      waitForGateway(async);
      expect(flow.current.screen, Screen.failed);

      flow
        ..retryPin()
        ..submitPin(pin());
      waitForGateway(async);
      expect(flow.current.screen, Screen.processing);
      flow.onProcessingAnnounced();
      expect(flow.current.screen, Screen.success);
    });
  });

  test('back navigation steps through the journey', () {
    final flow = flowAtPin()..back();
    expect(flow.current.screen, Screen.amount);
    expect(flow.current.amount, hundred, reason: 'amount is kept when going back from PIN');
    flow.back();
    expect(flow.current.screen, Screen.scan);
    expect(flow.current.payee, isNull);
    flow.back();
    expect(flow.current.screen, Screen.home);
    expect(flow.current.appUnlocked, isTrue, reason: 'still unlocked after going back home');
    expect(flow.back(), isFalse, reason: 'back on HOME is left to the system');
  });

  test('voice payment placeholder goes back home', () {
    final flow = unlockedFlow();
    expect(flow.openVoicePayment(), isTrue);
    expect(flow.current.screen, Screen.voicePayment);
    flow.back();
    expect(flow.current.screen, Screen.home);
  });

  test('a QR code that carries the amount goes straight to the PIN', () {
    final flow = unlockedFlow();
    flow.openScanner();
    expect(flow.onPayeeScanned(payee, amount: Money.ofRupees(10000)), isTrue);
    expect(flow.current.screen, Screen.pin);
    expect(flow.current.amount, Money.ofRupees(10000));
    expect(flow.current.amountFromQr, isTrue);

    // That amount can't be changed: back returns to the scanner, not the Amount screen.
    flow.back();
    expect(flow.current.screen, Screen.scan);
    expect(flow.current.amount, isNull);
  });

  test('a retried PIN still belongs to the QR amount', () {
    fakeAsync((async) {
      final flow = unlockedFlow(FakeGateway((_) => const PaymentFailure(FailureCode.incorrectPin)));
      flow.openScanner();
      flow.onPayeeScanned(payee, amount: hundred);
      flow.submitPin(pin());
      flow.onProcessingAnnounced();
      waitForGateway(async);
      expect(flow.current.screen, Screen.failed);
      expect(flow.retryPin(), isTrue);
      expect(flow.current.amountFromQr, isTrue);
    });
  });
}
