import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/security/biometric_gate.dart';
import '../../core/sos/sos_service.dart';
import '../../core/ui/parts.dart';
import '../../core/ui/screen_base.dart';
import '../../core/ui/shapes.dart';

/// The home screen. On app opening it asks for the fingerprint first ("Fingerprint required");
/// swipes only work once the app is unlocked.
///
/// Holding one finger on the screen for 2 seconds chooses the SOS contact (see SosService).
class HomeScreen extends ZariyaScreen {
  const HomeScreen({super.key, required super.services, required super.flow});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ZariyaScreenState<HomeScreen> {
  String? _unlockMessage;

  bool get _unlocked => flow.current.appUnlocked;

  @override
  String get announcementKey => _unlocked ? 'home' : 'homeLocked';

  @override
  String announcement() {
    if (!_unlocked) return prompts.fingerprintRequired();
    final message = _unlockMessage ?? prompts.home();
    return services.sos.contactName == null ? '$message. ${prompts.sosSetupHint()}' : message;
  }

  @override
  void onLongHold() {
    if (!_unlocked) return;
    services.haptics.confirm();
    voice.say(prompts.sosChooseContact());
    unawaited(_chooseSosContact());
  }

  Future<void> _chooseSosContact() async {
    final choice = await services.sos.pickContact();
    if (!mounted) return;
    voice.say(switch (choice) {
      null => prompts.sosNoContact(),
      SosContactChoice(canSend: false) => prompts.sosContactSetNoSms(choice.name),
      _ => prompts.sosContactSet(choice.name),
    });
  }

  @override
  ScreenAction get leftAction => _unlocked ? flow.openVoicePayment : _retryUnlock;

  @override
  ScreenAction get rightAction => _unlocked ? flow.openScanner : _retryUnlock;

  @override
  void onResume() {
    super.onResume();
    if (!_unlocked) unawaited(_requestUnlock());
  }

  @override
  void onPause() => _unlockMessage = null;

  bool _retryUnlock() {
    unawaited(_requestUnlock());
    return true;
  }

  Future<void> _requestUnlock() async {
    if (_unlocked) return;
    final outcome = await services.biometric.authenticate(
      authPromptText,
      onFailedAttempt: () {
        if (isResumed) voice.say(prompts.authFailed());
      },
    );
    if (!mounted) return;
    switch (outcome) {
      case AuthOutcome.succeeded:
        _unlock(prompts.authSuccessHome());
      case AuthOutcome.unavailable:
        _unlock(prompts.biometricUnavailableThenHome());
      case AuthOutcome.cancelled:
        if (isResumed) voice.say(prompts.authCancelledApp());
      case null:
        break; // the prompt was already showing
    }
  }

  void _unlock(String message) {
    flow.unlockApp();
    if (!isResumed) return;
    _unlockMessage = message;
    announce(); // the announcement key changes, so this speaks once
  }

  @override
  Widget build(BuildContext context) {
    final s = prompts.strings;
    return ZariyaBackground(
      child: Column(
        children: [
          TopBar(s.appName),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AccountCard(
                    title: s.homeCardTitle,
                    number: s.homeCardNumber,
                    holder: s.homeCardHolder,
                  ),
                  const SizedBox(height: 20),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _ActionTile(
                            style: ShapeStyle.scanTile,
                            icon: Icons.arrow_forward,
                            label: s.homeTileScan,
                            // The tiles also respond to a tap (handy for sighted helpers).
                            onTap: () => tap(rightAction),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _ActionTile(
                            style: ShapeStyle.voiceTile,
                            icon: Icons.arrow_back,
                            label: s.homeTileVoice,
                            onTap: () => tap(leftAction),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    s.homeRecentActivity,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  ShapeBox(
                    style: ShapeStyle.glass,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: [
                        _ActivityRow(
                          style: ShapeStyle.voiceTile,
                          title: s.homeTx1Title,
                          time: s.homeTx1Time,
                          amount: s.homeTx1Amount,
                        ),
                        _ActivityRow(
                          style: ShapeStyle.scanTile,
                          title: s.homeTx2Title,
                          time: s.homeTx2Time,
                          amount: s.homeTx2Amount,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.title, required this.number, required this.holder});

  final String title;
  final String number;
  final String holder;

  @override
  Widget build(BuildContext context) => ShapeBox(
    style: ShapeStyle.card,
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xE6FFFFFF),
          ),
        ),
        const SizedBox(height: 14),
        ShapeBox(style: ShapeStyle.goldChip, width: 42, height: 30),
        const SizedBox(height: 14),
        Text(
          number,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 1.92),
        ),
        const SizedBox(height: 10),
        Text(
          holder,
          style: const TextStyle(fontSize: 14, letterSpacing: 1.68, color: Color(0xE6FFFFFF)),
        ),
      ],
    ),
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.style,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final ShapeStyle style;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 150),
        child: ShapeBox(
          style: style,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Icon(icon, size: 40, color: Colors.white),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.35),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.style,
    required this.title,
    required this.time,
    required this.amount,
  });

  final ShapeStyle style;
  final String title;
  final String time;
  final String amount;

  @override
  Widget build(BuildContext context) {
    const bold = TextStyle(fontSize: 16, fontWeight: FontWeight.bold);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          ShapeBox(
            style: style,
            width: 44,
            height: 44,
            child: const Icon(Icons.currency_rupee, size: 22, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: bold),
                Text(time, style: const TextStyle(fontSize: 13, color: ZariyaColors.textMuted)),
              ],
            ),
          ),
          Text(amount, style: bold),
        ],
      ),
    );
  }
}
