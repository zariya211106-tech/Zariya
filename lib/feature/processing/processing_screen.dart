import 'package:flutter/widgets.dart';

import '../../core/gesture/swipe_detector.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';

/// Shown while the payment gateway works. No way out until a result arrives.
class ProcessingScreen extends ZariyaScreen {
  const ProcessingScreen({super.key, required super.services, required super.flow});

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ZariyaScreenState<ProcessingScreen> {
  @override
  String announcement() => prompts.processing(entry.payee!.name, entry.amount!);

  /// Only now may the Success / Failed screen appear (it would otherwise cut this message off).
  @override
  void onAnnouncementFinished() => flow.onProcessingAnnounced();

  @override
  bool onGesture(Gesture gesture) {
    if (gesture == Gesture.doubleTap) return super.onGesture(gesture);
    voice.say(prompts.processingWait());
    return false;
  }

  @override
  Widget build(BuildContext context) => MessageLayout(
    title: prompts.strings.titleProcessing,
    message: prompts.strings.processingBody,
    busy: true,
  );
}
