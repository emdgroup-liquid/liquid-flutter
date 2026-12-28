import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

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

  group('LdSlider feedback', () {
    testWidgets('drag emits sliderStart once and sliderComplete once', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider(
                    value: value,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
      expect(backend.events.first, LdFeedbackEvent.sliderStart);
      expect(backend.events.last, LdFeedbackEvent.sliderComplete);
      expect(backend.events, contains(LdFeedbackEvent.sliderDrag));
      expect(hapticCalls, isEmpty);
    });

    testWidgets('rapid drag throttles sliderDrag to <= floor(gesture_ms / 40) + 1', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider(
                    value: value,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const gestureMs = 400;
      await tester.timedDrag(
        find.byType(LdSlider),
        const Offset(180, 0),
        const Duration(milliseconds: gestureMs),
      );
      await tester.pumpAndSettle();

      final dragCount = backend.events.where((e) => e == LdFeedbackEvent.sliderDrag).length;
      expect(dragCount, greaterThan(0));
      expect(dragCount, lessThanOrEqualTo(gestureMs ~/ 40 + 1));
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
    });

    testWidgets('threshold crossing fires immediately and repeated threshold updates are not repeated', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider(
                    value: value,
                    min: 0.0,
                    max: 100.0,
                    step: 20.0,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      // First move crosses the drag slop; the following move produces the
      // first drag update and crosses a step threshold.
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
      final thresholdsAfterCrossing = backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length;
      expect(thresholdsAfterCrossing, greaterThan(0), reason: 'threshold crossing should emit immediately');

      // Small update within the same step must not re-emit threshold.
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        thresholdsAfterCrossing,
      );

      // Cross another step inside the throttle window: threshold is immediate.
      await gesture.moveBy(const Offset(70, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        greaterThan(thresholdsAfterCrossing),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
    });

    testWidgets('leading-edge throttle emits again after 40 ms', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider(
                    value: value,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      // Cross drag slop, then produce the first drag update.
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(5, 0));
      await tester.pump();
      final firstCount = backend.events.where((e) => e == LdFeedbackEvent.sliderDrag).length;
      expect(firstCount, 1);

      await gesture.moveBy(const Offset(5, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderDrag).length,
        1,
        reason: 'updates within 40 ms must be throttled',
      );

      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await gesture.moveBy(const Offset(5, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderDrag).length,
        greaterThan(firstCount),
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('disabled slider emits zero events', (tester) async {
      final backend = _RecordingBackend();

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: LdSlider(
                value: 0.5,
                disabled: true,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(backend.events, isEmpty);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('global haptics opt-out forwards false config and no raw calls', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider(
                    value: value,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(backend.events, isNotEmpty);
      expect(backend.configs.every((c) => !c.hapticsEnabled), isTrue);
      expect(hapticCalls, isEmpty);
    });
  });

  group('LdSlider.range feedback', () {
    testWidgets('low handle drag emits start, drag/threshold, and complete once', (tester) async {
      final backend = _RecordingBackend();
      double low = 0.2;
      double high = 0.8;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return LdSlider.range(
                    lowValue: low,
                    highValue: high,
                    step: 0.1,
                    onRangeChanged: (l, h) => setState(() {
                      low = l;
                      high = h;
                    }),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(LdSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 60, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
      expect(
        backend.events,
        anyOf(
          contains(LdFeedbackEvent.sliderDrag),
          contains(LdFeedbackEvent.sliderThresholdReached),
        ),
      );
    });
  });

  group('LdConfirmationSlider feedback', () {
    Future<void> settleConfirmation(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    Future<void> dragAcross(WidgetTester tester) async {
      final rect = tester.getRect(find.byType(LdConfirmationSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(22, 0));
        await tester.pump();
      }
      await gesture.up();
      await settleConfirmation(tester);
    }

    testWidgets('successful drag emits start once, threshold once, and complete once', (tester) async {
      final backend = _RecordingBackend();
      var completed = 0;

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: LdConfirmationSlider(
                label: 'Slide to confirm',
                onSlideComplete: () => completed++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await dragAcross(tester);

      expect(completed, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
      expect(backend.events, contains(LdFeedbackEvent.sliderDrag));
      expect(backend.events.first, LdFeedbackEvent.sliderStart);
      expect(backend.events.last, LdFeedbackEvent.sliderComplete);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('repeated updates beyond threshold stay throttled', (tester) async {
      final backend = _RecordingBackend();

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: LdConfirmationSlider(
                label: 'Slide to confirm',
                onSlideComplete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const totalSteps = 12;
      const stepPx = 22.0;
      final rect = tester.getRect(find.byType(LdConfirmationSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      for (var i = 0; i < totalSteps; i++) {
        await gesture.moveBy(const Offset(stepPx, 0));
        await tester.pump();
      }
      await gesture.up();
      await settleConfirmation(tester);

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length, 1);
      final dragCount = backend.events.where((e) => e == LdFeedbackEvent.sliderDrag).length;
      expect(dragCount, lessThanOrEqualTo(totalSteps));
    });

    testWidgets('disabled slider emits zero events', (tester) async {
      final backend = _RecordingBackend();

      await tester.pumpWidget(
        _app(
          backend: backend,
          child: Center(
            child: SizedBox(
              width: 300,
              child: LdConfirmationSlider(
                label: 'Slide to confirm',
                disabled: true,
                onSlideComplete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await dragAcross(tester);

      expect(backend.events, isEmpty);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('global haptics opt-out forwards false config', (tester) async {
      final backend = _RecordingBackend();

      await tester.pumpWidget(
        _app(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: Center(
            child: SizedBox(
              width: 300,
              child: LdConfirmationSlider(
                label: 'Slide to confirm',
                onSlideComplete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await dragAcross(tester);

      expect(backend.events, isNotEmpty);
      expect(backend.configs.every((c) => !c.hapticsEnabled), isTrue);
      expect(hapticCalls, isEmpty);
    });
  });
}
