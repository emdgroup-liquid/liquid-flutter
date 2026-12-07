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
}
