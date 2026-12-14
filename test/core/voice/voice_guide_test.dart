import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/core/voice/voice_guide.dart';

import '../../fakes.dart';

void main() {
  void run(FakeSpeechEngine engine, void Function(VoiceGuide voice, FakeAsync async) body) {
    fakeAsync((async) {
      final voice = VoiceGuide(engine);
      async.flushMicrotasks();
      body(voice, async);
    });
  }

  test('a screen is announced once, and again only when forced', () {
    final engine = FakeSpeechEngine();
    run(engine, (voice, async) {
      voice.announceScreen('home', 'Hello');
      voice.announceScreen('home', 'Hello');
      expect(engine.spoken, ['Hello']);
      voice.announceScreen('home', 'Hello', force: true);
      expect(engine.spoken, ['Hello', 'Hello']);
    });
  });

  test('speech requested before the engine is ready is spoken once it is', () {
    fakeAsync((async) {
      final engine = FakeSpeechEngine();
      VoiceGuide(engine).announceScreen('home', 'Hello');
      expect(engine.spoken, isEmpty);
      async.flushMicrotasks();
      expect(engine.spoken, ['Hello']);
    });
  });

  test('onDone fires once, after the announcement has been heard', () {
    run(FakeSpeechEngine(), (voice, async) {
      var done = 0;
      voice.announceScreen('a', 'Hello', onDone: () => done++);
      async.elapse(const Duration(milliseconds: 900));
      expect(done, 0);
      async.elapse(const Duration(minutes: 1));
      expect(done, 1);
    });
  });

  test('onDone still fires without a speech engine, or if completion is never reported', () {
    for (final engine in [
      FakeSpeechEngine(available: false),
      FakeSpeechEngine(reportsCompletion: false),
    ]) {
      run(engine, (voice, async) {
        var done = 0;
        voice.announceScreen('a', 'Hello', onDone: () => done++);
        async.elapse(const Duration(minutes: 1));
        expect(done, 1);
      });
    }
  });

  test('say interrupts, or queues when asked to', () {
    final engine = FakeSpeechEngine();
    run(engine, (voice, async) {
      voice.say('Amount 100');
      voice.say('Swipe right to confirm', interrupt: false);
      expect(engine.spoken, ['Amount 100']);
      async.elapse(const Duration(seconds: 1));
      expect(engine.spoken, ['Amount 100', 'Swipe right to confirm']);
      voice.say('Amount cleared');
      expect(engine.spoken.last, 'Amount cleared');
    });
  });

  test('an identical message straight away is dropped', () {
    final engine = FakeSpeechEngine();
    run(engine, (voice, async) {
      voice.say('Authentication failed');
      voice.say('Authentication failed');
      expect(engine.spoken, hasLength(1));
      async.elapse(const Duration(seconds: 2));
      voice.say('Authentication failed');
      expect(engine.spoken, hasLength(2));
    });
  });

  test('hints never talk over anything and are rate-limited', () {
    final engine = FakeSpeechEngine();
    run(engine, (voice, async) {
      voice.announceScreen('scan', 'Opening scanner');
      voice.hint('Move left');
      expect(engine.spoken, ['Opening scanner']);
      async.elapse(const Duration(seconds: 1));
      voice.hint('Move left');
      expect(engine.spoken.last, 'Move left');
      async.elapse(const Duration(milliseconds: 1500));
      voice.hint('Move left'); // same hint too soon
      expect(engine.spoken, hasLength(2));
      voice.hint('Move right');
      expect(engine.spoken.last, 'Move right');
    });
  });

  test('a forgotten screen is announced again', () {
    final engine = FakeSpeechEngine();
    run(engine, (voice, async) {
      voice.announceScreen('home', 'Hello');
      voice
        ..stop()
        ..forgetScreen()
        ..announceScreen('home', 'Hello');
      expect(engine.spoken, ['Hello', 'Hello']);
    });
  });
}
