import 'package:material_ui/material_ui.dart';

import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';

/// Placeholder until the voice payment service is integrated.
class VoicePaymentScreen extends ZariyaScreen {
  const VoicePaymentScreen({super.key, required super.services, required super.flow});

  @override
  State<VoicePaymentScreen> createState() => _VoicePaymentScreenState();
}

class _VoicePaymentScreenState extends ZariyaScreenState<VoicePaymentScreen> {
  @override
  String announcement() => prompts.voicePayment();

  @override
  ScreenAction get leftAction => flow.back;

  @override
  Widget build(BuildContext context) => MessageLayout(
    title: prompts.strings.titleVoice,
    message: prompts.strings.voiceBody,
    bottomIcon: Icons.currency_rupee,
  );
}
