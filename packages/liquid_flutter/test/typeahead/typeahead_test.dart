import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Widget _wrap(Widget child, {LdTheme? theme}) {
  return LdThemeProvider(
    theme: theme ?? LdTheme(),
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Scaffold(
        body: Center(child: child),
      ),
    ),
  );
}

void main() {
  group('LdTypeahead field host contract', () {
    testWidgets('shows token highlighting while keeping canonical text', (tester) async {
      final theme = LdTheme();
      final controller = LdQueryEditingController(
        text: 'label:"good first issue" foo:bar',
        qualifiers: [const LdTypeaheadQualifier(id: 'label')],
      );

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: [const LdTypeaheadQualifier(id: 'label')],
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdInput), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller, same(controller));
      expect(controller.text, 'label:"good first issue" foo:bar');

      await tester.enterText(
        find.byType(TextField),
        'label:"good first issue" foo:bar -state:open',
      );
      await tester.pump();
      expect(controller.text, 'label:"good first issue" foo:bar -state:open');

      final context = tester.element(find.byType(Scaffold));
      final span = controller.buildTextSpan(
        context: context,
        style: TextStyle(color: theme.text),
        withComposing: false,
      );
      expect(span.toPlainText(), controller.text);
    });

    testWidgets('on change and submit host receives raw text and parsed LdQuery', (tester) async {
      final changes = <(String, LdQuery)>[];
      final submissions = <(String, LdQuery)>[];
      final qualifiers = [
        LdTypeaheadQualifier(
          id: 'state',
          valueParser: (raw) => 'parsed:$raw',
        ),
        const LdTypeaheadQualifier(id: 'label'),
      ];

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter',
            qualifiers: qualifiers,
            onChanged: (text, query) => changes.add((text, query)),
            onSubmitted: (text, query) => submissions.add((text, query)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const input = 'label:"good first issue" -state:open foo:bar';
      await tester.enterText(find.byType(TextField), input);
      await tester.pump();

      expect(changes, hasLength(1));
      final change = changes.single;
      expect(change.$1, input);
      final query = change.$2;
      expect(query.text, input);
      expect(query.tokens, hasLength(3));

      final label = query.tokens[0];
      expect(label.start, 0);
      expect(label.end, 24);
      expect(label.raw, 'label:"good first issue"');
      expect(label.kind, LdQueryTokenKind.qualifier);
      expect(label.isNegated, isFalse);
      expect(label.qualifierId, 'label');
      expect(label.rawValue, 'good first issue');

      final state = query.tokens[1];
      expect(state.start, 25);
      expect(state.end, 36);
      expect(state.raw, '-state:open');
      expect(state.kind, LdQueryTokenKind.qualifier);
      expect(state.isNegated, isTrue);
      expect(state.qualifierId, 'state');
      expect(state.rawValue, 'open');
      expect(state.value, 'parsed:open');

      final unknown = query.tokens[2];
      expect(unknown.kind, LdQueryTokenKind.freeText);
      expect(unknown.qualifierId, isNull);
      expect(unknown.raw, 'foo:bar');
      expect(unknown.isIncomplete, isTrue);
      expect(query.hasIncompleteTrailingToken, isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submissions, hasLength(1));
      expect(submissions.single.$1, input);
      expect(submissions.single.$2, query);
    });

    testWidgets('trailing whitespace clears the incomplete trailing token flag', (tester) async {
      LdQuery? latest;
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter',
            qualifiers: [const LdTypeaheadQualifier(id: 'state')],
            onChanged: (text, query) => latest = query,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'state:open ');
      await tester.pump();

      expect(latest, isNotNull);
      expect(latest!.tokens.single.rawValue, 'open');
      expect(latest!.hasIncompleteTrailingToken, isFalse);
    });

    testWidgets('uses and updates external controller qualifiers', (tester) async {
      final controller = LdQueryEditingController(text: 'state:open');

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter',
            controller: controller,
            qualifiers: [const LdTypeaheadQualifier(id: 'state')],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.query.tokens.single.kind, LdQueryTokenKind.qualifier);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter',
            controller: controller,
            qualifiers: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.qualifiers, isEmpty);
      expect(controller.query.tokens.single.kind, LdQueryTokenKind.freeText);
    });
  });
}
