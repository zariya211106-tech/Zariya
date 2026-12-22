import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

import '../../core/ui/screen_base.dart';
import 'drawing_screen.dart';

/// "PIN Entry Screen" (reached after the fingerprint check on the Amount screen, or straight
/// from the scanner when the QR code carries the amount).
/// Draw the 4 PIN digits one at a time; then swipe right to pay or left to re-enter.
/// The digits are never spoken or shown, only "Digit N entered".
class PinScreen extends ZariyaScreen {
  const PinScreen({super.key, required super.services, required super.flow});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends DrawingScreenState<PinScreen> {
  static const _pinLength = 4;
  static const _asciiZero = 0x30;

  /// ASCII digits in a wipeable buffer, never a String.
  final _pin = Uint8List(_pinLength);
  int _count = 0;

  @override
  String get title => prompts.strings.titlePin;
  @override
  IconData get bottomIcon => Icons.lock;
  @override
  bool get reviewWhenIdle => false;

  /// For safety the PIN is drawn "blind": strokes are captured but never shown on screen.
  @override
  bool get showInk => false;

  @override
  String announcement() {
    if (mode == EntryMode.review) return prompts.pinComplete();
    if (_count == 0) {
      // The Amount screen was skipped, so this is where the user hears what they are paying.
      final payee = entry.payee;
      final amount = entry.amount;
      if (entry.amountFromQr && payee != null && amount != null) {
        return '${prompts.payingFixedAmount(amount, payee.name)} ${prompts.enterPin()}';
      }
      return prompts.enterPin();
    }
    return prompts.pinProgress(_count, _pinLength);
  }

  @override
  void onDigit(int digit) {
    if (_count >= _pinLength) return;
    _pin[_count++] = _asciiZero + digit;
    voice.say(prompts.digitEntered(_count));
  }

  @override
  String get readout => [for (var i = 0; i < _pinLength; i++) i < _count ? '●' : '○'].join('  ');
  @override
  bool get hasInput => _count > 0;
  @override
  bool get isComplete => _count == _pinLength;

  @override
  void clearInput() {
    _pin.fillRange(0, _pinLength, 0);
    _count = 0;
  }

  @override
  String clearedPrompt() => prompts.pinCleared();
  @override
  String reviewPrompt() => prompts.pinComplete();

  @override
  bool confirm() {
    if (_count < _pinLength) return false;
    final credential = PinCredential(_pin);
    clearInput();
    final accepted = flow.submitPin(credential);
    if (!accepted) credential.wipe();
    return accepted;
  }

  @override
  void onLeave() {
    clearInput();
    super.onLeave();
  }
}
