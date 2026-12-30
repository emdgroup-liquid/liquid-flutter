import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/liquid_feedback.dart';

import 'support/fake_sound_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'default asset loader preloads all 30 declared WAV assets from rootBundle',
    () async {
      final sound = FakeSoundBackend();
      final controller = LdFeedbackController(soundBackend: sound);
      addTearDown(controller.dispose);

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (sound.loadedKeys.length < 30 &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(sound.loadedKeys, hasLength(30));
      expect(sound.loadedByteLengths['tap_0.wav'], 12392);
      expect(sound.loadedByteLengths['success_0.wav'], 151358);
      expect(sound.loadedByteLengths['attention_0.wav'], 39734);
    },
  );
}
