import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

/// The success card ("Payment Successful!"). After the message is spoken it moves on to the
/// receipt by itself; swipe right or "Done" goes there immediately.
class SuccessScreen extends ZariyaScreen {
  const SuccessScreen({super.key, required super.services, required super.flow});

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends ZariyaScreenState<SuccessScreen> {
  static const _autoAdvanceDelay = Duration(milliseconds: 1500);

  late final _result = entry.result! as PaymentSuccess;
  Timer? _autoAdvance;

  @override
  String announcement() => prompts.success(_result);

  @override
  ScreenAction get rightAction => flow.showReceipt;

  @override
  void onAnnouncementStarted() => _autoAdvance?.cancel();

  @override
  void onAnnouncementFinished() {
    _autoAdvance?.cancel();
    _autoAdvance = Timer(_autoAdvanceDelay, flow.showReceipt);
  }

  @override
  void onLeave() => _autoAdvance?.cancel();

  @override
  void dispose() {
    _autoAdvance?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = prompts.strings;
    return ResultLayout(
      title: s.titleSuccess,
      statusCircle: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 750),
        curve: const Interval(0.2, 1, curve: OvershootCurve()), // starts after 150 ms
        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
        child: StatusCircle(style: ShapeStyle.successCircle, icon: Icons.check_circle_outline),
      ),
      heading: s.successHeading,
      subtitle: s.successSubtitle,
      details: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Detail(
              label: s.labelRecipient,
              value: _result.payee.name,
              align: CrossAxisAlignment.start,
            ),
          ),
          Expanded(
            child: _Detail(
              label: s.labelTxnId,
              value: _result.transactionId,
              align: CrossAxisAlignment.end,
            ),
          ),
        ],
      ),
      buttonLabel: s.actionDone,
      onButton: () => tap(rightAction),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value, required this.align});

  final String label;
  final String value;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: align,
    children: [
      Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFFAAAAAA))),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
    ],
  );
}
