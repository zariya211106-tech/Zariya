import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The result of choosing the SOS contact.
class SosContactChoice {
  const SosContactChoice({required this.name, required this.canSend});

  final String name;

  /// False if SMS permission was refused: the alert cannot be sent until it is granted.
  final bool canSend;
}

/// The hidden emergency alert (Android only). Sending is silent: no speech, nothing on screen.
/// The alert is a text message with the phone's location, sent to one trusted contact, chosen
/// once on the home screen (MainActivity.kt and SosManager.kt do the work).
class SosService {
  SosService();

  static const _channel = MethodChannel('com.zariya.app/sos');

  bool get _supported => defaultTargetPlatform == TargetPlatform.android;

  String? _contactName;

  /// The trusted contact's name, or null if none has been chosen. Read once by [load].
  String? get contactName => _contactName;

  Future<void> load() async {
    if (!_supported) return;
    try {
      _contactName = await _channel.invokeMethod<String>('contactName');
    } on Exception {
      _contactName = null;
    }
  }

  /// Opens the phone's contact picker, saves the choice and asks for the SMS and location
  /// permissions. Null if no contact was chosen.
  Future<SosContactChoice?> pickContact() async {
    if (!_supported) return null;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('pickContact');
      final name = result?['name'] as String?;
      if (name == null) return null;
      _contactName = name;
      return SosContactChoice(name: name, canSend: result?['canSend'] == true);
    } on Exception {
      return null;
    }
  }

  /// Sends the alert in the background. Returns true if it is on its way (a contact is set and
  /// SMS is allowed); the caller gives one ordinary buzz only then.
  Future<bool> trigger() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('trigger') ?? false;
    } on Exception {
      return false;
    }
  }
}
