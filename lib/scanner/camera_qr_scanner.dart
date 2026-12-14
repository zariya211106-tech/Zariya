import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import 'upi_qr.dart';

/// The phone's back camera, reading UPI payment QR codes.
///
/// Starting the camera also asks for the camera permission, so the permission methods of
/// [QrScanner] are not needed; a refusal is reported as [ScanError.permissionDenied].
class CameraQrScanner extends QrScanner {
  /// "This is not a payment QR code…" takes about this long to say. The camera reports the same
  /// code several times a second, and each report would otherwise cut the sentence off.
  static const _invalidQrGap = Duration(seconds: 6);

  final _controller = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
  );
  StreamSubscription<BarcodeCapture>? _codes;

  /// Null when not scanning.
  QrScanListener? _listener;
  DateTime _lastInvalidAt = DateTime(0);
  bool _stopped = false;

  /// The key makes a new scanner get a new preview: the widget never changes its controller.
  @override
  Widget buildPreview(BuildContext context) => ExcludeSemantics(
    child: MobileScanner(key: ObjectKey(_controller), controller: _controller),
  );

  @override
  void start(QrScanListener listener) {
    if (_stopped || _listener != null) return;
    _listener = listener;
    _codes = _controller.barcodes.listen(
      (capture) => onCodes([for (final code in capture.barcodes) ?code.rawValue]),
      onError: (Object e) => debugPrint('QR scanner: $e'), // one bad frame; keep scanning
    );
    unawaited(_startCamera());
  }

  Future<void> _startCamera() async {
    MobileScannerException? error;
    try {
      await _controller.start();
      if (!_stopped) error = _controller.value.error;
    } on MobileScannerException catch (e) {
      error = e;
    }
    if (error == null) return;
    debugPrint('QR scanner: $error');
    // Null if the user has already left the screen.
    _listener?.onScanError(
      error.errorCode == MobileScannerErrorCode.permissionDenied
          ? ScanError.permissionDenied
          : ScanError.cameraUnavailable,
    );
  }

  /// Handles the text of every QR code in one camera picture.
  @visibleForTesting
  void onCodes(List<String> codes) {
    final listener = _listener;
    if (listener == null || codes.isEmpty) return;
    for (final code in codes) {
      final payee = parseUpiQr(code);
      if (payee != null) {
        _listener = null; // report one payee only
        listener.onPayeeDetected(payee);
        return;
      }
    }
    final now = clock.now();
    if (now.difference(_lastInvalidAt) < _invalidQrGap) return;
    _lastInvalidAt = now;
    listener.onScanError(ScanError.invalidQr);
  }

  @override
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _listener = null;
    unawaited(_codes?.cancel());
    unawaited(_controller.dispose()); // releases the camera, even if it is still starting
  }
}
