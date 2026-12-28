import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'support/fake_sound_backend.dart';
import 'support/lifecycle.dart';
import 'support/recording_feedback_backend.dart';

class _Harness {
  _Harness({
    FakeSoundBackend? soundBackend,
    FakeAssetLoader? assetLoader,
    Duration burstSpacing = const Duration(milliseconds: 45),
  }) : sound = soundBackend ?? FakeSoundBackend(),
       assets = assetLoader ?? FakeAssetLoader() {
    controller = LdFeedbackController(
      soundBackend: sound,
      assetLoader: assets.call,
      burstSpacing: burstSpacing,
    );
  }

  final FakeSoundBackend sound;
  final FakeAssetLoader assets;
  final RecordingFeedbackBackend core = RecordingFeedbackBackend();
  late final LdFeedbackController controller;
  late BuildContext context;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        feedbackBackend: core,
        child: LdFeedbackProvider(
          controller: controller,
          child: Builder(
            builder: (context) {
              this.context = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }
}

const _allFileNames = [
  'tap_0.wav',
  'tap_1.wav',
  'tap_2.wav',
  'tap_3.wav',
  'tap_4.wav',
  'thump_0.wav',
  'thump_1.wav',
  'thump_2.wav',
  'thump_3.wav',
  'thump_4.wav',
  'cancel_0.wav',
  'cancel_1.wav',
  'cancel_2.wav',
  'cancel_3.wav',
  'cancel_4.wav',
  'success_0.wav',
  'success_1.wav',
  'success_2.wav',
  'success_3.wav',
  'success_4.wav',
  'error_0.wav',
  'error_1.wav',
  'error_2.wav',
  'error_3.wav',
  'error_4.wav',
  'attention_0.wav',
  'attention_1.wav',
  'attention_2.wav',
  'attention_3.wav',
  'attention_4.wav',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setAppLifecycleState(AppLifecycleState.resumed);
  });

  tearDown(() {
    setAppLifecycleState(AppLifecycleState.resumed);
  });

  group('LdFeedbackController preload', () {
    testWidgets('eagerly preloads all 30 assets and reuses loaded sources', (
      tester,
    ) async {
      final h = _Harness(burstSpacing: Duration.zero);
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      expect(h.sound.initCalls, 1);
      expect(h.sound.loadedKeys, unorderedEquals(_allFileNames));
      expect(h.assets.loadedAssetKeys, hasLength(30));
      expect(
        h.assets.loadedAssetKeys,
        everyElement(startsWith('packages/liquid_feedback/assets/sounds/')),
      );

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();

      expect(h.sound.playedKeys, hasLength(2));
      expect(h.sound.loadedKeys, hasLength(30));
      expect(h.sound.playedKeys, everyElement(isIn(_allFileNames.take(5))));
    });

    testWidgets(
      'picks a random variant per trigger and avoids immediate repeats',
      (tester) async {
        final h = _Harness(burstSpacing: Duration.zero);
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        for (var i = 0; i < 25; i++) {
          await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
          await tester.pump();
        }

        expect(h.sound.playedKeys, hasLength(25));
        final variants = h.sound.playedKeys
            .map(
              (key) =>
                  int.parse(RegExp(r'_(\d)\.wav$').firstMatch(key)!.group(1)!),
            )
            .toList();
        expect(variants, everyElement(inInclusiveRange(0, 4)));
        for (var i = 1; i < variants.length; i++) {
          expect(
            variants[i],
            isNot(variants[i - 1]),
            reason: 'repeated variant at $i',
          );
        }
      },
    );
  });

  group('LdFeedbackController volume and toggles', () {
    testWidgets(
      'controller is a plain host-owned class, not a ChangeNotifier',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        expect(h.controller, isNot(isA<ChangeNotifier>()));
      },
    );

    testWidgets('clamps volume to 0..1 and passes it to sound playback only', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      expect(h.controller.volume, 1.0);
      h.controller.volume = 2.5;
      expect(h.controller.volume, 1.0);
      h.controller.volume = -1.0;
      expect(h.controller.volume, 0.0);
      h.controller.volume = 0.35;

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();

      expect(h.sound.playedVolumes, [0.35]);
      expect(h.core.haptics, [HapticsType.light]);
    });

    testWidgets('soundsEnabled and hapticsEnabled are read live', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      h.controller.soundsEnabled = false;
      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(h.sound.playedKeys, isEmpty);
      expect(h.core.haptics, [HapticsType.light]);

      h.sound.playedKeys.clear();
      h.core.clear();
      h.controller.soundsEnabled = true;
      h.controller.hapticsEnabled = false;
      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(h.sound.playedKeys, hasLength(1));
      expect(h.core.haptics, isEmpty);

      h.sound.playedKeys.clear();
      await LdFeedback.emit(h.context, LdFeedbackEvent.selection);
      await tester.pump();
      expect(h.core.events, isEmpty);
    });

    testWidgets('background drops all output and never queues it', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      setAppLifecycleState(AppLifecycleState.paused);
      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.buttonTap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.buttonError);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(h.sound.playedKeys, isEmpty);
      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);

      setAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 200));
      expect(h.sound.playedKeys, isEmpty);
      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(h.sound.playedKeys, hasLength(1));
      expect(h.core.haptics, [HapticsType.light]);
    });

    testWidgets(
      'pending burst playback is dropped when backgrounded before timer fires',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));

        setAppLifecycleState(AppLifecycleState.paused);
        await tester.pump(const Duration(milliseconds: 200));
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));

        setAppLifecycleState(AppLifecycleState.resumed);
        await tester.pump(const Duration(milliseconds: 200));
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));
      },
    );
  });

  group('LdFeedbackController burst spacing', () {
    testWidgets(
      'schedules synchronous batch at 0/45/90 ms for sound and paired haptic',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);

        await tester.pump();
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, [HapticsType.light]);

        await tester.pump(const Duration(milliseconds: 44));
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));

        await tester.pump(const Duration(milliseconds: 1));
        expect(h.sound.playedKeys, hasLength(2));
        expect(h.core.haptics, [HapticsType.light, HapticsType.light]);

        await tester.pump(const Duration(milliseconds: 44));
        expect(h.sound.playedKeys, hasLength(2));
        expect(h.core.haptics, hasLength(2));

        await tester.pump(const Duration(milliseconds: 1));
        expect(h.sound.playedKeys, hasLength(3));
        expect(h.core.haptics, hasLength(3));

        await tester.pump(const Duration(milliseconds: 200));
        expect(h.sound.playedKeys, hasLength(3));
        expect(h.core.haptics, hasLength(3));
      },
    );

    testWidgets('burstSpacing is configurable per controller', (tester) async {
      final h = _Harness(burstSpacing: const Duration(milliseconds: 100));
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(h.sound.playedKeys, hasLength(1));
      await tester.pump(const Duration(milliseconds: 99));
      expect(h.sound.playedKeys, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(h.sound.playedKeys, hasLength(2));
    });

    testWidgets(
      'dispose cancels pending burst timers, is idempotent, and disposes sources',
      (tester) async {
        final h = _Harness();
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(h.sound.playedKeys, hasLength(1));

        h.controller.dispose();
        h.controller.dispose();

        expect(h.sound.disposedKeys, unorderedEquals(_allFileNames));

        await tester.pump(const Duration(milliseconds: 200));
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));
        expect(h.sound.disposedKeys, hasLength(30));

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump(const Duration(milliseconds: 100));
        expect(h.sound.playedKeys, hasLength(1));
      },
    );
  });

  group('LdFeedbackController preload lifecycle', () {
    testWidgets('event during preload waits for preload then plays', (
      tester,
    ) async {
      final sound = FakeSoundBackend()
        ..loadGate = Completer<void>()
        ..loadGateKey = 'tap_0.wav'
        ..loadStarted = Completer<void>();
      final h = _Harness(soundBackend: sound);
      addTearDown(h.controller.dispose);
      await h.pump(tester);
      await sound.loadStarted!.future;

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(sound.playedKeys, isEmpty);
      expect(h.core.haptics, isEmpty);

      sound.loadGate!.complete();
      await tester.pump();
      await tester.pump();

      expect(sound.loadedKeys, unorderedEquals(_allFileNames));
      expect(sound.playedKeys, hasLength(1));
      expect(sound.playedKeys.single, startsWith('tap_'));
      expect(h.core.haptics, [HapticsType.light]);
    });

    testWidgets(
      'event during preload drops if disposed before preload completes',
      (tester) async {
        final sound = FakeSoundBackend()
          ..loadGate = Completer<void>()
          ..loadGateKey = 'tap_0.wav'
          ..loadStarted = Completer<void>();
        final h = _Harness(soundBackend: sound);
        addTearDown(h.controller.dispose);
        await h.pump(tester);
        await sound.loadStarted!.future;

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        h.controller.dispose();
        sound.loadGate!.complete();
        await tester.pump();
        await tester.pump();

        expect(sound.playedKeys, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(sound.disposedKeys, contains('tap_0.wav'));
      },
    );

    testWidgets(
      'synchronous burst keeps burstSpacing when preload is still in flight',
      (tester) async {
        final sound = FakeSoundBackend()
          ..loadGate = Completer<void>()
          ..loadGateKey = 'tap_0.wav'
          ..loadStarted = Completer<void>();
        final h = _Harness(soundBackend: sound);
        addTearDown(h.controller.dispose);
        await h.pump(tester);
        await sound.loadStarted!.future;

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(sound.playedKeys, isEmpty);
        expect(h.core.haptics, isEmpty);

        sound.loadGate!.complete();
        await tester.pump();
        await tester.pump();

        expect(sound.playedKeys, hasLength(1));
        expect(h.core.haptics, [HapticsType.light]);

        await tester.pump(const Duration(milliseconds: 44));
        expect(sound.playedKeys, hasLength(1));
        expect(h.core.haptics, hasLength(1));

        await tester.pump(const Duration(milliseconds: 1));
        expect(sound.playedKeys, hasLength(2));
        expect(h.core.haptics, [HapticsType.light, HapticsType.light]);

        await tester.pump(const Duration(milliseconds: 44));
        expect(sound.playedKeys, hasLength(2));
        expect(h.core.haptics, hasLength(2));

        await tester.pump(const Duration(milliseconds: 1));
        expect(sound.playedKeys, hasLength(3));
        expect(h.core.haptics, [
          HapticsType.light,
          HapticsType.light,
          HapticsType.light,
        ]);

        await tester.pump(const Duration(milliseconds: 200));
        expect(sound.playedKeys, hasLength(3));
        expect(h.core.haptics, hasLength(3));
        expect(h.core.events, isEmpty);
      },
    );

    testWidgets(
      'event during preload drops if backgrounded before preload completes',
      (tester) async {
        final sound = FakeSoundBackend()
          ..loadGate = Completer<void>()
          ..loadGateKey = 'tap_0.wav'
          ..loadStarted = Completer<void>();
        final h = _Harness(soundBackend: sound);
        addTearDown(h.controller.dispose);
        await h.pump(tester);
        await sound.loadStarted!.future;

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        setAppLifecycleState(AppLifecycleState.paused);
        sound.loadGate!.complete();
        await tester.pump();
        await tester.pump();

        expect(sound.playedKeys, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(sound.loadedKeys, unorderedEquals(_allFileNames));

        setAppLifecycleState(AppLifecycleState.resumed);
        await tester.pump(const Duration(milliseconds: 200));
        expect(sound.playedKeys, isEmpty);
        expect(h.core.haptics, isEmpty);
      },
    );
  });

  group('LdFeedbackController failure swallowing', () {
    testWidgets('engine init failure is swallowed and haptics still work', (
      tester,
    ) async {
      final h = _Harness(soundBackend: FakeSoundBackend()..failInit = true);
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();

      expect(h.core.haptics, [HapticsType.light]);
      expect(() => h.controller.dispose(), returnsNormally);
    });

    testWidgets('asset and load failures are swallowed per asset', (
      tester,
    ) async {
      final assets = FakeAssetLoader()..failingFileNames.add('cancel_2.wav');
      final h = _Harness(assetLoader: assets, burstSpacing: Duration.zero);
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      expect(h.sound.loadedKeys, hasLength(29));
      expect(h.sound.loadedKeys, isNot(contains('cancel_2.wav')));

      for (var i = 0; i < 12; i++) {
        await LdFeedback.emit(h.context, LdFeedbackEvent.cancel);
        await tester.pump();
      }
      expect(h.sound.playedKeys, hasLength(12));
      expect(h.sound.playedKeys, isNot(contains('cancel_2.wav')));
      expect(h.core.haptics, hasLength(12));

      final failing = _Harness(
        soundBackend: FakeSoundBackend()..failLoad = true,
      );
      addTearDown(failing.controller.dispose);
      await failing.pump(tester);
      expect(failing.sound.loadedKeys, isEmpty);
      await LdFeedback.emit(failing.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(failing.core.haptics, [HapticsType.light]);
    });

    testWidgets('playback and dispose failures are swallowed', (tester) async {
      final sound = FakeSoundBackend()
        ..failPlay = true
        ..failDispose = true;
      final h = _Harness(soundBackend: sound);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();

      expect(sound.playedKeys, hasLength(1));
      expect(h.core.haptics, [HapticsType.light]);
      expect(() => h.controller.dispose(), returnsNormally);
      await tester.pump();
    });
  });
}
