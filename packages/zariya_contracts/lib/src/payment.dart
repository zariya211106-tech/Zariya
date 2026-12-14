import 'package:flutter/foundation.dart';

import 'money.dart';

/// Who is being paid. Produced by the QR scanner (or, later, voice payment).
@immutable
class Payee {
  const Payee({required this.vpa, required this.name, this.rawQr});

  /// UPI virtual payment address, e.g. "shop@bank".
  final String vpa;

  /// Human-readable name that is shown and spoken to the user.
  final String name;

  /// The raw QR payload (e.g. a `upi://pay?...` URI), if the payee came from a QR code.
  final String? rawQr;

  @override
  bool operator ==(Object other) =>
      other is Payee && other.vpa == vpa && other.name == name && other.rawQr == rawQr;

  @override
  int get hashCode => Object.hash(vpa, name, rawQr);
}

@immutable
class PaymentRequest {
  const PaymentRequest({required this.payee, required this.amount, this.note});

  final Payee payee;
  final Money amount;
  final String? note;
}

@immutable
sealed class PaymentResult {
  const PaymentResult();
}

class PaymentSuccess extends PaymentResult {
  const PaymentSuccess({
    required this.transactionId,
    required this.payee,
    required this.amount,
    required this.completedAt,
  });

  final String transactionId;
  final Payee payee;
  final Money amount;
  final DateTime completedAt;
}

class PaymentFailure extends PaymentResult {
  const PaymentFailure(this.code, {this.detail});

  final FailureCode code;

  /// Optional technical detail for logs. Never spoken to the user.
  final String? detail;
}

/// Failure categories. The Base App maps each one to a spoken, user-friendly message.
enum FailureCode { declined, incorrectPin, network, timeout, unknown }
