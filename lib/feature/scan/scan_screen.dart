import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/scan_frame_overlay.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';
import '../../scanner/upi_qr.dart';

/// Full-screen scanner (dark mask + white frame). This screen owns only the UI, permissions and
/// voice; detection itself is entirely inside the [QrScanner] plug-in.
class ScanScreen extends ZariyaScreen {
  const ScanScreen({super.key, required super.services, required super.flow});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ZariyaScreenState<ScanScreen> implements QrScanListener {
  /// The running scanner, or null when not scanning.
  QrScanner? _scanner;

  /// The scanner about to start. Made before the screen announces itself, to learn whether
  /// it speaks for itself ([QrScanner.speaksInstructions]).
  QrScanner? _next;
  bool _askingPermission = false;
  bool _permissionDenied = false;
  bool _invalidQrRetryPending = false;
  Timer? _invalidQrRetryTimer;

  @override
  String announcement() => _permissionDenied ? prompts.scanPermissionNeeded() : prompts.scan();

  @override
  ScreenAction get leftAction => flow.back;

  @override
  void onResume() {
    if (_scanner == null) _next ??= services.qrScannerFactory();
    super.onResume();
    if (_invalidQrRetryPending) {
      _scheduleInvalidQrRetry();
    } else {
      unawaited(_startScanning());
    }
  }

  @override
  void onPause() {
    if (!(_scanner?.retainsSessionWhenHostPauses ?? false)) {
      _scanner?.stop();
      _scanner = null;
    }
  }

  @override
  void dispose() {
    _invalidQrRetryTimer?.cancel();
    _scanner?.stop(); // the app is closing: release the camera
    super.dispose();
  }

  /// Quiet when the scanner speaks the instructions itself, unless asked to repeat them or the
  /// camera can't open.
  @override
  void announce({bool force = false}) {
    final scannerSpeaks = (_scanner ?? _next)?.speaksInstructions ?? false;
    if (scannerSpeaks && !force && !_permissionDenied) return;
    super.announce(force: force);
  }

  void _scheduleInvalidQrRetry() {
    if (_invalidQrRetryTimer != null) return;
    // Let Android finish closing the previous camera activity and restore its host first.
    _invalidQrRetryTimer = Timer(const Duration(milliseconds: 500), () {
      _invalidQrRetryTimer = null;
      if (!mounted || !isResumed) return; // onResume will schedule it again
      _invalidQrRetryPending = false;
      unawaited(_startScanning());
    });
  }

  Future<void> _startScanning() async {
    if (_askingPermission) return;
    final scanner = _next ?? services.qrScannerFactory();
    _next = null;
    scanner.speech = ScannerSpeech(intro: prompts.scan(), notPaymentQr: prompts.notPaymentQr());
    if (!await scanner.hasPermissions()) {
      if (_permissionDenied || !isResumed) return;
      _askingPermission = true;
      final granted = await scanner.requestPermissions();
      _askingPermission = false;
      if (!mounted) return;
      if (!granted) {
        _permissionDenied = true;
        if (isResumed) voice.say(prompts.scanPermissionNeeded());
        return;
      }
    }
    if (!mounted || !isResumed || _scanner != null) return;
    _permissionDenied = false;
    setState(() => _scanner = scanner);
    scanner.start(this);
  }

  @override
  void onHint(ScanHint hint) {
    if (_scanner != null) voice.hint(prompts.hint(hint));
  }

  @override
  void onPayeeDetected(Payee payee) {
    if (_scanner == null) return;
    services.haptics.confirm();
    // A QR code that carries the amount goes straight to the PIN. Leaving stops the scanner.
    flow.onPayeeScanned(payee, amount: upiQrAmount(payee.rawQr));
  }

  @override
  void onScanError(ScanError error) {
    if (_scanner != null) voice.say(prompts.scanError(error));
    if (error == ScanError.cancelled) flow.back();
    if (error == ScanError.invalidQr && mounted) {
      // The Android scanner is a one-shot activity. It has already closed after decoding this
      // QR, so retrying on this screen must create a new scanner (and camera activity). Defer
      // relaunch until the host has resumed and Android has released the previous camera.
      _scanner?.stop();
      setState(() => _scanner = null);
      _invalidQrRetryPending = true;
      if (isResumed) _scheduleInvalidQrRetry();
    }
  }

  @override
  Widget build(BuildContext context) => ZariyaBackground(
    safeArea: false,
    child: Stack(
      fit: StackFit.expand,
      children: [?_scanner?.buildPreview(context), const ScanFrameOverlay()],
    ),
  );
}
