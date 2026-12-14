import 'dart:typed_data';

/// The UPI PIN digits the user drew, handed to the PaymentGateway.
///
/// Holds a private copy of the digits as bytes (ASCII '0'..'9'), never a String, so it can
/// be wiped. The Base App wipes it as soon as the payment attempt ends.
class PinCredential {
  PinCredential(List<int> asciiDigits) : _digits = Uint8List.fromList(asciiDigits);

  final Uint8List _digits;

  int get length => _digits.length;

  /// Gives temporary access to the digits, e.g. to encrypt them. Do not keep a reference
  /// to the list, and do not turn it into a String.
  T withDigits<T>(T Function(Uint8List asciiDigits) block) => block(_digits);

  void wipe() => _digits.fillRange(0, _digits.length, 0);

  bool get isWiped => _digits.every((d) => d == 0);
}
