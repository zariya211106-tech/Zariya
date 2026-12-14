import 'payment.dart';
import 'pin_credential.dart';

/// Executes a payment. Implemented by the Payment team.
///
/// Return a [PaymentFailure] for expected failures rather than throwing. Anything thrown
/// is treated as [FailureCode.unknown]. The caller wipes [PinCredential] once the returned
/// future completes; do not keep a reference to it.
abstract interface class PaymentGateway {
  Future<PaymentResult> pay(PaymentRequest request, PinCredential credential);
}
