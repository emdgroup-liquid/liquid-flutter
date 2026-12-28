import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

  group('LdButton feedback', () {
    Future<void> tapFailingButton(WidgetTester tester) async {
      await runZonedGuarded(() async {
        await tester.tap(find.byType(LdButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
      }, (_, __) {});
      await tester.pumpAndSettle();
    }

    testWidgets('button error emits exactly one buttonError event', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          child: LdButton(
            onPressed: () async => throw StateError('save failed'),
            child: const Text('Save'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapFailingButton(tester);

      expect(backend.events, [LdFeedbackEvent.buttonError]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('button error respects global haptics opt-out', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: LdButton(
            onPressed: () async => throw StateError('save failed'),
            child: const Text('Save'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapFailingButton(tester);

      expect(backend.events, [LdFeedbackEvent.buttonError]);
      expect(backend.configs.single.hapticsEnabled, isFalse);
      expect(hapticCalls, isEmpty);
    });
  });

  group('LdDatePicker feedback', () {
    Future<void> changeSelectedDate(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('date_picker_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('date_picker_sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('day_2023_1_15')));
      await tester.pumpAndSettle();
    }

    testWidgets('date picker page change emits selection event', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          child: SingleChildScrollView(
            child: LdDatePicker(
              label: 'Select Date',
              value: DateTime(2023, 1, 1),
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await changeSelectedDate(tester);

      expect(backend.events, [LdFeedbackEvent.selection]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('date picker respects global haptics opt-out', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: SingleChildScrollView(
            child: LdDatePicker(
              label: 'Select Date',
              value: DateTime(2023, 1, 1),
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await changeSelectedDate(tester);

      expect(backend.events, [LdFeedbackEvent.selection]);
      expect(backend.configs.single.hapticsEnabled, isFalse);
      expect(hapticCalls, isEmpty);
    });
  });

  group('LdTabNavigation feedback', () {
    final tabs = <LdNavigationTab>[
      LdNavigationTab(
        label: 'Home',
        icon: const Icon(LucideIcons.circle),
        route: '/home',
      ),
      LdNavigationTab(
        label: 'Search',
        icon: const Icon(LucideIcons.search),
        route: '/search',
      ),
      LdNavigationTab(
        label: 'Profile',
        icon: const Icon(LucideIcons.user),
        route: '/profile',
      ),
    ];

    Widget tabNavigation() {
      return LdScaffold(
        body: LdTabNavigation(
          tabs: tabs,
          activeRoute: '/home',
          onTabPressed: (_) {},
          child: const Center(child: Text('Body')),
        ),
      );
    }

    Future<void> dragIndicatorAcrossTab(WidgetTester tester) async {
      final indicator = find.byWidgetPredicate(
        (widget) => widget is GestureDetector && widget.onHorizontalDragEnd != null,
      );
      expect(indicator, findsOneWidget);

      final tabWidth = tester.getSize(indicator).width;
      await tester.timedDrag(
        indicator,
        Offset(tabWidth + 12, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('tab tap emits selection event', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(_app(backend: backend, child: tabNavigation()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      expect(backend.events, [LdFeedbackEvent.selection]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('tab drag crossing emits indicatorDrag event', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(_app(backend: backend, child: tabNavigation()));
      await tester.pumpAndSettle();

      await dragIndicatorAcrossTab(tester);

      expect(backend.events, [LdFeedbackEvent.indicatorDrag]);
      expect(backend.configs.single.hapticsEnabled, isTrue);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('tab gestures respect global haptics opt-out', (tester) async {
      final backend = _RecordingBackend();
      await tester.pumpWidget(
        _app(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          child: tabNavigation(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await dragIndicatorAcrossTab(tester);

      expect(backend.events, [
        LdFeedbackEvent.selection,
        LdFeedbackEvent.indicatorDrag,
      ]);
      expect(backend.configs.map((config) => config.hapticsEnabled), [false, false]);
      expect(hapticCalls, isEmpty);
    });
  });
}
