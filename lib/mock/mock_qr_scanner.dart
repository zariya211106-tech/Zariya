import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

/// MOCK: stands in for the ML team's QR detector.
/// Shows a placeholder instead of a camera and "detects" a fixed merchant after a delay.
class MockQrScanner extends QrScanner {
  MockQrScanner({this.detectAfter = const Duration(seconds: 4), this.payee = demoPayee});

  static const demoPayee = Payee(
    vpa: 'sharmastore@mockupi',
    name: 'Sharma General Store',
    rawQr: 'upi://pay?pa=sharmastore@mockupi&pn=Sharma%20General%20Store',
  );

  final Duration detectAfter;
  final Payee payee;
  Timer? _timer;

  @override
  Widget buildPreview(BuildContext context) => const ExcludeSemantics(
    child: Center(
      child: Text(
        'MOCK CAMERA\nQR detection plugs in here',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0x96FFFFFF), fontSize: 14),
      ),
    ),
  );

  @override
  void start(QrScanListener listener) {
    stop();
    _timer = Timer(detectAfter, () => listener.onPayeeDetected(payee));
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
