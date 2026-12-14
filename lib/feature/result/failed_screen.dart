import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

/// The result card in red. Swipe right to try the PIN again, swipe left to go home.
class FailedScreen extends ZariyaScreen {
  const FailedScreen({super.key, required super.services, required super.flow});

  @override
  State<FailedScreen> createState() => _FailedScreenState();
}

class _FailedScreenState extends ZariyaScreenState<FailedScreen> {
  late final _failure = entry.result! as PaymentFailure;

  @override
  String announcement() => prompts.failed(_failure);

  @override
  ScreenAction get leftAction => flow.goHome;

  @override
  ScreenAction get rightAction => flow.retryPin;

  @override
  Widget build(BuildContext context) {
    final s = prompts.strings;
    return ResultLayout(
      title: s.titleFailed,
      statusCircle: StatusCircle(style: ShapeStyle.failedCircle, icon: Icons.close),
      heading: s.failedHeading,
      subtitle: prompts.failureReason(_failure.code),
      buttonLabel: s.actionRetry,
      onButton: () => tap(rightAction),
    );
  }
}
