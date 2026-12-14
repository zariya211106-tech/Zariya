import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

/// Reads out the receipt, then counts down and returns home automatically. Swipe right returns
/// home immediately; double tap re-reads it and restarts the countdown.
class ReceiptScreen extends ZariyaScreen {
  const ReceiptScreen({super.key, required super.services, required super.flow});

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends ZariyaScreenState<ReceiptScreen> {
  static const _autoHomeSeconds = 10;

  late final _result = entry.result! as PaymentSuccess;
  Timer? _countdown;
  int? _secondsLeft;

  @override
  String announcement() => prompts.receipt(_result, _autoHomeSeconds);

  @override
  ScreenAction get rightAction => flow.goHome;

  @override
  void onAnnouncementStarted() {
    _countdown?.cancel();
    setState(() => _secondsLeft = null);
  }

  @override
  void onAnnouncementFinished() {
    _countdown?.cancel();
    setState(() => _secondsLeft = _autoHomeSeconds);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft! > 1) {
        setState(() => _secondsLeft = _secondsLeft! - 1);
      } else {
        timer.cancel();
        flow.goHome();
      }
    });
  }

  @override
  void onLeave() => _countdown?.cancel();

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = prompts.strings;
    final secondsLeft = _secondsLeft;
    return ZariyaBackground(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                s.receiptTitle,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      prompts.displayMoney(_result.amount),
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    ShapeBox(
                      style: ShapeStyle.glass,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Column(
                        children: [
                          _Row(s.labelStatus, s.statusSuccess),
                          _Row(s.labelPaidTo, _result.payee.name),
                          _Row(s.labelUpiId, _result.payee.vpa),
                          _Row(s.labelTxnId, _result.transactionId),
                          _Row(s.labelDate, prompts.displayDateTime(_result.completedAt)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                secondsLeft == null ? s.footerRepeat : s.receiptReturning(secondsLeft),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: ZariyaColors.textMuted),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Spacer(),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton(
                    onPressed: () => tap(rightAction),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
                      backgroundColor: ZariyaColors.buttonPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.actionHome),
                        const SizedBox(width: 6),
                        // An icon, because phones may draw the "▶" character as an emoji.
                        const Icon(Icons.play_arrow, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 14, color: ZariyaColors.textMuted)),
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(color: ZariyaColors.divider),
          ),
        ],
      ),
    ),
  );
}
