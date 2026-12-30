import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';

class _FakeExporter implements LiquidLogExporter {
  LiquidLogExportRequest? request;

  @override
  Future<void> export(LiquidLogExportRequest request) async {
    this.request = request;
  }
}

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

LiquidLogEntry _entry(
  String message, {
  LiquidLogLevel level = LiquidLogLevel.info,
}) {
  return LiquidLogEntry(
    timestamp: DateTime(2026, 12, 7, 12, 34, 56, 789),
    level: level,
    source: 'app',
    message: message,
  );
}

void main() {
  testWidgets(
      'export passes exactly the filtered entries and the selected format',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(_entry('Alpha info'));
    controller.log.record(
      _entry('Beta warning', level: LiquidLogLevel.warning),
    );
    controller.log.record(
      _entry('Gamma error', level: LiquidLogLevel.error),
    );

    final exporter = _FakeExporter();
    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LiquidLogConsole(exporter: exporter),
      ),
    );
    await tester.pumpAndSettle();

    await _openFilter(tester, 'liquidLogConsoleLevelFilter');
    await tester
        .tap(find.byKey(const ValueKey('liquidLogConsoleLevelFilter.warning')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('liquidLogConsoleSearch')),
      'gamma',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleExport')));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey('liquidLogConsoleExportFormatText')));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey('liquidLogConsoleExportConfirm')));
    await tester.pumpAndSettle();

    expect(exporter.request, isNotNull);
    expect(exporter.request!.format, LiquidLogExportFormat.text);
    expect(
      exporter.request!.entries.map((entry) => entry.message),
      ['Gamma error'],
    );
    expect(exporter.request!.suggestedFileName, endsWith('.txt'));

    // Exporting is console chrome: it must not add interaction entries.
    expect(controller.entries, hasLength(3));
  });

  testWidgets('the export dialog uses the large dialog size on wide screens',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(_entry('One entry'));

    final exporter = _FakeExporter();
    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LiquidLogConsole(exporter: exporter),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleExport')));
    await tester.pumpAndSettle();

    final dialog = tester.getSize(
      find.byKey(const ValueKey('liquidLogConsoleExportDialog')),
    );
    expect(dialog.width, closeTo(900, 1));
  });

  testWidgets('the export dialog warns about sensitive information',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(_entry('One entry'));

    final exporter = _FakeExporter();
    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LiquidLogConsole(exporter: exporter),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleExport')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Log entries may contain sensitive information. '
        'Review the export before sharing it.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('liquidLogConsoleExportFormat')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('liquidLogConsoleExportFormatJson')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('liquidLogConsoleExportFormatText')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(exporter.request, isNull);
    expect(
      find.byKey(const ValueKey('liquidLogConsoleExportFormat')),
      findsNothing,
    );
  });

  testWidgets('JSON is the default export format', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(_entry('One entry'));

    final exporter = _FakeExporter();
    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LiquidLogConsole(exporter: exporter),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleExport')));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey('liquidLogConsoleExportConfirm')));
    await tester.pumpAndSettle();

    expect(exporter.request!.format, LiquidLogExportFormat.json);
    expect(exporter.request!.suggestedFileName, endsWith('.json'));
    expect(exporter.request!.entries, hasLength(1));
  });

  testWidgets('export chrome is localized through LiquidLocalizations',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    controller.log.record(_entry('Eintrag'));

    await tester.pumpWidget(
      _app(
        controller: controller,
        locale: const Locale('de'),
        child: LiquidLogConsole(exporter: _FakeExporter()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('liquidLogConsoleExport')));
    await tester.pumpAndSettle();

    expect(find.text('Log-Einträge exportieren'), findsOneWidget);
    expect(
      find.text(
        'Log-Einträge können vertrauliche Informationen enthalten. '
        'Prüfe den Export, bevor du ihn teilst.',
      ),
      findsOneWidget,
    );
    expect(find.text('Klartext'), findsOneWidget);
    expect(find.text('Exportieren'), findsWidgets);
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
