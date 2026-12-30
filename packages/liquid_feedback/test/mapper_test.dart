import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class _RecordingHandles {
  final sounds = <LdSoundCue>[];
  final haptics = <LdHapticCue>[];
  final uiEvents = <LdFeedbackEvent>[];

  late final LdFeedbackHandles handles = LdFeedbackHandles(
    onSound: sounds.add,
    onHaptic: haptics.add,
    onUiEvent: uiEvents.add,
  );
}

void main() {
  group('defaultLdFeedbackMapper', () {
    final genericPairs = <LdFeedbackEvent, (LdSoundCue, LdHapticCue)>{
      LdFeedbackEvent.tap: (LdSoundCue.tap, LdHapticCue.light),
      LdFeedbackEvent.thump: (LdSoundCue.thump, LdHapticCue.medium),
      LdFeedbackEvent.cancel: (LdSoundCue.cancel, LdHapticCue.soft),
      LdFeedbackEvent.success: (LdSoundCue.success, LdHapticCue.success),
      LdFeedbackEvent.error: (LdSoundCue.error, LdHapticCue.error),
      LdFeedbackEvent.attention: (LdSoundCue.attention, LdHapticCue.heavy),
    };

    for (final entry in genericPairs.entries) {
      test(
        '${entry.key.name} plays ${entry.value.$1.name} + ${entry.value.$2.name}',
        () {
          final recorder = _RecordingHandles();
          defaultLdFeedbackMapper(entry.key, recorder.handles);

          expect(recorder.sounds, [entry.value.$1]);
          expect(recorder.haptics, [entry.value.$2]);
          expect(recorder.uiEvents, isEmpty);
        },
      );
    }

    const uiHapticEvents = [
      LdFeedbackEvent.buttonTap,
      LdFeedbackEvent.selection,
      LdFeedbackEvent.indicatorDrag,
      LdFeedbackEvent.sliderStart,
      LdFeedbackEvent.sliderDrag,
      LdFeedbackEvent.sliderThresholdReached,
      LdFeedbackEvent.sliderComplete,
    ];

    for (final event in uiHapticEvents) {
      test('${event.name} is haptic-only and delegates the UI event', () {
        final recorder = _RecordingHandles();
        defaultLdFeedbackMapper(event, recorder.handles);

        expect(recorder.sounds, isEmpty);
        expect(recorder.haptics, isEmpty);
        expect(recorder.uiEvents, [event]);
      });
    }

    test('buttonError plays error sound and delegates buttonError', () {
      final recorder = _RecordingHandles();
      defaultLdFeedbackMapper(LdFeedbackEvent.buttonError, recorder.handles);

      expect(recorder.sounds, [LdSoundCue.error]);
      expect(recorder.haptics, isEmpty);
      expect(recorder.uiEvents, [LdFeedbackEvent.buttonError]);
    });

    test('covers every LdFeedbackEvent', () {
      for (final event in LdFeedbackEvent.values) {
        final recorder = _RecordingHandles();
        defaultLdFeedbackMapper(event, recorder.handles);
        final total =
            recorder.sounds.length +
            recorder.haptics.length +
            recorder.uiEvents.length;
        expect(total, greaterThan(0), reason: '${event.name} produced nothing');
      }
    });
  });
}
