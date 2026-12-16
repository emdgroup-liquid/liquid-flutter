import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'utils.dart';

const _ids = ['a', 'b', 'c'];

/// Point outside every tooltip target, used to "leave to empty space".
const _emptySpace = Offset(600, 400);

/// Holds the injectable clock and the registry shared by the tooltips under
/// test.
///
/// [LdTooltip] measures hover time with the registry clock, and `tester.pump`
/// only advances fake async time — not `DateTime.now`. Driving both together
/// keeps the widget's elapsed measurement, the warm window and the tooltip's
/// own timers in sync, so the tests are deterministic and stay fast.
class _Harness {
  _Harness({LdTheme? theme}) : theme = theme ?? LdTheme();

  LdTheme theme;

  DateTime _now = DateTime.utc(2026);

  late final LdTooltipWarmthRegistry registry = LdTooltipWarmthRegistry(
    now: () => _now,
  );

  /// Builds the tooltip target tree.
  ///
  /// [materialTheme] lets a test pin the [ThemeData] snapshot separately from
  /// the live [theme], e.g. to prove runtime theme changes still win over a
  /// stale [ThemeData].
  Widget build(Widget child, {ThemeData? materialTheme}) {
    if (materialTheme == null) {
      return withLiquidTheme(
        ChangeNotifierProvider<LdTooltipWarmthRegistry>.value(
          value: registry,
          child: child,
        ),
        theme: theme,
      );
    }
    ldDisableAnimations = true;
    return LdThemeProvider(
      theme: theme,
      child: ChangeNotifierProvider<LdTooltipWarmthRegistry>.value(
        value: registry,
        child: MaterialApp(
          theme: materialTheme,
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: const MediaQueryData(size: Size(800, 1200)),
                child: SingleChildScrollView(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Advances the registry clock and fake async time by [duration].
  Future<void> advance(WidgetTester tester, Duration duration) async {
    _now = _now.add(duration);
    await tester.pump(duration);
  }
}

/// A row of tooltips, each with a 60x40 hover target.
Widget _targets({Duration? waitDuration}) {
  return SizedBox(
    width: 800,
    height: 120,
    child: Stack(
      children: [
        for (var i = 0; i < _ids.length; i++)
          Positioned(
            left: 40.0 + i * 120,
            top: 20,
            child: LdTooltip(
              key: ValueKey('tooltip-${_ids[i]}'),
              message: 'Tooltip ${_ids[i]}',
              waitDuration: waitDuration,
              child: SizedBox(
                key: ValueKey('target-${_ids[i]}'),
                width: 60,
                height: 40,
              ),
            ),
          ),
      ],
    ),
  );
}

Offset _centerOf(WidgetTester tester, String id) {
  return tester.getCenter(find.byKey(ValueKey('target-$id')));
}

/// Starts a mouse gesture parked on empty space.
Future<TestGesture> _mouse(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: _emptySpace);
  addTearDown(gesture.removePointer);
  await tester.pump();
  return gesture;
}

Future<void> _hover(WidgetTester tester, TestGesture gesture, String id) async {
  await gesture.moveTo(_centerOf(tester, id));
  await tester.pump();
}

Future<void> _hoverEmptySpace(
  WidgetTester tester,
  TestGesture gesture,
) async {
  await gesture.moveTo(_emptySpace);
  await tester.pump();
}

/// Moves away from a shown tooltip and lets the exit animation finish.
Future<void> _dismiss(
  WidgetTester tester,
  _Harness harness,
  TestGesture gesture,
  String id,
) async {
  await _hoverEmptySpace(tester, gesture);
  // Material's default 100 ms dismiss delay, then the fade-out.
  await harness.advance(tester, const Duration(milliseconds: 100));
  await harness.advance(tester, const Duration(milliseconds: 50));
  expect(
    find.text('Tooltip $id'),
    findsNothing,
    reason: 'the tooltip overlay must be gone before the warm window starts',
  );
}

void main() {
  group('LdTooltip cold hover', () {
    testWidgets('waits 500 ms by default', (tester) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');

      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip a'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip a'), findsOneWidget);
    });

    testWidgets('honours a custom tooltipInitialDelay', (tester) async {
      final theme = LdTheme()..tooltipInitialDelay = const Duration(milliseconds: 300);
      final harness = _Harness(theme: theme);
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');

      await harness.advance(tester, const Duration(milliseconds: 250));
      expect(find.text('Tooltip a'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 50));
      expect(find.text('Tooltip a'), findsOneWidget);
    });

    testWidgets('an explicit waitDuration still wins while cold', (
      tester,
    ) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(
        harness.build(
          _targets(waitDuration: const Duration(milliseconds: 200)),
        ),
      );
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');

      await harness.advance(tester, const Duration(milliseconds: 150));
      expect(find.text('Tooltip a'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 50));
      expect(find.text('Tooltip a'), findsOneWidget);
    });
  });

  group('LdTooltip warm-up', () {
    testWidgets(
      'a shown tooltip warms the next hover inside the warm window',
      (tester) async {
        final harness = _Harness();
        addTearDown(harness.registry.dispose);
        await tester.pumpWidget(harness.build(_targets()));
        final gesture = await _mouse(tester);

        // Cold hover for the full initial delay, so the tooltip is shown.
        await _hover(tester, gesture, 'a');
        await harness.advance(tester, const Duration(milliseconds: 500));
        expect(find.text('Tooltip a'), findsOneWidget);

        // Leave to empty space and wait for the tooltip to hide.
        await _dismiss(tester, harness, gesture, 'a');

        // Hover B right away: the app is warm, so no initial delay applies.
        await _hover(tester, gesture, 'b');
        await tester.pump(const Duration(milliseconds: 1));
        expect(find.text('Tooltip b'), findsOneWidget);
      },
    );

    testWidgets('a 700 ms gap goes cold again', (tester) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);

      // A 700 ms gap after the dismissal is outside the 500 ms warm window.
      await _dismiss(tester, harness, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 550));

      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip b'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip b'), findsOneWidget);
    });

    testWidgets('a 50 ms brush does not warm the next hover', (tester) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 50));
      expect(find.text('Tooltip a'), findsNothing);

      await _dismiss(tester, harness, gesture, 'a');

      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip b'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip b'), findsOneWidget);
    });

    testWidgets('an unfinished cold hover does not warm either', (
      tester,
    ) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      // 499 ms is one millisecond short of the delay.
      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 499));
      expect(find.text('Tooltip a'), findsNothing);

      await _dismiss(tester, harness, gesture, 'a');

      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip b'), findsNothing);
    });

    testWidgets(
        'sliding from a visible tooltip stays instant and '
        'refreshes the warm window', (tester) async {
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);

      // Slide directly from A to B: Material dismisses A with a zero delay
      // because another tooltip is already open.
      await _hover(tester, gesture, 'b');
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Tooltip b'), findsOneWidget);

      // Leaving B refreshes the warm window. 450 ms after the dismissal C is
      // still inside the 500 ms window, so it is instant...
      await _dismiss(tester, harness, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 300));
      await _hover(tester, gesture, 'c');
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Tooltip c'), findsOneWidget);
    });

    testWidgets('a custom warm delay is used while warm', (tester) async {
      final harness = _Harness(
        theme: LdTheme()..tooltipWarmDelay = const Duration(milliseconds: 250),
      );
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);
      await _dismiss(tester, harness, gesture, 'a');

      // Warm: the next tooltip waits the configured warm delay, not 500 ms.
      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 200));
      expect(find.text('Tooltip b'), findsNothing);

      await harness.advance(tester, const Duration(milliseconds: 50));
      expect(find.text('Tooltip b'), findsOneWidget);
    });

    testWidgets('a brush while warm does not refresh a non-zero warm delay', (
      tester,
    ) async {
      final harness = _Harness(
        theme: LdTheme()..tooltipWarmDelay = const Duration(milliseconds: 250),
      );
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);
      await _dismiss(tester, harness, gesture, 'a');

      // Warm hover on B that ends before the warm delay: nothing was shown, so
      // the original warm window must not be refreshed.
      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip b'), findsNothing);
      await _hoverEmptySpace(tester, gesture);

      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(
        harness.registry.isWarm(),
        isFalse,
        reason: 'a hover shorter than the warm delay must not extend warmth',
      );

      await _hover(tester, gesture, 'c');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip c'), findsNothing);
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip c'), findsOneWidget);
    });

    testWidgets('a custom warm window bounds the warm state', (tester) async {
      final harness = _Harness(
        theme: LdTheme()..tooltipWarmWindow = const Duration(milliseconds: 100),
      );
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);
      await _dismiss(tester, harness, gesture, 'a');

      // The 500 ms default would still be warm here; the 100 ms window is not.
      await harness.advance(tester, const Duration(milliseconds: 150));
      expect(harness.registry.isWarm(), isFalse);

      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip b'), findsNothing);
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(find.text('Tooltip b'), findsOneWidget);
    });
  });

  group('LdTooltip fallbacks', () {
    testWidgets('works under a bare MaterialApp with the default timings', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.ltr,
              child: _targets(),
            ),
          ),
        ),
      );
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');

      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Tooltip a'), findsNothing);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Tooltip a'), findsOneWidget);
    });

    testWidgets('renders nothing for an empty message', (tester) async {
      await tester.pumpWidget(
        withLiquidTheme(
          const LdTooltip(
            message: '',
            child: SizedBox(
              key: ValueKey('target-empty'),
              width: 60,
              height: 40,
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('target-empty')), findsOneWidget);
    });

    testWidgets('works without a child', (tester) async {
      await tester.pumpWidget(withLiquidTheme(const LdTooltip(message: 'Hi')));
      expect(tester.takeException(), isNull);
    });
  });

  group('LdTooltip runtime changes', () {
    testWidgets('a new tooltipInitialDelay applies to the next hover', (
      tester,
    ) async {
      final theme = LdTheme();
      final harness = _Harness(theme: theme);
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      // Cold hover with the default 500 ms.
      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 400));
      expect(find.text('Tooltip a'), findsNothing);
      await _hoverEmptySpace(tester, gesture);

      theme.tooltipInitialDelay = const Duration(seconds: 1);
      await tester.pump();

      await _hover(tester, gesture, 'b');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(
        find.text('Tooltip b'),
        findsNothing,
        reason: 'the old 500 ms delay must not apply any more',
      );

      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip b'), findsOneWidget);
    });

    testWidgets(
      'a live tooltipInitialDelay wins over an earlier Material theme snapshot',
      (tester) async {
        final theme = LdTheme();
        final harness = _Harness(theme: theme);
        addTearDown(harness.registry.dispose);

        // Apps that build the Material theme once get a frozen
        // TooltipThemeData.waitDuration derived from the initial 500 ms.
        final snapshot = getMaterialTheme(LdTheme());
        await tester.pumpWidget(
          harness.build(_targets(), materialTheme: snapshot),
        );
        final gesture = await _mouse(tester);

        theme.tooltipInitialDelay = const Duration(seconds: 1);
        await tester.pump();

        await _hover(tester, gesture, 'a');
        await harness.advance(tester, const Duration(milliseconds: 500));
        expect(
          find.text('Tooltip a'),
          findsNothing,
          reason: 'the stale TooltipThemeData must not beat the live theme',
        );

        await harness.advance(tester, const Duration(milliseconds: 500));
        expect(find.text('Tooltip a'), findsOneWidget);
      },
    );

    testWidgets('a replaced LdTheme instance applies to the next hover', (
      tester,
    ) async {
      final harness = _Harness(
        theme: LdTheme()..tooltipInitialDelay = const Duration(milliseconds: 100),
      );
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(harness.build(_targets()));
      final gesture = await _mouse(tester);

      // LdThemeProvider is documented to accept a new theme instance.
      harness.theme = LdTheme()..tooltipInitialDelay = const Duration(seconds: 1);
      await tester.pumpWidget(harness.build(_targets()));
      await tester.pump();

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(
        find.text('Tooltip a'),
        findsNothing,
        reason: 'the replaced theme must be picked up, not the 100 ms one',
      );

      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);
    });
  });

  group('LdTooltip semantics', () {
    testWidgets('keeps Semantics(tooltip:) without duplicating the text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        withLiquidTheme(
          const LdTooltip(
            message: 'Save',
            child: SizedBox(
              key: ValueKey('target-semantics'),
              width: 60,
              height: 40,
            ),
          ),
        ),
      );

      final node = tester.getSemantics(
        find.byKey(const ValueKey('target-semantics')),
      );
      expect(node.tooltip, 'Save');

      var tooltipLabels = 0;
      void visit(SemanticsNode node) {
        if (node.tooltip == 'Save') {
          tooltipLabels++;
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      // Walk the whole tree from the root above the target, so a duplicated
      // tooltip label anywhere would be counted.
      var root = node;
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);
      expect(tooltipLabels, 1);

      semantics.dispose();
    });

    testWidgets('excludeFromSemantics removes the tooltip label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        withLiquidTheme(
          const LdTooltip(
            message: 'Save',
            excludeFromSemantics: true,
            child: SizedBox(
              key: ValueKey('target-excluded'),
              width: 60,
              height: 40,
            ),
          ),
        ),
      );

      final node = tester.getSemantics(
        find.byKey(const ValueKey('target-excluded')),
      );
      expect(node.tooltip, isEmpty);

      semantics.dispose();
    });
  });

  group('LdTooltip lifecycle', () {
    testWidgets('forwards onTriggered', (tester) async {
      var triggered = 0;
      final harness = _Harness();
      addTearDown(harness.registry.dispose);
      await tester.pumpWidget(
        harness.build(
          LdTooltip(
            message: 'Tooltip a',
            onTriggered: () => triggered++,
            child: SizedBox(
              key: const ValueKey('target-a'),
              width: 60,
              height: 40,
            ),
          ),
        ),
      );
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      await harness.advance(tester, const Duration(milliseconds: 500));
      expect(find.text('Tooltip a'), findsOneWidget);

      // Long press is Material's default trigger mode; it also fires
      // onTriggered through the forwarded callback.
      final touch = await tester.createGesture();
      await touch.down(_centerOf(tester, 'a'));
      await tester.pump(const Duration(milliseconds: 500));
      await touch.up();
      await tester.pumpAndSettle();
      expect(triggered, 1);
    });

    testWidgets('disposes the private registry used without a provider', (
      tester,
    ) async {
      // Every test is also a "no pending timers after teardown" test: the test
      // binding fails any test that leaves a [Timer] behind. This one makes the
      // fallback registry schedule its expiry timer and checks that unmounting
      // the tooltip cancels it.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: LdTooltip(
                  message: 'Tooltip a',
                  child: SizedBox(
                    key: ValueKey('target-a'),
                    width: 60,
                    height: 40,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final gesture = await _mouse(tester);

      await _hover(tester, gesture, 'a');
      // The registry falls back to DateTime.now here, so let real time pass
      // beyond the initial delay before leaving.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pump();
      await _hoverEmptySpace(tester, gesture);

      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('LdTooltip inside LdReveal', () {
    testWidgets('a collapsing control cannot warm the registry', (
      tester,
    ) async {
      // [withLiquidTheme] disables animations globally; enable them so the
      // collapse takes several frames and actually exposes the bug window.
      ldDisableAnimations = false;
      addTearDown(() => ldDisableAnimations = true);

      final harness = _Harness(
        theme: LdTheme()..tooltipInitialDelay = const Duration(milliseconds: 10),
      );
      final revealed = ValueNotifier<bool>(true);
      addTearDown(revealed.dispose);

      const target = ValueKey('reveal-target');

      await tester.pumpWidget(
        LdThemeProvider(
          theme: harness.theme,
          child: ChangeNotifierProvider<LdTooltipWarmthRegistry>.value(
            value: harness.registry,
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: revealed,
                    builder: (context, value, _) => LdReveal.quick(
                      revealed: value,
                      // The guard LdSpeedReader puts around its collapsing
                      // transport buttons.
                      child: IgnorePointer(
                        ignoring: !value,
                        child: const LdTooltip(
                          message: 'Collapsing',
                          child: SizedBox(
                            key: target,
                            width: 100,
                            height: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      // Let the initial reveal animation settle at full size.
      await tester.pump(const Duration(seconds: 1));

      final gesture = await _mouse(tester);

      // Collapse and hover while the control still occupies (most of) its
      // space. Without the [IgnorePointer] guard [LdSpeedReader] puts around
      // its transport buttons this hover shows the tooltip and, on leave,
      // warms the registry.
      revealed.value = false;
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveTo(tester.getCenter(find.byKey(target)));
      // Advances the registry clock with the fake timers, so the hover counts
      // as "shown" if the enter was accepted.
      await harness.advance(tester, const Duration(milliseconds: 20));

      expect(
        find.text('Collapsing'),
        findsNothing,
        reason: 'a control that is collapsing must not show its tooltip',
      );

      // Leaving is what marks the registry warm, had the enter above been
      // accepted.
      await _hoverEmptySpace(tester, gesture);
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        harness.registry.isWarm(),
        isFalse,
        reason: 'a hidden control must not warm the shared registry',
      );

      // Finishing the collapse after the hover must not warm it retroactively
      // either.
      await tester.pump(const Duration(seconds: 1));
      expect(harness.registry.isWarm(), isFalse);
      expect(find.text('Collapsing'), findsNothing);
    });
  });

  group('LdSpeedReader transport controls', () {
    testWidgets('a collapsing transport control cannot warm the registry', (
      tester,
    ) async {
      // [withLiquidTheme] disables animations globally; enable them so the
      // collapse takes several frames.
      ldDisableAnimations = false;
      addTearDown(() => ldDisableAnimations = true);

      final harness = _Harness(
        theme: LdTheme()..tooltipInitialDelay = const Duration(milliseconds: 10),
      );
      addTearDown(harness.registry.dispose);
      final controller = LdSpeedReaderController(
        text: 'One two three. Four five six.',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        LdThemeProvider(
          theme: harness.theme,
          child: ChangeNotifierProvider<LdTooltipWarmthRegistry>.value(
            value: harness.registry,
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 600,
                    child: LdSpeedReader(controller: controller),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      // Let the initial reveal animation settle at full size.
      await tester.pump(const Duration(seconds: 1));

      final gesture = await _mouse(tester);

      // Start reading: the Start transport control collapses while it still
      // occupies space. Hovering it mid-collapse must not show its tooltip.
      controller.start();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveTo(tester.getCenter(find.byIcon(LucideIcons.play)));
      await harness.advance(tester, const Duration(milliseconds: 20));

      expect(
        find.text('Start'),
        findsNothing,
        reason: 'a control that is collapsing must not show its tooltip',
      );

      await _hoverEmptySpace(tester, gesture);
      await harness.advance(tester, const Duration(milliseconds: 20));
      expect(
        harness.registry.isWarm(),
        isFalse,
        reason: 'the collapsing Start control must not warm the shared registry',
      );

      // Let the controller's start delay fire, then stop its word timer so the
      // test leaves no pending timers behind.
      await tester.pump(const Duration(seconds: 1));
      controller.pause();
      await tester.pump();
    });
  });
}
