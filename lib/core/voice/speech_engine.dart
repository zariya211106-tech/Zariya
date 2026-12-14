import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// The little that [VoiceGuide] needs from a Text-to-Speech engine. Speaks one text at a time.
abstract class SpeechEngine {
  /// The current text has started / has been spoken completely (or failed part-way).
  VoidCallback? onStart;
  VoidCallback? onDone;

  /// Returns false if the phone has no usable speech engine.
  Future<bool> initialize();

  /// Returns false if the engine refused the text.
  Future<bool> speak(String text);

  Future<void> stop();
}

class FlutterTtsEngine extends SpeechEngine {
  final FlutterTts _tts = FlutterTts();

  /// flutter_tts uses 0.5 for normal speed on both platforms, so this is 0.9x.
  static const _speechRate = 0.45;

  @override
  Future<bool> initialize() async {
    _tts.setStartHandler(() => onStart?.call());
    _tts.setCompletionHandler(() => onDone?.call());
    _tts.setErrorHandler((_) => onDone?.call());
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Speak even when the iPhone's silent switch is on: without speech the app is unusable.
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.duckOthers,
      ]);
    }
    await _selectLanguage();
    await _tts.setSpeechRate(_speechRate);
    return true;
  }

  Future<void> _selectLanguage() async {
    for (final language in [PlatformDispatcher.instance.locale.toLanguageTag(), 'en-IN', 'en-US']) {
      if (await _tts.isLanguageAvailable(language) == true) {
        await _tts.setLanguage(language);
        return;
      }
    }
    debugPrint('VoiceGuide: no preferred language available; using engine default');
  }

  @override
  Future<bool> speak(String text) async => await _tts.speak(text) == 1;

  @override
  Future<void> stop() => _tts.stop();
}
