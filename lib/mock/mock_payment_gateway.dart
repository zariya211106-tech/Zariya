import 'dart:math';

import 'package:zariya_contracts/zariya_contracts.dart';

/// MOCK: stands in for the Payment team's UPI integration.
/// Waits a moment (so the Processing screen is visible) and always succeeds.
class MockPaymentGateway implements PaymentGateway {
  const MockPaymentGateway({this.latency = const Duration(milliseconds: 2500)});

  final Duration latency;

  @override
  Future<PaymentResult> pay(PaymentRequest request, PinCredential credential) async {
    await Future<void>.delayed(latency);
    final random = Random();
    return PaymentSuccess(
      transactionId: 'NXS${List.generate(9, (_) => random.nextInt(10)).join()}',
      payee: request.payee,
      amount: request.amount,
      completedAt: DateTime.now(),
    );
  }
}
