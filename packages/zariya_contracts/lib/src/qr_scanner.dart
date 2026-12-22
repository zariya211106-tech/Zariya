import 'package:flutter/widgets.dart';

import 'payment.dart';

/// QR detection service. Implemented by the ML team.
///
/// The scan screen creates a fresh instance each time it becomes visible, calls [start] when
/// the screen is shown and [stop] when it is hidden. While scanning, [buildPreview] fills the
/// screen behind the viewfinder frame.
abstract class QrScanner {
  /// True when a native scanner activity temporarily covers Flutter without ending the scan.
  bool get retainsSessionWhenHostPauses => false;

  /// True when the scanner speaks its own instructions, e.g. a native camera screen that
  /// covers Flutter (which can't speak while it is hidden). The scan screen then stays quiet and
  /// hands its sentences over in [speech] instead.
  bool get speaksInstructions => false;

  /// What a scanner that [speaksInstructions] says. Set before [start].
  ScannerSpeech speech = const ScannerSpeech();

  /// Whether every permission the scanner needs (e.g. camera) is already granted.
  Future<bool> hasPermissions() async => true;

  /// Ask the user for the missing permissions. Returns true if all were granted.
  Future<bool> requestPermissions() async => true;

  /// The camera preview.
  Widget buildPreview(BuildContext context);

  void start(QrScanListener listener);

  /// Must be safe to call twice, and must release the camera.
  void stop();
}

abstract class QrScanListener {
  /// Positioning guidance for the user. The Base App turns this into speech (throttled, and
  /// never talking over screen instructions).
  void onHint(ScanHint hint) {}

  /// A valid payment QR was decoded. The screen stops the scanner and moves on.
  void onPayeeDetected(Payee payee);

  void onScanError(ScanError error) {}
}

/// Mirrors the guidance instructions the ML pipeline already produces.
enum ScanHint { moveLeft, moveRight, moveUp, moveDown, moveCloser, moveBack, holdSteady, notFound }

enum ScanError {
  cameraUnavailable,
  cancelled,

  /// For scanners that ask for the camera in [QrScanner.start] rather than in
  /// [QrScanner.requestPermissions].
  permissionDenied,

  /// A QR code was read but it is not a UPI payment code.
  invalidQr,
}

/// Sentences for scanners that speak for themselves (see [QrScanner.speaksInstructions]).
class ScannerSpeech {
  const ScannerSpeech({this.intro = '', this.notPaymentQr = ''});

  /// Spoken once the camera is ready, e.g. "Point your camera at the QR code".
  final String intro;

  /// Spoken (and scanning goes on) when a QR code that is not a UPI payment code is read.
  final String notPaymentQr;
}
