import 'dart:ui' as ui;

import 'package:zariya_contracts/zariya_contracts.dart';

/// MOCK: stands in for the ML team's digit classifier.
///
/// It does NOT look at the drawing. It returns the digits of [script] in order (cycling), so the
/// demo flow is predictable (e.g. "100": draw any three digits to get ₹100).
class MockDigitRecognizer extends DigitRecognizer {
  MockDigitRecognizer(this.script)
    : assert(RegExp(r'^\d+$').hasMatch(script), 'script must be digits');

  final String script;
  int _next = 0;

  @override
  Future<int?> recognize(ui.Image digitImage) async => int.parse(script[_next++ % script.length]);
}
