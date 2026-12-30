import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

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

Widget _app({
  required Widget child,
  required LdFeedbackBackend backend,
  LdFeedbackConfig config = const LdFeedbackConfig(),
}) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    feedbackBackend: backend,
    feedbackConfig: config,
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 1200)),
            child: child,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpPastMountDelay(WidgetTester tester) async {
  await tester.pump(Durations.medium1);
  await tester.pumpAndSettle();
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

  testWidgets('idle state on mount emits nothing', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) async => 1),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: controller)),
    );
    await _pumpPastMountDelay(tester);

    expect(backend.events, isEmpty);
    expect(hapticCalls, isEmpty);
  });

  testWidgets('trigger emits tap and success from loading', (tester) async {
    final backend = _RecordingBackend();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) => completer.future),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: controller)),
    );
    await _pumpPastMountDelay(tester);

    unawaited(controller.trigger());
    await tester.pump();
    expect(backend.events, [LdFeedbackEvent.tap]);
    expect(backend.configs.single.hapticsEnabled, isTrue);

    completer.complete(42);
    await tester.pump();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.success]);
    expect(backend.configs.map((config) => config.hapticsEnabled), [true, true]);
    expect(hapticCalls, isEmpty);
  });

  testWidgets('failure from loading emits error', (tester) async {
    final backend = _RecordingBackend();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) => completer.future),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: controller)),
    );
    await _pumpPastMountDelay(tester);

    unawaited(controller.trigger());
    await tester.pump();

    completer.completeError(Exception('nope'));
    await tester.pump();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.error]);
    expect(backend.configs.map((config) => config.hapticsEnabled), [true, true]);
  });

  testWidgets('cancelled idle emits cancel', (tester) async {
    final backend = _RecordingBackend();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        allowCancel: true,
        action: (_) => completer.future,
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: controller)),
    );
    await _pumpPastMountDelay(tester);

    unawaited(controller.trigger());
    await tester.pump();
    expect(backend.events, [LdFeedbackEvent.tap]);

    await controller.cancel();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.cancel]);
  });

  testWidgets('repeated view rebuilds do not re-emit for same state', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) async => 1),
    );
    addTearDown(controller.dispose);

    var rebuilds = 0;
    late void Function() rebuild;

    await tester.pumpWidget(
      _app(
        backend: backend,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = () => setState(() => rebuilds++);
            return LdSubmit<int, void>(controller: controller);
          },
        ),
      ),
    );
    await _pumpPastMountDelay(tester);

    await controller.trigger();
    await tester.pump();
    await tester.pump();
    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.success]);

    rebuild();
    await tester.pump();
    rebuild();
    await tester.pump();
    await tester.pump();

    expect(rebuilds, 2);
    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.success]);
  });

  testWidgets('withHaptics false suppresses haptic config while events still emit', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        withHaptics: false,
        action: (_) async => 1,
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: controller)),
    );
    await _pumpPastMountDelay(tester);

    await controller.trigger();
    await tester.pump();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.success]);
    expect(backend.configs.map((config) => config.hapticsEnabled), [false, false]);
    expect(hapticCalls, isEmpty);
  });

  testWidgets('autoTrigger default suppresses haptic config while events still emit', (tester) async {
    final backend = _RecordingBackend();

    await tester.pumpWidget(
      _app(
        backend: backend,
        child: LdSubmit<int, void>(
          config: LdSubmitConfig(
            autoTrigger: true,
            action: (_) async => 1,
          ),
        ),
      ),
    );
    await _pumpPastMountDelay(tester);
    await tester.pump();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.tap, LdFeedbackEvent.success]);
    expect(backend.configs.map((config) => config.hapticsEnabled), [false, false]);
    expect(hapticCalls, isEmpty);
  });

  testWidgets('switching external controllers resets baseline without replay', (tester) async {
    final backend = _RecordingBackend();
    final first = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) async => 1),
    );
    final secondCompleter = Completer<int>();
    final second = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) => secondCompleter.future),
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    await first.trigger();
    await tester.pump();

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: first)),
    );
    await _pumpPastMountDelay(tester);
    expect(backend.events, isEmpty);

    unawaited(second.trigger());
    await tester.pump();
    expect(second.state.type, LdSubmitStateType.loading);

    await tester.pumpWidget(
      _app(backend: backend, child: LdSubmit<int, void>(controller: second)),
    );
    await _pumpPastMountDelay(tester);
    expect(backend.events, isEmpty);

    secondCompleter.complete(7);
    await tester.pump();
    await tester.pump();

    expect(backend.events, [LdFeedbackEvent.success]);
  });

  testWidgets('standalone controller without mounted LdSubmit emits no feedback', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(action: (_) async => 1),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(backend: backend, child: const SizedBox()));
    await tester.pumpAndSettle();

    await controller.trigger();
    await tester.pump();
    await tester.pump();

    expect(controller.state.type, LdSubmitStateType.result);
    expect(backend.events, isEmpty);
  });
}
