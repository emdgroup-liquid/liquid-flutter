import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Fake backend that records calls for widget-level tests.
class _RecordingBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<LdFeedbackConfig> configs = [];
  final List<HapticsType> haptics = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
    configs.add(config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
  }
}

class _ThrowingBackend implements LdFeedbackBackend {
  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) {
    throw StateError('backend failure');
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) {
    throw StateError('backend failure');
  }
}

Future<void> withTargetPlatform(TargetPlatform platform, Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const hapticChannel = MethodChannel('haptic_feedback');
  late List<String> hapticCalls;

  setUp(() {
    hapticCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      hapticChannel,
      (call) async {
        hapticCalls.add(call.method);
        return true;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      hapticChannel,
      null,
    );
  });

  group('LdFeedbackEvent', () {
    test('exposes generic cues and UI haptic events only', () {
      expect(LdFeedbackEvent.values, [
        LdFeedbackEvent.tap,
        LdFeedbackEvent.thump,
        LdFeedbackEvent.cancel,
        LdFeedbackEvent.success,
        LdFeedbackEvent.error,
        LdFeedbackEvent.attention,
        LdFeedbackEvent.buttonTap,
        LdFeedbackEvent.buttonError,
        LdFeedbackEvent.selection,
        LdFeedbackEvent.indicatorDrag,
        LdFeedbackEvent.sliderStart,
        LdFeedbackEvent.sliderDrag,
        LdFeedbackEvent.sliderThresholdReached,
        LdFeedbackEvent.sliderComplete,
      ]);
    });
  });

  group('LdFeedbackConfig', () {
    test('defaults hapticsEnabled to true and supports copyWith', () {
      const defaults = LdFeedbackConfig();
      expect(defaults.hapticsEnabled, isTrue);
      expect(defaults.copyWith(hapticsEnabled: false).hapticsEnabled, isFalse);
      expect(const LdFeedbackConfig(hapticsEnabled: false).copyWith().hapticsEnabled, isFalse);
      expect(
        const LdFeedbackConfig(hapticsEnabled: false).copyWith(hapticsEnabled: true).hapticsEnabled,
        isTrue,
      );
    });
  });

  group('HapticFeedbackBackend', () {
    test('maps every LdFeedbackEvent to the expected HapticsType', () async {
      const expected = {
        LdFeedbackEvent.tap: 'light',
        LdFeedbackEvent.thump: 'medium',
        LdFeedbackEvent.cancel: 'soft',
        LdFeedbackEvent.success: 'success',
        LdFeedbackEvent.error: 'error',
        LdFeedbackEvent.attention: 'heavy',
        LdFeedbackEvent.buttonTap: 'heavy',
        LdFeedbackEvent.selection: 'selection',
        LdFeedbackEvent.indicatorDrag: 'selection',
        LdFeedbackEvent.sliderStart: 'medium',
        LdFeedbackEvent.sliderDrag: 'selection',
        LdFeedbackEvent.sliderThresholdReached: 'selection',
        LdFeedbackEvent.sliderComplete: 'heavy',
      };
      final backend = HapticFeedbackBackend(platform: LdPlatform.ios);

      await withTargetPlatform(TargetPlatform.android, () async {
        for (final entry in expected.entries) {
          hapticCalls.clear();
          await backend.play(entry.key, const LdFeedbackConfig());
          expect(hapticCalls, [entry.value], reason: 'mapping for ${entry.key}');
        }
      });
    });

    testWidgets('buttonError produces exactly two heavy pulses 200 ms apart', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final backend = HapticFeedbackBackend(platform: LdPlatform.ios);
        var completed = false;
        final future = backend.play(LdFeedbackEvent.buttonError, const LdFeedbackConfig());
        future.whenComplete(() => completed = true);

        await tester.pump();
        expect(hapticCalls, ['heavy']);
        expect(completed, isFalse);

        await tester.pump(const Duration(milliseconds: 199));
        expect(hapticCalls, ['heavy']);
        expect(completed, isFalse);

        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump();
        expect(hapticCalls, ['heavy', 'heavy']);
        await future;
        expect(completed, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('platform gate: macOS does not call haptics', () async {
      final backend = HapticFeedbackBackend(platform: LdPlatform.macos);

      await backend.play(LdFeedbackEvent.tap, const LdFeedbackConfig());
      await backend.playHaptic(HapticsType.heavy, const LdFeedbackConfig());

      expect(hapticCalls, isEmpty);
    });

    test('respects LdFeedbackConfig(hapticsEnabled: false)', () async {
      final backend = HapticFeedbackBackend(platform: LdPlatform.ios);
      const disabled = LdFeedbackConfig(hapticsEnabled: false);

      await backend.play(LdFeedbackEvent.success, disabled);
      await backend.playHaptic(HapticsType.success, disabled);

      expect(hapticCalls, isEmpty);
    });

    test('playHaptic routes a direct HapticsType primitive', () async {
      final backend = HapticFeedbackBackend(platform: LdPlatform.ios);

      await withTargetPlatform(TargetPlatform.android, () async {
        await backend.playHaptic(HapticsType.rigid, const LdFeedbackConfig());
      });

      expect(hapticCalls, ['rigid']);
    });
  });

  group('NullFeedbackBackend', () {
    test('never throws for any event or direct haptic', () async {
      const backend = NullFeedbackBackend();

      for (final event in LdFeedbackEvent.values) {
        await backend.play(event, const LdFeedbackConfig());
        await backend.play(event, const LdFeedbackConfig(hapticsEnabled: false));
      }
      for (final type in HapticsType.values) {
        await backend.playHaptic(type, const LdFeedbackConfig());
      }
    });
  });

  group('LdFeedback.emit', () {
    testWidgets('reaches injected backend via Provider<LdFeedbackBackend>', (tester) async {
      final backend = _RecordingBackend();
      late BuildContext context;
      await tester.pumpWidget(
        Provider<LdFeedbackBackend>.value(
          value: backend,
          child: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox();
            },
          ),
        ),
      );

      await LdFeedback.emit(context, LdFeedbackEvent.attention);

      expect(backend.events, [LdFeedbackEvent.attention]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
    });

    testWidgets('composes theme feedbackConfig AND per-emit hapticsEnabled', (tester) async {
      final backend = _RecordingBackend();
      final theme = LdTheme();
      late BuildContext context;
      await tester.pumpWidget(
        ChangeNotifierProvider<LdTheme>.value(
          value: theme,
          child: Provider<LdFeedbackBackend>.value(
            value: backend,
            child: Builder(
              builder: (ctx) {
                context = ctx;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      await LdFeedback.emit(context, LdFeedbackEvent.tap);
      expect(backend.configs.last.hapticsEnabled, isTrue);

      await LdFeedback.emit(context, LdFeedbackEvent.tap, hapticsEnabled: false);
      expect(backend.configs.last.hapticsEnabled, isFalse);

      theme.feedbackConfig = const LdFeedbackConfig(hapticsEnabled: false);
      await LdFeedback.emit(context, LdFeedbackEvent.tap);
      expect(backend.configs.last.hapticsEnabled, isFalse);

      await LdFeedback.emit(context, LdFeedbackEvent.tap, hapticsEnabled: true);
      expect(backend.configs.last.hapticsEnabled, isFalse);
    });

    testWidgets('per-emit and theme opt-out produce no haptic call', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final backend = HapticFeedbackBackend(platform: LdPlatform.ios);
        final theme = LdTheme();
        late BuildContext context;
        await tester.pumpWidget(
          ChangeNotifierProvider<LdTheme>.value(
            value: theme,
            child: Provider<LdFeedbackBackend>.value(
              value: backend,
              child: Builder(
                builder: (ctx) {
                  context = ctx;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );

        await LdFeedback.emit(context, LdFeedbackEvent.tap, hapticsEnabled: false);
        expect(hapticCalls, isEmpty);

        await LdFeedback.emit(context, LdFeedbackEvent.tap);
        expect(hapticCalls, ['light']);

        hapticCalls.clear();
        theme.feedbackConfig = const LdFeedbackConfig(hapticsEnabled: false);
        await LdFeedback.emit(context, LdFeedbackEvent.tap);
        expect(hapticCalls, isEmpty);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('ignores backend failures', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        Provider<LdFeedbackBackend>.value(
          value: _ThrowingBackend(),
          child: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox();
            },
          ),
        ),
      );

      await expectLater(LdFeedback.emit(context, LdFeedbackEvent.error), completes);
    });
  });

  group('deprecated LdHaptics.vibrate', () {
    test('routes through the platform-gated haptic primitive', () async {
      await withTargetPlatform(TargetPlatform.android, () async {
        // ignore: deprecated_member_use
        await LdHaptics.vibrate(HapticsType.rigid);
        expect(hapticCalls, ['rigid']);
      });

      hapticCalls.clear();
      await withTargetPlatform(TargetPlatform.macOS, () async {
        // ignore: deprecated_member_use
        await LdHaptics.vibrate(HapticsType.rigid);
        expect(hapticCalls, isEmpty);
      });
    });

    test('swallows platform failures from the legacy shim', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        hapticChannel,
        null,
      );
      await withTargetPlatform(TargetPlatform.android, () async {
        // ignore: deprecated_member_use
        await expectLater(LdHaptics.vibrate(HapticsType.light), completes);
      });
    });
  });
}
