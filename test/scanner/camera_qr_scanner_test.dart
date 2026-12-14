import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:zariya/scanner/camera_qr_scanner.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

class _Listener extends QrScanListener {
  final payees = <String>[];
  final errors = <ScanError>[];

  @override
  void onPayeeDetected(Payee payee) => payees.add(payee.vpa);
  @override
  void onScanError(ScanError error) => errors.add(error);
}

void main() {
  const channel = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
  late bool granted;
  late bool hasCamera;
  late List<String> calls;

  setUp(() {
    MobileScannerController.resetPlatformSessionOwner();
    granted = hasCamera = true;
    calls = [];
    final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    for (final name in ['event', 'deviceOrientation']) {
      messenger.setMockStreamHandler(
        EventChannel('dev.steenbakker.mobile_scanner/scanner/$name'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    }
    // The phone's side of the camera plug-in.
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'state' => granted ? 1 : 2,
        'request' => granted,
        'start' when !hasCamera => throw PlatformException(code: 'MOBILE_SCANNER_NO_CAMERA_ERROR'),
        'start' => {
          'textureId': 1,
          'size': {'width': 480.0, 'height': 640.0},
          'numberOfCameras': 2,
          'currentTorchState': 0,
          'cameraDirection': 1,
          'sensorOrientation': 90,
          'handlesCropAndRotation': true,
          'naturalDeviceOrientation': 'PORTRAIT_UP',
          'initialDeviceOrientation': 'PORTRAIT_UP',
        },
        _ => null,
      };
    });
  });

  Future<void> show(WidgetTester tester, CameraQrScanner scanner, _Listener listener) async {
    scanner.start(listener);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: scanner.buildPreview),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  testWidgets('opens the camera, shows its picture, and releases it', (tester) async {
    final listener = _Listener();
    final scanner = CameraQrScanner();
    await show(tester, scanner, listener);
    expect(calls, contains('start'));
    expect(find.byType(Texture), findsOneWidget);
    expect(listener.errors, isEmpty);

    calls.clear();
    await tester.pumpWidget(const SizedBox());
    scanner
      ..stop()
      ..stop();
    await tester.pump();
    expect(calls, contains('stop'));
  });

  testWidgets('a second scanner gets its own working preview', (tester) async {
    final first = CameraQrScanner();
    await show(tester, first, _Listener());
    first.stop();
    final second = CameraQrScanner();
    await show(tester, second, _Listener());
    expect(find.byType(Texture), findsOneWidget);
    second.stop();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a refused permission is reported', (tester) async {
    granted = false;
    final listener = _Listener();
    final scanner = CameraQrScanner();
    await show(tester, scanner, listener);
    expect(listener.errors, [ScanError.permissionDenied]);
    scanner.stop();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a missing camera is reported', (tester) async {
    hasCamera = false;
    final listener = _Listener();
    final scanner = CameraQrScanner();
    await show(tester, scanner, listener);
    expect(listener.errors, [ScanError.cameraUnavailable]);
    scanner.stop();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving before the camera has started is silent', (tester) async {
    granted = false;
    final listener = _Listener();
    final scanner = CameraQrScanner()..start(listener);
    scanner.stop();
    await tester.pump(const Duration(seconds: 1));
    expect(listener.errors, isEmpty);
  });

  test('reports one payee, and other codes only now and then', () {
    fakeAsync((async) {
      final listener = _Listener();
      final scanner = CameraQrScanner()..start(listener);
      for (var i = 0; i < 20; i++) {
        scanner.onCodes(['https://example.com']);
        async.elapse(const Duration(milliseconds: 250));
      }
      expect(listener.errors.where((e) => e == ScanError.invalidQr), hasLength(1));
      async.elapse(const Duration(seconds: 2));
      scanner.onCodes(['https://example.com']);
      expect(listener.errors.where((e) => e == ScanError.invalidQr), hasLength(2));

      scanner
        ..onCodes(['https://example.com', 'upi://pay?pa=tea@ybl'])
        ..onCodes(['upi://pay?pa=other@ybl']);
      expect(listener.payees, ['tea@ybl']);
      scanner.stop();
      async.elapse(const Duration(seconds: 1));
    });
  });
}
