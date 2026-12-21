import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/security/biometric_gate.dart';
import '../../core/ui/screen_base.dart';
import 'drawing_screen.dart';

/// "Amount Entry Screen": enter the amount digit by digit (braille or line crossing), then swipe right to confirm.
/// Confirming asks for the fingerprint ("Authenticate to continue") before the PIN screen.
class AmountScreen extends ZariyaScreen {
  const AmountScreen({super.key, required super.services, required super.flow});

  @override
  State<AmountScreen> createState() => _AmountScreenState();
}

class _AmountScreenState extends DrawingScreenState<AmountScreen> {
  static const _maxDigits = 6;

  /// Coming back from the PIN screen keeps the amount that was entered.
  late String _digits = entry.amount == null ? '' : '${entry.amount!.rupees}';
  int get _rupees => int.tryParse(_digits) ?? 0;

  @override
  String get title => prompts.strings.titleAmount;
  @override
  IconData get bottomIcon => Icons.currency_rupee;
  @override
  bool get showInk => true;
  @override
  bool get reviewWhenIdle => true;

  @override
  String announcement() {
    if (mode == EntryMode.review) return prompts.amountReview(_rupees);
    if (_digits.isEmpty) {
      final payee = entry.payee?.name ?? '';
      if (directionChanges) {
        return '${prompts.amountIntro(payee)}. ${prompts.strings.directionInstructions}';
      }
      return braille ? prompts.amountIntroBraille(payee) : prompts.amountIntro(payee);
    }
    return prompts.amountValue(_rupees);
  }

  @override
  void onDigit(int digit) {
    if (_digits.length >= _maxDigits) return;
    _digits += '$digit';
    voice.say(prompts.amountValue(_rupees));
  }

  @override
  String get readout => '₹ $_rupees';
  @override
  bool get hasInput => _rupees > 0;
  @override
  bool get isComplete => _digits.length >= _maxDigits;
  @override
  void clearInput() => _digits = '';
  @override
  String clearedPrompt() => braille ? prompts.amountClearedBraille() : prompts.amountCleared();
  @override
  String reviewPrompt() => prompts.confirmOrReenter();

  @override
  bool confirm() {
    if (_rupees <= 0) {
      voice.say(prompts.noAmount());
      return false;
    }
    if (!services.biometric.isAuthenticating) {
      voice.say(prompts.authenticateToContinue());
      unawaited(_authenticate(Money.ofRupees(_rupees)));
    }
    return true;
  }

  Future<void> _authenticate(Money amount) async {
    final outcome = await services.biometric.authenticate(
      authPromptText,
      onFailedAttempt: () {
        if (isResumed) voice.say(prompts.authFailed());
      },
    );
    if (!mounted) return;
    switch (outcome) {
      case AuthOutcome.succeeded || AuthOutcome.unavailable:
        flow.confirmAmount(amount);
      case AuthOutcome.cancelled:
        if (isResumed) voice.say(prompts.authCancelledAmount());
      case null:
        break; // the prompt was already showing
    }
  }
}
