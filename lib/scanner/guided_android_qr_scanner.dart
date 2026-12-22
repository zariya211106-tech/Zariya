import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import 'upi_qr.dart';

/// Android adapter for the original CameraX + ONNX localization + ML Kit scanner.
/// The camera preview is hosted by GuidedScanActivity; Flutter retains this listener while
/// that activity is on top and receives the single scan result when it returns.
class GuidedAndroidQrScanner extends QrScanner {
  static const _channel = MethodChannel('com.zariya.app/scanner');

  QrScanListener? _listener;
  bool _started = false;
  bool _stopped = false;

  @override
  bool get retainsSessionWhenHostPauses => true;

  /// The native screen speaks the intro and "not a payment QR" itself: Flutter's own speech
  /// would be cut off the moment that screen covers it.
  @override
  bool get speaksInstructions => true;

  @override
  Widget buildPreview(BuildContext context) => const ColoredBox(
    color: Color(0xFF080B14),
    child: Center(
      child: Text(
        'Opening guided camera scanner…',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xBFFFFFFF), fontSize: 18),
      ),
    ),
  );

  @override
  void start(QrScanListener listener) {
    if (_started || _stopped) return;
    _started = true;
    _listener = listener;
    _channel.setMethodCallHandler(_handleNativeCall);
    _channel.invokeMethod<void>('startGuidedScan', {
      'intro': speech.intro,
      'notPaymentQr': speech.notPaymentQr,
    }).catchError((Object error) {
      _listener?.onScanError(ScanError.cameraUnavailable);
    });
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    debugPrint('Guided QR handoff: ${call.method}');
    if (call.method == 'guidedScanCancelled') {
      _listener?.onScanError(ScanError.cancelled);
      return;
    }
    if (call.method != 'guidedScanResult' || _listener == null) return;
    final payload = Map<Object?, Object?>.from(call.arguments as Map);
    final raw = payload['qr'] as String?;
    if (raw == null) {
      debugPrint('Guided QR handoff: result had no QR payload');
      _listener?.onScanError(ScanError.invalidQr);
      return;
    }
    final payee = parseUpiQr(raw);
    if (payee == null) {
      debugPrint(
        'Guided QR handoff: received ${raw.length} characters; not accepted as UPI payee data',
      );
      _listener?.onScanError(ScanError.invalidQr);
      return;
    }
    debugPrint('Guided QR handoff: accepted UPI payee data');
    final nativeName = (payload['merchantName'] as String?)?.trim();
    final resolved = nativeName == null || nativeName.isEmpty
        ? payee
        : Payee(vpa: payee.vpa, name: nativeName, rawQr: payee.rawQr);
    final listener = _listener;
    _listener = null;
    listener?.onPayeeDetected(resolved);
  }

  @override
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _listener = null;
    _channel.setMethodCallHandler(null);
  }
}
