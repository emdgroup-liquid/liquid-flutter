import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Scaffold(
        body: Center(child: child),
      ),
    ),
  );
}

void main() {
  group('LdSuggestionMenu', () {
    testWidgets('renders content and optional header with themed surface', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdSuggestionMenu(
            key: const Key('menu'),
            header: const Text('Tagging friends...'),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: const [
                ListTile(title: Text('Alice')),
                ListTile(title: Text('Bob')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tagging friends...'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);

      final container = tester.widget<Container>(
        find.descendant(of: find.byType(LdSuggestionMenu), matching: find.byType(Container)).first,
      );
      final decoration = container.decoration! as BoxDecoration;
      final theme = LdTheme.of(tester.element(find.byType(LdSuggestionMenu)));
      final expectedRadius = theme.radius(LdSize.m);

      expect(decoration.color, theme.surface.withAlpha(255));
      expect(decoration.borderRadius, expectedRadius);
      expect(decoration.border, Border.all(color: theme.border, width: theme.borderWidth));
      expect(decoration.boxShadow, [ldShadowSticky]);
      expect(container.clipBehavior, Clip.hardEdge);
    });

    testWidgets('constrains height to maxHeight and keeps content scrollable', (tester) async {
      const maxHeight = 160.0;
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 240,
            child: LdSuggestionMenu(
              key: const Key('menu'),
              maxHeight: maxHeight,
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: 20,
                itemBuilder: (context, index) => SizedBox(
                  height: 50,
                  child: Text('Row $index'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byKey(const Key('menu'))).height, lessThanOrEqualTo(maxHeight));
      expect(find.text('Row 0'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Row 19'), 100, scrollable: find.byType(Scrollable));
      expect(find.text('Row 19'), findsOneWidget);
    });
  });
}
