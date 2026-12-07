import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/demos/command_palette/command_palette_demo.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness() {
  return LdThemeProvider(
    brightnessMode: LdThemeBrightnessMode.light,
    child: LdThemedAppBuilder(
      appBuilder: (context, theme) => MaterialApp(
        theme: theme,
        locale: LiquidLocalizations.supportedLocales.first,
        supportedLocales: LiquidLocalizations.supportedLocales,
        localizationsDelegates: liquidLocalizationsDelegates,
        home: const CommandPaletteDemoPage(),
      ),
    ),
  );
}

Future<void> _settlePalette(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  testWidgets('opens with production scopes, filters and closes', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('open-command-palette-spotlight')));
    await _settlePalette(tester);

    expect(find.byKey(LdCommandPalette.panelKey), findsOneWidget);

    final stack = find.byKey(LdCommandPalette.scopeStackKey);
    expect(stack, findsOneWidget);
    final stackRect = tester.getRect(stack);
    final panelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
    expect(stackRect.bottom, lessThanOrEqualTo(panelRect.top + 1));

    await tester.tap(stack);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(LdCommandPalette.scopeStackExpandedKey), findsOneWidget);
    for (final label in ['Workspace', 'All files', 'Design system notes', 'Comment by Ana']) {
      expect(find.descendant(of: stack, matching: find.text(label)), findsOneWidget);
    }

    expect(find.text('Reply to comment'), findsOneWidget);

    await tester.enterText(find.byKey(LdCommandPalette.searchFieldKey), 'reply');
    await tester.pump();

    expect(find.text('Reply to comment'), findsOneWidget);
    expect(find.text('Delete project'), findsNothing);

    await tester.tap(find.byKey(LdCommandPalette.closeButtonKey));
    await _settlePalette(tester);

    expect(find.byKey(LdCommandPalette.panelKey), findsNothing);
  });

  testWidgets('all three presentations open through LdCommandPalette.show', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump();

    for (final presentation in ['spotlight', 'dock', 'console']) {
      await tester.tap(find.byKey(ValueKey('open-command-palette-$presentation')));
      await _settlePalette(tester);

      expect(find.byKey(LdCommandPalette.panelKey), findsOneWidget);
      // The console detail strip mirrors the selected command, so the title
      // can appear both in the row and in the detail pane.
      expect(find.text('Reply to comment'), findsAtLeastNWidgets(1));

      await tester.tap(find.byKey(LdCommandPalette.closeButtonKey));
      await _settlePalette(tester);

      expect(find.byKey(LdCommandPalette.panelKey), findsNothing);
    }
  });
}
