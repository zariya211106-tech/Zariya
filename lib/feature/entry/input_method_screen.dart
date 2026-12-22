import 'package:material_ui/material_ui.dart';

import '../../core/ui/digit_input_method.dart';
import '../../core/gesture/swipe_detector.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';

/// Lets the user choose the numeric input gesture immediately after a QR is read.
class InputMethodScreen extends ZariyaScreen {
  const InputMethodScreen({
    super.key,
    required super.services,
    required super.flow,
  });

  @override
  State<InputMethodScreen> createState() => _InputMethodScreenState();
}

class _InputMethodScreenState extends ZariyaScreenState<InputMethodScreen> {
  bool _choose(DigitInputMethod method) {
    services.digitInputMethod = method;
    return flow.beginAmountEntry();
  }

  @override
  String announcement() => prompts.inputMethodChoice();

  @override
  ScreenAction get leftAction => flow.back;

  @override
  ScreenAction get rightAction =>
      () => _choose(DigitInputMethod.lineCrossings);

  @override
  bool onGesture(Gesture gesture) {
    if (gesture == Gesture.swipeDown) {
      return _choose(DigitInputMethod.directionChanges);
    }
    return super.onGesture(gesture);
  }

  @override
  Widget build(BuildContext context) => MessageLayout(
    title: prompts.strings.titleInputMethod,
    message: prompts.strings.inputMethodChoiceBody,
    bottomIcon: Icons.gesture,
  );
}
