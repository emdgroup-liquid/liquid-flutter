import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _RecordingBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<LdFeedbackConfig> configs = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
    configs.add(config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {}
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

  group('LdThemeProvider feedbackConfig', () {
    testWidgets('applies feedbackConfig to LdTheme', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          feedbackConfig: const LdFeedbackConfig(hapticsEnabled: false),
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
    });

    testWidgets('applies feedbackConfig before first build and first-frame emit', (tester) async {
      final backend = _RecordingBackend();
      late BuildContext captured;
      var emitted = false;

      await tester.pumpWidget(
        LdThemeProvider(
          feedbackConfig: const LdFeedbackConfig(hapticsEnabled: false),
          feedbackBackend: backend,
          child: Builder(
            builder: (context) {
              captured = context;
              if (!emitted) {
                emitted = true;
                unawaited(LdFeedback.emit(context, LdFeedbackEvent.tap));
              }
              return const SizedBox();
            },
          ),
        ),
      );

      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
      expect(backend.events, [LdFeedbackEvent.tap]);
      expect(backend.configs.single.hapticsEnabled, isFalse);
    });

    testWidgets('preserves external theme feedbackConfig when widget prop is omitted', (tester) async {
      final theme = LdTheme()..feedbackConfig = const LdFeedbackConfig(hapticsEnabled: false);
      late BuildContext captured;

      await tester.pumpWidget(
        LdThemeProvider(
          theme: theme,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(theme.feedbackConfig.hapticsEnabled, isFalse);
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
    });
  });

  group('LdThemeProvider feedbackBackend', () {
    testWidgets('provides an explicit backend to LdFeedback.emit', (tester) async {
      final backend = _RecordingBackend();
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          feedbackBackend: backend,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      await LdFeedback.emit(captured, LdFeedbackEvent.attention);

      expect(backend.events, [LdFeedbackEvent.attention]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
    });

    testWidgets('uses HapticFeedbackBackend by default without throwing', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      final backend = Provider.of<LdFeedbackBackend>(captured, listen: false);
      expect(backend, isA<HapticFeedbackBackend>());

      // Emitting without an explicit backend must not throw.
      await expectLater(LdFeedback.emit(captured, LdFeedbackEvent.tap), completes);
      expect(hapticCalls, isNotEmpty);
    });

    testWidgets('default backend follows widget platform override', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          platform: LdPlatform.macos,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      final backend = Provider.of<LdFeedbackBackend>(captured, listen: false);
      expect(backend, isA<HapticFeedbackBackend>());
      expect((backend as HapticFeedbackBackend).platform, LdPlatform.macos);
    });

    testWidgets('updates on didUpdateWidget when feedbackBackend changes', (tester) async {
      final first = _RecordingBackend();
      final second = _RecordingBackend();
      late BuildContext captured;

      Widget build(LdFeedbackBackend backend) {
        return LdThemeProvider(
          feedbackBackend: backend,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        );
      }

      await tester.pumpWidget(build(first));
      await tester.pump();
      await LdFeedback.emit(captured, LdFeedbackEvent.tap);
      expect(first.events, [LdFeedbackEvent.tap]);
      expect(second.events, isEmpty);

      await tester.pumpWidget(build(second));
      await tester.pump();
      await LdFeedback.emit(captured, LdFeedbackEvent.success);
      expect(first.events, [LdFeedbackEvent.tap]);
      expect(second.events, [LdFeedbackEvent.success]);
    });

    testWidgets('default backend follows external theme platform changes', (tester) async {
      final theme = LdTheme();
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          theme: theme,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      theme.platform = LdPlatform.ios;
      await tester.pump();

      final backend = Provider.of<LdFeedbackBackend>(captured, listen: false);
      expect(backend, isA<HapticFeedbackBackend>());
      expect((backend as HapticFeedbackBackend).platform, LdPlatform.ios);
    });
  });

  group('LdThemeProvider feedbackConfig updates', () {
    testWidgets('updates on didUpdateWidget without notifying theme listeners', (tester) async {
      late BuildContext captured;
      var themeNotifications = 0;
      LdTheme? watchedTheme;

      Widget build(LdFeedbackConfig config) {
        return LdThemeProvider(
          feedbackConfig: config,
          child: Builder(
            builder: (context) {
              captured = context;
              watchedTheme ??= LdTheme.of(context);
              return const SizedBox();
            },
          ),
        );
      }

      await tester.pumpWidget(build(const LdFeedbackConfig(hapticsEnabled: false)));
      await tester.pump();
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
      watchedTheme!.addListener(() => themeNotifications++);

      await tester.pumpWidget(build(const LdFeedbackConfig(hapticsEnabled: true)));
      await tester.pump();

      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isTrue);
      expect(themeNotifications, 0);
    });

    testWidgets('non-null to null feedbackConfig restores defaults without notifying listeners', (
      tester,
    ) async {
      late BuildContext captured;
      var themeNotifications = 0;
      LdTheme? watchedTheme;

      Widget build(LdFeedbackConfig? config) {
        return LdThemeProvider(
          feedbackConfig: config,
          child: Builder(
            builder: (context) {
              captured = context;
              watchedTheme ??= LdTheme.of(context);
              return const SizedBox();
            },
          ),
        );
      }

      await tester.pumpWidget(build(const LdFeedbackConfig(hapticsEnabled: false)));
      await tester.pump();
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
      watchedTheme!.addListener(() => themeNotifications++);

      await tester.pumpWidget(build(null));
      await tester.pump();

      expect(LdTheme.of(captured).feedbackConfig, const LdFeedbackConfig());
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isTrue);
      expect(themeNotifications, 0);
    });

    testWidgets(
        'non-null to null feedbackConfig restores external theme value without notifying listeners', (
      tester,
    ) async {
      final theme = LdTheme()..feedbackConfig = const LdFeedbackConfig(hapticsEnabled: false);
      late BuildContext captured;
      var themeNotifications = 0;

      Widget build(LdFeedbackConfig? config) {
        return LdThemeProvider(
          theme: theme,
          feedbackConfig: config,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        );
      }

      await tester.pumpWidget(build(const LdFeedbackConfig(hapticsEnabled: true)));
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isTrue);
      theme.addListener(() => themeNotifications++);

      await tester.pumpWidget(build(null));
      expect(LdTheme.of(captured).feedbackConfig.hapticsEnabled, isFalse);
      expect(theme.feedbackConfig.hapticsEnabled, isFalse);
      expect(themeNotifications, 0);
    });

    testWidgets('setting theme.feedbackConfig does not notify listeners or rebuild', (tester) async {
      final theme = LdTheme();
      var themeNotifications = 0;
      theme.addListener(() => themeNotifications++);
      var childBuilds = 0;

      await tester.pumpWidget(
        LdThemeProvider(
          theme: theme,
          child: Builder(
            builder: (context) {
              childBuilds++;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      final buildsBefore = childBuilds;

      theme.feedbackConfig = const LdFeedbackConfig(hapticsEnabled: false);
      await tester.pump();

      expect(theme.feedbackConfig.hapticsEnabled, isFalse);
      expect(themeNotifications, 0);
      expect(childBuilds, buildsBefore);
    });
  });

  group('LdThemeProvider feedback composition', () {
    testWidgets('global config AND per-emit hapticsEnabled through provider backend', (tester) async {
      final backend = _RecordingBackend();
      late BuildContext captured;
      await tester.pumpWidget(
        LdThemeProvider(
          feedbackConfig: const LdFeedbackConfig(hapticsEnabled: false),
          feedbackBackend: backend,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      await LdFeedback.emit(captured, LdFeedbackEvent.tap);
      expect(backend.configs.last.hapticsEnabled, isFalse);

      await LdFeedback.emit(captured, LdFeedbackEvent.tap, hapticsEnabled: true);
      expect(backend.configs.last.hapticsEnabled, isFalse);
    });
  });
}
