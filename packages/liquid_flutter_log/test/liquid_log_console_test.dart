import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({
  required LiquidLogController controller,
  required Widget child,
  Locale? locale,
}) {
  ldDisableAnimations = true;
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: liquidLocalizationsDelegates,
        supportedLocales: LiquidLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'the embeddable console lists message, level, source, and timestamp',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(
      LiquidLogEntry(
        timestamp: DateTime(2026, 12, 7, 12, 34, 56, 789),
        level: LiquidLogLevel.warning,
        source: 'checkout',
        message: 'Cart total changed',
      ),
    );

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsole')), findsOneWidget);
    expect(find.byKey(const ValueKey('liquidLogConsoleList')), findsOneWidget);
    expect(find.text('Cart total changed'), findsOneWidget);
    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('checkout'), findsOneWidget);
    expect(find.text('2026-12-07 12:34:56.789'), findsOneWidget);
  });

  testWidgets(
      'the pinned filter bar clears the attached app bar instead of sliding under it',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.logger('checkout').info('Cart total changed');

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    final title = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('liquidLogConsole')),
        matching: find.text('Log console'),
      ),
    );
    final search = tester.getRect(
      find.byKey(const ValueKey('liquidLogConsoleSearch')),
    );

    expect(search.top, greaterThanOrEqualTo(title.bottom));
  });

  testWidgets('new entries appear live without reopening the console',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Live entry'), findsNothing);

    controller.logger('app').info('Live entry');
    await tester.pumpAndSettle();

    expect(find.text('Live entry'), findsOneWidget);
  });

  testWidgets('rebinds when the enclosing scope swaps controllers', (tester) async {
    final first = LiquidLogController();
    addTearDown(first.dispose);
    final second = LiquidLogController();
    addTearDown(second.dispose);

    await tester.pumpWidget(
      _app(controller: first, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _app(controller: second, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    second.logger('app').info('Second controller entry');
    await tester.pumpAndSettle();
    expect(find.text('Second controller entry'), findsOneWidget);

    first.logger('app').info('First controller entry');
    await tester.pumpAndSettle();
    expect(find.text('First controller entry'), findsNothing);
  });

  testWidgets('an empty console shows a localized empty state', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('liquidLogConsoleEmpty')),
      findsOneWidget,
    );
    expect(find.text('No log entries yet'), findsOneWidget);
    expect(
      find.text('Interactions and diagnostics appear here as they happen.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('liquidLogConsoleList')), findsNothing);

    controller.logger('app').info('First entry');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsoleEmpty')), findsNothing);
    expect(find.byKey(const ValueKey('liquidLogConsoleList')), findsOneWidget);
    expect(find.text('First entry'), findsOneWidget);
  });

  testWidgets(
      'a level filter can hide every entry and shows the filtered empty state',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.logger('app').info('Hidden entry');

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: const LiquidLogConsole(
          initialLevelFilter: LiquidLogLevel.error,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('liquidLogConsoleFilteredEmpty')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('liquidLogConsoleEmpty')), findsNothing);
    expect(find.byKey(const ValueKey('liquidLogConsoleList')), findsNothing);
    expect(find.text('Hidden entry'), findsNothing);
    expect(find.text('No entries match the current filter'), findsOneWidget);

    controller.logger('app').error('Visible entry');
    await tester.pumpAndSettle();

    expect(find.text('Visible entry'), findsOneWidget);
    expect(find.byKey(const ValueKey('liquidLogConsoleFilteredEmpty')),
        findsNothing);
    expect(find.byKey(const ValueKey('liquidLogConsoleList')), findsOneWidget);
  });

  testWidgets('clearing asks for confirmation and then clears the entries',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.logger('app').info('Keep or clear');

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Keep or clear'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleClear')));
    await tester.pumpAndSettle();

    // The confirmation is open and nothing has been cleared yet.
    expect(find.text('Clear all log entries?'), findsOneWidget);
    expect(controller.entries, hasLength(1));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(1));
    expect(find.text('Keep or clear'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleClear')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(controller.entries, isEmpty);
    expect(find.text('Keep or clear'), findsNothing);
    expect(find.byKey(const ValueKey('liquidLogConsoleEmpty')), findsOneWidget);
  });

  testWidgets('showLiquidLogConsole opens the console as a modal route',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.logger('app').info('From the modal');

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => showLiquidLogConsole(context),
            child: const Text('open console'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsoleModal')), findsNothing);

    await tester.tap(find.text('open console'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsoleModal')), findsOneWidget);
    expect(find.byKey(const ValueKey('liquidLogConsole')), findsOneWidget);
    expect(find.text('Log console'), findsOneWidget);
    expect(find.text('From the modal'), findsOneWidget);
  });

  testWidgets('console chrome is localized through LiquidLocalizations',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        locale: const Locale('de'),
        child: const LiquidLogConsole(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Log-Konsole'), findsOneWidget);
    expect(find.text('Noch keine Log-Einträge'), findsOneWidget);
    expect(
      find.text(
        'Interaktionen und Diagnosen erscheinen hier, sobald sie passieren.',
      ),
      findsOneWidget,
    );
    expect(find.text('Log console'), findsNothing);

    controller.logger('app').error('Boom');
    await tester.pumpAndSettle();

    expect(find.text('Fehler'), findsOneWidget);
    expect(find.text('Boom'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleClear')));
    await tester.pumpAndSettle();

    expect(find.text('Alle Log-Einträge löschen?'), findsOneWidget);
    expect(find.text('Bestätigen'), findsOneWidget);
  });

  testWidgets('error entries are visibly marked with error context',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(
      LiquidLogEntry(
        timestamp: DateTime(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.error,
        source: 'app',
        message: 'Save failed',
        error: Exception('boom'),
        stackTrace: StackTrace.fromString('#0 frame-a\n#1 frame-b'),
      ),
    );

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
    expect(find.text('Save failed'), findsOneWidget);
    expect(find.text('Exception: boom'), findsOneWidget);
    expect(find.textContaining('frame-a'), findsOneWidget);
  });

  testWidgets('showStackTraces false hides stack traces but keeps the error',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(
      LiquidLogEntry(
        timestamp: DateTime(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.error,
        source: 'app',
        message: 'Save failed',
        error: Exception('boom'),
        stackTrace: StackTrace.fromString('#0 frame-a\n#1 frame-b'),
      ),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: const LiquidLogConsole(showStackTraces: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Exception: boom'), findsOneWidget);
    expect(find.textContaining('frame-a'), findsNothing);
  });

  group('filtering and search', () {
    testWidgets('the level filter offers every level plus an all-levels view',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.logger('app').debug('Debug entry');
      controller.logger('app').info('Info entry');
      controller.logger('app').fatal('Fatal entry');

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Debug entry'), findsOneWidget);
      expect(find.text('Info entry'), findsOneWidget);
      expect(find.text('Fatal entry'), findsOneWidget);

      await _openFilter(tester, 'liquidLogConsoleLevelFilter');

      expect(
        find.byKey(const ValueKey('liquidLogConsoleLevelFilter.all')),
        findsOneWidget,
      );
      for (final level in LiquidLogLevel.values) {
        expect(
          find.byKey(ValueKey('liquidLogConsoleLevelFilter.${level.name}')),
          findsOneWidget,
          reason: 'missing level option for ${level.name}',
        );
      }

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleLevelFilter.error')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Debug entry'), findsNothing);
      expect(find.text('Info entry'), findsNothing);
      expect(find.text('Fatal entry'), findsOneWidget);

      await _openFilter(tester, 'liquidLogConsoleLevelFilter');
      await tester
          .tap(find.byKey(const ValueKey('liquidLogConsoleLevelFilter.all')));
      await tester.pumpAndSettle();

      expect(find.text('Debug entry'), findsOneWidget);
      expect(find.text('Info entry'), findsOneWidget);
      expect(find.text('Fatal entry'), findsOneWidget);
    });

    testWidgets('text search matches message, source, route, and identity',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 5),
          level: LiquidLogLevel.info,
          source: 'cart',
          message: 'Checkout completed',
          route: '/cart',
          componentType: 'button',
          componentId: 'save',
        ),
      );
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 6),
          level: LiquidLogLevel.info,
          source: 'clock',
          message: 'Idle tick',
        ),
      );

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await _enterSearch(tester, 'checkout');
      expect(find.text('Checkout completed'), findsOneWidget);
      expect(find.text('Idle tick'), findsNothing);

      await _enterSearch(tester, 'cart');
      expect(find.text('Checkout completed'), findsOneWidget);
      expect(find.text('Idle tick'), findsNothing);

      await _enterSearch(tester, 'save');
      expect(find.text('Checkout completed'), findsOneWidget);
      expect(find.text('Idle tick'), findsNothing);

      await _enterSearch(tester, 'no-such-entry');
      expect(find.text('Checkout completed'), findsNothing);
      expect(find.text('Idle tick'), findsNothing);
      expect(
        find.byKey(const ValueKey('liquidLogConsoleFilteredEmpty')),
        findsOneWidget,
      );

      await _enterSearch(tester, '');
      expect(find.text('Checkout completed'), findsOneWidget);
      expect(find.text('Idle tick'), findsOneWidget);
    });

    testWidgets('the source filter is derived from the available entries',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.logger('alpha').info('Alpha entry');
      controller.logger('beta').info('Beta entry');

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await _openFilter(tester, 'liquidLogConsoleSourceFilter');

      expect(
        find.byKey(const ValueKey('liquidLogConsoleSourceFilter.alpha')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('liquidLogConsoleSourceFilter.beta')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleSourceFilter.alpha')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alpha entry'), findsOneWidget);
      expect(find.text('Beta entry'), findsNothing);

      await _openFilter(tester, 'liquidLogConsoleSourceFilter');
      await tester
          .tap(find.byKey(const ValueKey('liquidLogConsoleSourceFilter.all')));
      await tester.pumpAndSettle();

      expect(find.text('Alpha entry'), findsOneWidget);
      expect(find.text('Beta entry'), findsOneWidget);
    });

    testWidgets('the route filter is derived from the available entries',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 5),
          level: LiquidLogLevel.info,
          source: 'app',
          message: 'On settings',
          route: '/settings',
        ),
      );
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 6),
          level: LiquidLogLevel.info,
          source: 'app',
          message: 'On profile',
          route: '/profile',
        ),
      );

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await _openFilter(tester, 'liquidLogConsoleRouteFilter');

      expect(
        find.byKey(const ValueKey('liquidLogConsoleRouteFilter./settings')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('liquidLogConsoleRouteFilter./profile')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleRouteFilter./settings')),
      );
      await tester.pumpAndSettle();

      expect(find.text('On settings'), findsOneWidget);
      expect(find.text('On profile'), findsNothing);
    });

    testWidgets('the component filter is derived from available identities',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 5),
          level: LiquidLogLevel.info,
          source: 'liquid',
          message: 'Save pressed',
          componentType: 'button',
          componentId: 'save',
        ),
      );
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 6),
          level: LiquidLogLevel.info,
          source: 'liquid',
          message: 'Cancel pressed',
          componentType: 'button',
          componentId: 'cancel',
        ),
      );

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await _openFilter(tester, 'liquidLogConsoleComponentFilter');

      expect(
        find.byKey(const ValueKey('liquidLogConsoleComponentFilter.save')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('liquidLogConsoleComponentFilter.cancel')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleComponentFilter.save')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Save pressed'), findsOneWidget);
      expect(find.text('Cancel pressed'), findsNothing);
    });
  });

  group('structured details', () {
    LiquidLogEntry fullEntry() => LiquidLogEntry(
          timestamp: DateTime(2026, 12, 7, 12, 34, 56, 789),
          level: LiquidLogLevel.error,
          source: 'liquid',
          message: 'Button "save" pressed',
          category: 'interaction',
          action: 'pressed',
          componentType: 'button',
          componentId: 'save',
          route: '/settings',
          value: 'ascending',
          attributes: const {'policy': 'committed', 'count': 2},
          error: Exception('boom'),
          stackTrace: StackTrace.fromString('#0 frame-a\n#1 frame-b'),
        );

    testWidgets('tapping an entry shows its structured context',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(fullEntry());

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleEntry.0')),
      );
      await tester.pumpAndSettle();

      final details = find.byKey(
        const ValueKey('liquidLogConsoleDetails'),
      );
      expect(details, findsOneWidget);

      Finder inDetails(Finder finder) =>
          find.descendant(of: details, matching: finder);

      expect(find.text('Log entry'), findsOneWidget);
      expect(inDetails(find.text('Timestamp')), findsOneWidget);
      expect(
        inDetails(find.text('2026-12-07 12:34:56.789')),
        findsOneWidget,
      );
      expect(inDetails(find.text('Level')), findsOneWidget);
      expect(inDetails(find.text('Source')), findsOneWidget);
      expect(inDetails(find.text('liquid')), findsOneWidget);
      expect(inDetails(find.text('Category')), findsOneWidget);
      expect(inDetails(find.text('interaction')), findsOneWidget);
      expect(inDetails(find.text('Action')), findsOneWidget);
      expect(inDetails(find.text('pressed')), findsOneWidget);
      expect(inDetails(find.text('Component type')), findsOneWidget);
      expect(inDetails(find.text('button')), findsOneWidget);
      expect(inDetails(find.text('Component identity')), findsOneWidget);
      expect(inDetails(find.text('save')), findsOneWidget);
      expect(inDetails(find.text('Route')), findsOneWidget);
      expect(inDetails(find.text('/settings')), findsOneWidget);
      expect(inDetails(find.text('Value')), findsOneWidget);
      expect(inDetails(find.text('ascending')), findsOneWidget);
      expect(inDetails(find.text('Attributes')), findsOneWidget);
      expect(inDetails(find.textContaining('policy')), findsOneWidget);
      expect(inDetails(find.textContaining('committed')), findsOneWidget);
      // The level value and the error field label both read "Error".
      expect(inDetails(find.text('Error')), findsNWidgets(2));
      expect(inDetails(find.text('Exception: boom')), findsOneWidget);
      expect(inDetails(find.text('Stack trace')), findsOneWidget);
      expect(inDetails(find.textContaining('frame-a')), findsOneWidget);
    });

    testWidgets('showStackTraces false hides the detail stack trace',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(fullEntry());

      await tester.pumpWidget(
        _app(
          controller: controller,
          child: const LiquidLogConsole(showStackTraces: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleEntry.0')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('liquidLogConsoleDetails')),
        findsOneWidget,
      );
      expect(find.text('Exception: boom'), findsWidgets);
      expect(find.text('Stack trace'), findsNothing);
      expect(find.textContaining('frame-a'), findsNothing);
    });

    testWidgets('entries without optional context only show their core fields',
        (tester) async {
      final controller = LiquidLogController();
      addTearDown(controller.dispose);
      controller.log.record(
        LiquidLogEntry(
          timestamp: DateTime(2026, 1, 2, 3, 4, 5),
          level: LiquidLogLevel.info,
          source: 'app',
          message: 'Plain entry',
        ),
      );

      await tester.pumpWidget(
        _app(controller: controller, child: const LiquidLogConsole()),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('liquidLogConsoleEntry.0')),
      );
      await tester.pumpAndSettle();

      final details = find.byKey(
        const ValueKey('liquidLogConsoleDetails'),
      );
      expect(details, findsOneWidget);

      Finder inDetails(Finder finder) =>
          find.descendant(of: details, matching: finder);

      expect(inDetails(find.text('Plain entry')), findsOneWidget);
      expect(inDetails(find.text('Category')), findsNothing);
      expect(inDetails(find.text('Action')), findsNothing);
      expect(inDetails(find.text('Component type')), findsNothing);
      expect(inDetails(find.text('Component identity')), findsNothing);
      expect(inDetails(find.text('Route')), findsNothing);
      expect(inDetails(find.text('Value')), findsNothing);
      expect(inDetails(find.text('Attributes')), findsNothing);
      expect(inDetails(find.text('Error')), findsNothing);
      expect(inDetails(find.text('Stack trace')), findsNothing);
    });
  });

  testWidgets('live updates keep the users scroll position', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    for (var index = 0; index < 50; index++) {
      controller.logger('app').info('Entry $index');
    }

    await tester.pumpWidget(
      _app(controller: controller, child: const LiquidLogConsole()),
    );
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('liquidLogConsoleList')),
      matching: find.byType(Scrollable),
    );
    await tester.drag(
      find.byKey(const ValueKey('liquidLogConsoleList')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    final offset = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offset, greaterThan(0));

    controller.logger('app').info('Live arrival');
    await tester.pumpAndSettle();

    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      offset,
    );
  });

  testWidgets('new filter and detail chrome is localized', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.logger('app').info('Eintrag');

    await tester.pumpWidget(
      _app(
        controller: controller,
        locale: const Locale('de'),
        child: const LiquidLogConsole(),
      ),
    );
    await tester.pumpAndSettle();

    await _openFilter(tester, 'liquidLogConsoleLevelFilter');
    expect(find.text('Alle Stufen'), findsWidgets);
    expect(find.text('Stufe'), findsWidgets);

    await tester
        .tap(find.byKey(const ValueKey('liquidLogConsoleLevelFilter.all')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleEntry.0')));
    await tester.pumpAndSettle();

    final details = find.byKey(const ValueKey('liquidLogConsoleDetails'));
    expect(
      find.descendant(of: details, matching: find.text('Log-Eintrag')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: details, matching: find.text('Zeitstempel')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: details, matching: find.text('Quelle')),
      findsOneWidget,
    );
  });
}

Future<void> _openFilter(WidgetTester tester, String controlKey) async {
  final touchable = find.descendant(
    of: find.byKey(ValueKey(controlKey)),
    matching: find.byType(LdTouchableSurface),
  );
  await tester.tap(touchable.first);
  await tester.pumpAndSettle();
}

Future<void> _enterSearch(WidgetTester tester, String query) async {
  await tester.enterText(
    find.byKey(const ValueKey('liquidLogConsoleSearch')),
    query,
  );
  await tester.pumpAndSettle();
}
