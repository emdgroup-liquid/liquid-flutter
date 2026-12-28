import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/drawer_layout.dart';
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

class _ReorderItem with Identifiable<int> {
  _ReorderItem(this.id, this.label);

  @override
  final int id;
  final String label;
}

Widget _app({
  required Widget child,
  required LdFeedbackBackend backend,
  LdFeedbackConfig config = const LdFeedbackConfig(),
  LdPlatform? platform,
}) {
  ldDisableAnimations = true;
  final theme = LdTheme();
  if (platform != null) {
    theme.platform = platform;
  }
  return LdThemeProvider(
    theme: theme,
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

/// Runs a component interaction under both the default feedback config and the
/// global haptics opt-out, asserting the exact emitted event and effective
/// config in both cases.
void _componentFeedbackTest(
  String description, {
  required Widget Function(LdPlatform? platform) build,
  required Future<void> Function(WidgetTester tester) act,
  List<LdFeedbackEvent> expectedEvents = const [],
  List<HapticsType> expectedHaptics = const [],
  LdPlatform? platform,
}) {
  group(description, () {
    late List<String> hapticCalls;

    setUp(() {
      hapticCalls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('haptic_feedback'),
        (call) async {
          hapticCalls.add(call.method);
          return true;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('haptic_feedback'),
        null,
      );
    });

    testWidgets(
      'emits events $expectedEvents and haptics $expectedHaptics with default feedback config',
      (tester) async {
        final backend = _RecordingBackend();
        await tester.pumpWidget(
          _app(
            backend: backend,
            platform: platform,
            child: build(platform),
          ),
        );
        await tester.pumpAndSettle();

        await act(tester);
        await tester.pumpAndSettle();

        expect(backend.events, expectedEvents);
        expect(
          backend.configs.map((config) => config.hapticsEnabled),
          everyElement(isTrue),
        );
        expect(backend.haptics, expectedHaptics);
        expect(
          backend.hapticConfigs.map((config) => config.hapticsEnabled),
          everyElement(isTrue),
        );
        expect(hapticCalls, isEmpty);
      },
    );

    testWidgets('respects global haptics opt-out', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          platform: platform,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: build(platform),
        ),
      );
      await tester.pumpAndSettle();

      await act(tester);
      await tester.pumpAndSettle();

      expect(backend.events, expectedEvents);
      expect(backend.haptics, expectedHaptics);
      expect(
        backend.configs.map((config) => config.hapticsEnabled),
        everyElement(isFalse),
      );
      expect(
        backend.hapticConfigs.map((config) => config.hapticsEnabled),
        everyElement(isFalse),
      );
      expect(hapticCalls, isEmpty);
    });
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _componentFeedbackTest(
    'LdAccordion feedback',
    build: (_) => LdAccordion(
      itemCount: 2,
      headerBuilder: (context, n) => Text('Header $n'),
      childBuilder: (context, n) => SizedBox(height: 100, child: Text('Body $n')),
    ),
    act: (tester) => tester.tap(find.text('Header 0')),
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdCheckbox feedback',
    build: (_) => LdCheckbox(
      checked: false,
      label: 'Accept',
      onChanged: (_) {},
    ),
    act: (tester) => tester.tap(find.byKey(const Key('ldCheckbox_touchable'))),
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdRadio feedback',
    build: (_) => LdRadio(
      checked: false,
      label: 'Choice',
      onChanged: (_) {},
    ),
    act: (tester) => tester.tap(find.byType(LdRadio)),
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdSelect feedback',
    build: (_) => LdSelect<String>(
      value: 'test1',
      onChanged: (_) {},
      items: const [
        LdSelectItem(child: Text('test1'), value: 'test1'),
        LdSelectItem(child: Text('test2'), value: 'test2'),
      ],
    ),
    act: (tester) async {
      await tester.tap(find.byType(LdTouchableSurface));
      await tester.pumpAndSettle();
      await tester.tap(find.text('test2', skipOffstage: false).last);
    },
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdSwitch feedback',
    build: (_) => LdSwitch<String>(
      value: 'a',
      onChanged: (_) {},
      children: const {
        'a': Text('A'),
        'b': Text('B'),
      },
    ),
    act: (tester) => tester.tap(find.text('B')),
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdToggle feedback',
    build: (_) => LdToggle(
      checked: false,
      onChanged: (_) {},
    ),
    act: (tester) => tester.tap(find.byType(LdToggle)),
    expectedEvents: [LdFeedbackEvent.selection],
  );

  _componentFeedbackTest(
    'LdContextMenu feedback',
    platform: LdPlatform.android,
    build: (_) => LdContextMenu(
      builder: (context, isShuttle, trigger, isOpen, child) => const Text('Trigger'),
      menuBuilder: (context) => const SizedBox(
        width: 100,
        height: 100,
        child: Text('Menu'),
      ),
      child: const Text('Trigger'),
    ),
    act: (tester) => tester.longPress(find.text('Trigger')),
    expectedEvents: [LdFeedbackEvent.buttonTap],
  );

  _componentFeedbackTest(
    'LdDrawerLayout feedback',
    build: (_) => Builder(
      builder: (context) {
        final key = GlobalKey<LdDrawerLayoutState>();
        // Expose the key to the act step via a static holder is not possible
        // here, so the drawer test is written separately below.
        return LdDrawerLayout(
          key: key,
          reflowBreakpoint: 1200,
          drawerWidth: 250,
          drawerMinWidth: 200,
          onStateChange: (_) {},
          drawer: const SizedBox(width: 200, child: Text('Drawer')),
          body: const Text('Body'),
        );
      },
    ),
    act: (tester) async {
      final state = tester.state<LdDrawerLayoutState>(find.byType(LdDrawerLayout));
      state.openDrawer();
      await tester.pump();
      state.closeDrawer();
    },
    // Opening emits once. Closing removes the local history entry, whose
    // onRemove callback re-enters _hideDrawer, so the existing close path emits
    // twice; the migration preserves that call-site behavior.
    expectedEvents: [
      LdFeedbackEvent.selection,
      LdFeedbackEvent.selection,
      LdFeedbackEvent.selection,
    ],
  );

  // Reorder drag start emits the UI-only `sliderStart` event (medium impact
  // haptic, no sound cue under the default `liquid_feedback` mapper) instead
  // of a generic `thump` event or a direct haptic bypass.
  _componentFeedbackTest(
    'LdListReorderScope feedback',
    platform: LdPlatform.macos,
    build: (_) {
      final items = [
        _ReorderItem(1, 'Alpha'),
        _ReorderItem(2, 'Beta'),
      ];
      final paginator = LdPaginator<_ReorderItem, int>.fromList(items);
      addTearDown(paginator.dispose);
      return SizedBox(
        height: 300,
        child: LdListConfigProvider<_ReorderItem, int>(
          config: LdListConfig<_ReorderItem, int>(
            paginator: paginator,
            itemBuilder: (context, item, index) => LdListItem(
              title: Text(item.value.label),
            ),
          ),
          child: LdListReorderScope<_ReorderItem, int>(
            onReorder: (_, __, ___) async {},
            child: LdList<_ReorderItem, int>(),
          ),
        ),
      );
    },
    act: (tester) async {
      final gripFinder = find.byIcon(LucideIcons.gripHorizontal).first;
      final gesture = await tester.startGesture(tester.getCenter(gripFinder));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.up();
    },
    expectedEvents: [LdFeedbackEvent.sliderStart],
  );

  // Slidable commit crossing emits the UI-only `sliderComplete` event (heavy
  // impact haptic, no sound cue under the default `liquid_feedback` mapper)
  // instead of a generic/selection event or a direct haptic bypass.
  _componentFeedbackTest(
    'LdSlidableListItem feedback',
    build: (_) => SizedBox(
      width: 400,
      child: LdSlidableListItem(
        endActionPane: LdSlideActionPane(
          threshold: 1.0,
          actions: [
            LdSlideAction(
              icon: LucideIcons.archive,
              label: 'Archive',
              onTriggered: (_) {},
            ),
          ],
        ),
        child: const LdListItem(title: Text('Item')),
      ),
    ),
    act: (tester) => tester.drag(find.text('Item'), const Offset(-80, 0)),
    expectedEvents: [LdFeedbackEvent.sliderComplete],
  );

  testWidgets('disabled LdSlidableListItem emits no haptic feedback', (tester) async {
    final backend = _RecordingBackend();
    await tester.pumpWidget(
      _app(
        backend: backend,
        child: SizedBox(
          width: 400,
          child: LdSlidableListItem(
            enabled: false,
            endActionPane: LdSlideActionPane(
              threshold: 1.0,
              actions: [
                LdSlideAction(
                  icon: LucideIcons.archive,
                  label: 'Archive',
                  onTriggered: (_) {},
                ),
              ],
            ),
            child: const LdListItem(title: Text('Item')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('Item'), const Offset(-80, 0));
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, isEmpty);
  });
}
