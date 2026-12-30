import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<LdFeedbackConfig> configs = [];
  final List<HapticsType> haptics = [];
  final List<LdFeedbackConfig> hapticConfigs = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
    configs.add(config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
    hapticConfigs.add(config);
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

    testWidgets('stepped slider emits no drag haptics within a step and thresholds on transitions', (tester) async {
      final backend = _RecordingBackend();
      double value = 0.3;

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
                    max: 1.0,
                    step: 0.1,
                    onChanged: (v) => setState(() => value = v),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.gripVertical)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();

      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderDrag),
        isEmpty,
        reason: 'same-step updates must not emit sliderDrag',
      );
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached),
        isEmpty,
        reason: 'staying on the current step must not emit a threshold haptic',
      );

      // Even after the drag throttle window, same-step updates emit nothing.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached), isEmpty);

      // Crossing into the next step emits exactly one threshold haptic.
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );

      // Moving within the new step stays silent.
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);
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

    testWidgets(
      'mid-drag disable suppresses sliderComplete but still resets drag state and calls onChangeEnd',
      (tester) async {
        final backend = _RecordingBackend();
        double value = 0.0;
        var changeEndCalls = 0;
        var disabled = false;
        late StateSetter setOuterState;

        await tester.pumpWidget(
          _app(
            backend: backend,
            child: Center(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setOuterState = setState;
                    return LdSlider(
                      value: value,
                      disabled: disabled,
                      valueFormatter: (_) => 'slider-tooltip',
                      onChanged: (v) => setState(() => value = v),
                      onChangeEnd: () => changeEndCalls++,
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
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(find.text('slider-tooltip'), findsOneWidget);

        setOuterState(() => disabled = true);
        await tester.pump();
        final eventsBeforeEnd = List<LdFeedbackEvent>.of(backend.events);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          backend.events,
          eventsBeforeEnd,
          reason: 'mid-drag disable must suppress sliderComplete',
        );
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete), isEmpty);
        expect(changeEndCalls, 1);
        expect(find.text('slider-tooltip'), findsNothing);

        setOuterState(() => disabled = false);
        await tester.pumpAndSettle();
        expect(
          find.text('slider-tooltip'),
          findsNothing,
          reason: 'drag state must not stick after re-enable',
        );

        final reenabledGesture = await tester.startGesture(
          tester.getCenter(find.byIcon(LucideIcons.gripVertical)),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await reenabledGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await reenabledGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.text('slider-tooltip'), findsOneWidget);
        await reenabledGesture.up();
        await tester.pumpAndSettle();

        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 2);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(changeEndCalls, 2);
        expect(find.text('slider-tooltip'), findsNothing);
      },
    );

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

    testWidgets('stepped range low handle emits threshold only on step transitions', (tester) async {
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

      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(0)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached), isEmpty);

      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
    });

    testWidgets('stepped range high handle emits threshold only on step transitions', (tester) async {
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

      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(1)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached), isEmpty);

      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
    });

    testWidgets('stepped range fill drag emits threshold only on step transitions', (tester) async {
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
                    allowRangeDrag: true,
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
        Offset(rect.center.dx, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump();

      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached), isEmpty);

      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(
        backend.events.where((e) => e == LdFeedbackEvent.sliderThresholdReached).length,
        1,
      );
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderDrag), isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
      expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
    });

    testWidgets(
      'mid-drag disable on low handle suppresses sliderComplete but still resets state and calls onRangeChangeEnd',
      (tester) async {
        final backend = _RecordingBackend();
        double low = 0.2;
        double high = 0.8;
        var rangeEndCalls = 0;
        var disabled = false;
        late StateSetter setOuterState;

        await tester.pumpWidget(
          _app(
            backend: backend,
            child: Center(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setOuterState = setState;
                    return LdSlider.range(
                      lowValue: low,
                      highValue: high,
                      disabled: disabled,
                      allowRangeDrag: true,
                      valueFormatter: (v) => 'range-tooltip-${(v * 10).round()}',
                      onRangeChanged: (l, h) => setState(() {
                        low = l;
                        high = h;
                      }),
                      onRangeChangeEnd: () => rangeEndCalls++,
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
          tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(0)),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.byType(Text), findsOneWidget);

        setOuterState(() => disabled = true);
        await tester.pump();
        final eventsBeforeEnd = List<LdFeedbackEvent>.of(backend.events);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(backend.events, eventsBeforeEnd);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete), isEmpty);
        expect(rangeEndCalls, 1);
        expect(find.byType(Text), findsNothing);

        setOuterState(() => disabled = false);
        await tester.pumpAndSettle();
        expect(find.byType(Text), findsNothing);

        // Re-enabling leaves the slider interactive.
        final reenabledGesture = await tester.startGesture(
          Offset(rect.center.dx, rect.center.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await reenabledGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await reenabledGesture.up();
        await tester.pumpAndSettle();

        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 2);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(rangeEndCalls, 2);
      },
    );

    testWidgets(
      'mid-drag disable on high handle suppresses sliderComplete but still resets state and calls onRangeChangeEnd',
      (tester) async {
        final backend = _RecordingBackend();
        double low = 0.2;
        double high = 0.8;
        var rangeEndCalls = 0;
        var disabled = false;
        late StateSetter setOuterState;

        await tester.pumpWidget(
          _app(
            backend: backend,
            child: Center(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setOuterState = setState;
                    return LdSlider.range(
                      lowValue: low,
                      highValue: high,
                      disabled: disabled,
                      valueFormatter: (v) => 'range-tooltip-${(v * 10).round()}',
                      onRangeChanged: (l, h) => setState(() {
                        low = l;
                        high = h;
                      }),
                      onRangeChangeEnd: () => rangeEndCalls++,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(1)),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.byType(Text), findsOneWidget);

        setOuterState(() => disabled = true);
        await tester.pump();
        final eventsBeforeEnd = List<LdFeedbackEvent>.of(backend.events);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(backend.events, eventsBeforeEnd);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete), isEmpty);
        expect(rangeEndCalls, 1);
        expect(find.byType(Text), findsNothing);

        setOuterState(() => disabled = false);
        await tester.pumpAndSettle();
        expect(find.byType(Text), findsNothing);

        final reenabledGesture = await tester.startGesture(
          tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(1)),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await reenabledGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.byType(Text), findsOneWidget);
        await reenabledGesture.up();
        await tester.pumpAndSettle();

        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 2);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(rangeEndCalls, 2);
      },
    );

    testWidgets(
      'mid-drag disable on range fill suppresses sliderComplete but still resets state and calls onRangeChangeEnd',
      (tester) async {
        final backend = _RecordingBackend();
        double low = 0.2;
        double high = 0.8;
        var rangeEndCalls = 0;
        var disabled = false;
        late StateSetter setOuterState;

        await tester.pumpWidget(
          _app(
            backend: backend,
            child: Center(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setOuterState = setState;
                    return LdSlider.range(
                      lowValue: low,
                      highValue: high,
                      disabled: disabled,
                      allowRangeDrag: true,
                      valueFormatter: (v) => 'range-tooltip-${(v * 10).round()}',
                      onRangeChanged: (l, h) => setState(() {
                        low = l;
                        high = h;
                      }),
                      onRangeChangeEnd: () => rangeEndCalls++,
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
          Offset(rect.center.dx, rect.center.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.byType(Text), findsNWidgets(2));

        setOuterState(() => disabled = true);
        await tester.pump();
        final eventsBeforeEnd = List<LdFeedbackEvent>.of(backend.events);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(backend.events, eventsBeforeEnd);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete), isEmpty);
        expect(rangeEndCalls, 1);
        expect(find.byType(Text), findsNothing);

        setOuterState(() => disabled = false);
        await tester.pumpAndSettle();
        expect(find.byType(Text), findsNothing);

        final reenabledGesture = await tester.startGesture(
          Offset(rect.center.dx, rect.center.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await reenabledGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(find.byType(Text), findsNWidgets(2));
        await reenabledGesture.up();
        await tester.pumpAndSettle();

        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 2);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(rangeEndCalls, 2);
      },
    );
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

    Future<void> waitPastDragThrottle() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    testWidgets(
      'successful drag emits start/complete and preserves soft/rigid/heavy intensities',
      (tester) async {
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
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(backend.events.first, LdFeedbackEvent.sliderStart);
        expect(backend.events.last, LdFeedbackEvent.sliderComplete);
        expect(
          backend.events.where(
            (e) =>
                e == LdFeedbackEvent.sliderDrag ||
                e == LdFeedbackEvent.sliderThresholdReached,
          ),
          isEmpty,
          reason: 'confirmation slider preserves intensities as direct haptic primitives',
        );

        expect(backend.haptics, isNotEmpty);
        expect(backend.haptics.first, HapticsType.soft);
        expect(backend.haptics, contains(HapticsType.rigid));
        expect(
          backend.haptics.every(
            (type) => type == HapticsType.soft || type == HapticsType.rigid,
          ),
          isTrue,
        );
        expect(backend.haptics, isNot(contains(HapticsType.selection)));
        expect(hapticCalls, isEmpty);
      },
    );

    testWidgets(
      'drag throttle bounds repeated updates and threshold crossings stay immediate',
      (tester) async {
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

        final rect = tester.getRect(find.byType(LdConfirmationSlider));
        final gesture = await tester.startGesture(
          Offset(rect.left + 20, rect.center.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();

        // Below threshold: first update emits soft.
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump();
        expect(backend.haptics, [HapticsType.soft]);

        // Immediate update within 40 ms is throttled.
        await gesture.moveBy(const Offset(2, 0));
        await tester.pump();
        expect(backend.haptics, [HapticsType.soft]);

        // Leading edge expires after 40 ms -> soft again.
        await tester.runAsync(waitPastDragThrottle);
        await gesture.moveBy(const Offset(2, 0));
        await tester.pump();
        expect(backend.haptics, [HapticsType.soft, HapticsType.soft]);

        // Crossing the threshold fires rigid immediately, even inside the
        // throttle window, and resets the throttle.
        await gesture.moveBy(const Offset(200, 0));
        await tester.pump();
        expect(backend.haptics, [
          HapticsType.soft,
          HapticsType.soft,
          HapticsType.rigid,
        ]);

        // Immediate above-threshold update stays throttled.
        await gesture.moveBy(const Offset(2, 0));
        await tester.pump();
        expect(backend.haptics.where((type) => type == HapticsType.rigid).length, 1);

        // After the throttle window, above-threshold updates emit rigid.
        await tester.runAsync(waitPastDragThrottle);
        await gesture.moveBy(const Offset(2, 0));
        await tester.pump();
        expect(backend.haptics.where((type) => type == HapticsType.rigid).length, 2);

        await gesture.up();
        await settleConfirmation(tester);

        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderStart).length, 1);
        expect(backend.events.where((e) => e == LdFeedbackEvent.sliderComplete).length, 1);
        expect(backend.events.last, LdFeedbackEvent.sliderComplete);
        expect(
          backend.events.where(
            (e) =>
                e == LdFeedbackEvent.sliderDrag ||
                e == LdFeedbackEvent.sliderThresholdReached,
          ),
          isEmpty,
        );
      },
    );

    testWidgets(
      'default HapticFeedbackBackend receives medium/soft/rigid/heavy channel calls',
      (tester) async {
        final backend = HapticFeedbackBackend(platform: LdPlatform.ios);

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

        final rect = tester.getRect(find.byType(LdConfirmationSlider));
        final gesture = await tester.startGesture(
          Offset(rect.left + 20, rect.center.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(200, 0));
        await tester.pump();
        await gesture.up();
        await settleConfirmation(tester);

        expect(hapticCalls, ['medium', 'soft', 'rigid', 'heavy']);
      },
    );

    testWidgets('disabled slider emits zero events and haptics', (tester) async {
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
      expect(backend.haptics, isEmpty);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('global haptics opt-out forwards false config to events and primitives', (tester) async {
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
      expect(backend.haptics, isNotEmpty);
      expect(backend.hapticConfigs.every((c) => !c.hapticsEnabled), isTrue);
      expect(hapticCalls, isEmpty);
    });
  });
}
