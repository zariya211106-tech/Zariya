import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/scan_frame_overlay.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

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
  bool _askingPermission = false;
  bool _permissionDenied = false;

  @override
  String announcement() => _permissionDenied ? prompts.scanPermissionNeeded() : prompts.scan();

  @override
  ScreenAction get leftAction => flow.back;

  @override
  void onResume() {
    super.onResume();
    unawaited(_startScanning());
  }

  @override
  void onPause() {
    _scanner?.stop();
    _scanner = null;
  }

  @override
  void dispose() {
    _scanner?.stop(); // the app is closing: release the camera
    super.dispose();
  }

  Future<void> _startScanning() async {
    if (_askingPermission) return;
    final scanner = services.qrScannerFactory();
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
    flow.onPayeeScanned(payee); // leaving this screen stops the scanner
  }

  @override
  void onScanError(ScanError error) {
    if (_scanner != null) voice.say(prompts.scanError(error));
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
