import 'package:flutter/services.dart';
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

  group('LdTypeahead qualifier completion', () {
    List<LdTypeaheadQualifier> buildQualifiers({bool stateMultiple = true}) {
      return [
        const LdTypeaheadQualifier(
          id: 'is',
          label: 'Is',
          description: 'Issue type',
          icon: Icon(Icons.abc),
          valueSuggestions: [
            LdTypeaheadSuggestion(title: 'Issue', value: 'issue'),
            LdTypeaheadSuggestion(title: 'Pull request', value: 'pr'),
          ],
        ),
        LdTypeaheadQualifier(
          id: 'state',
          label: 'State',
          hint: 'Filter by state',
          multiple: stateMultiple,
          valueSuggestions: const [
            LdTypeaheadSuggestion(title: 'Open', value: 'open'),
            LdTypeaheadSuggestion(title: 'Closed', value: 'closed'),
          ],
        ),
        const LdTypeaheadQualifier(id: 'label', label: 'Label'),
      ];
    }

    testWidgets('suggests matching Qualifiers, inserts key:, and immediately suggests Values', (tester) async {
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'is');
      await tester.pumpAndSettle();

      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Qualifiers'), findsOneWidget);
      expect(find.text('Is'), findsOneWidget);
      expect(find.text('Issue type'), findsOneWidget);
      expect(find.text('State'), findsNothing);
      expect(find.text('Issue'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'is:');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Is'), findsOneWidget);
      expect(find.text('Issue'), findsOneWidget);
      expect(find.text('Pull request'), findsOneWidget);
    });

    testWidgets('tapping a Qualifier and a Value accepts them and keeps the field focused', (tester) async {
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'is');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Is'));
      await tester.pumpAndSettle();

      expect(controller.text, 'is:');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.focusNode!.hasFocus, isTrue);

      await tester.tap(find.text('Issue'));
      await tester.pumpAndSettle();
      expect(controller.text, 'is:issue ');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Qualifiers'), findsOneWidget);
    });

    testWidgets('choosing a Value inserts value plus trailing space and keeps menu open for chaining', (tester) async {
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      final changes = <(String, LdQuery)>[];
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(),
            onChanged: (text, query) => changes.add((text, query)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'is:');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'is:issue ');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Qualifiers'), findsOneWidget);
      expect(find.text('Is'), findsOneWidget);
      expect(changes.last.$1, 'is:issue ');
      expect(changes.last.$2.tokens.single.rawValue, 'issue');

      // Chain the next Qualifier using ArrowDown + Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'is:issue state:');
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Filter by state'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, 'is:issue state:open ');
      expect(find.text('Qualifiers'), findsOneWidget);
    });

    testWidgets('filters qualifiers locally by prefix and static values by fragment', (tester) async {
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'sta');
      await tester.pumpAndSettle();
      expect(find.text('State'), findsOneWidget);
      expect(find.text('Is'), findsNothing);
      expect(find.text('Label'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, 'state:');

      await tester.enterText(find.byType(TextField), 'state:cl');
      await tester.pumpAndSettle();
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Open'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, 'state:closed ');
    });

    testWidgets('supports Tab navigation and scrolls the selected row into view', (tester) async {
      final qualifiers = [
        const LdTypeaheadQualifier(
          id: 'item',
          label: 'Item',
          valueSuggestions: [
            LdTypeaheadSuggestion(title: 'Row 0'),
            LdTypeaheadSuggestion(title: 'Row 1'),
            LdTypeaheadSuggestion(title: 'Row 2'),
            LdTypeaheadSuggestion(title: 'Row 3'),
            LdTypeaheadSuggestion(title: 'Row 4'),
            LdTypeaheadSuggestion(title: 'Row 5'),
            LdTypeaheadSuggestion(title: 'Row 6'),
            LdTypeaheadSuggestion(title: 'Row 7'),
            LdTypeaheadSuggestion(title: 'Row 8'),
            LdTypeaheadSuggestion(title: 'Row 9'),
            LdTypeaheadSuggestion(title: 'Row 10'),
            LdTypeaheadSuggestion(title: 'Row 11'),
            LdTypeaheadSuggestion(title: 'Row 12'),
          ],
        ),
      ];
      final controller = LdQueryEditingController(qualifiers: qualifiers);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'item:');
      await tester.pumpAndSettle();

      for (var i = 0; i < 11; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byType(LdSuggestionMenu));
      final selectedRect = tester.getRect(find.text('Row 12'));
      expect(selectedRect.top, greaterThanOrEqualTo(menuRect.top));
      expect(selectedRect.bottom, lessThanOrEqualTo(menuRect.bottom));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, 'item:"Row 12" ');
    });

    testWidgets('Escape closes the menu and Enter submits once menu is closed', (tester) async {
      final submissions = <String>[];
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(),
            onSubmitted: (text, query) => submissions.add(text),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'state');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);
      expect(submissions, isEmpty);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(submissions, ['state']);
    });

    testWidgets('appears field-anchored below the field', (tester) async {
      final controller = LdQueryEditingController(qualifiers: buildQualifiers());
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 280,
            child: LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: buildQualifiers(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'state');
      await tester.pumpAndSettle();

      final fieldRect = tester.getRect(find.byType(LdInput));
      final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
      expect(menuRect.top, greaterThanOrEqualTo(fieldRect.bottom));
      expect(menuRect.left, closeTo(fieldRect.left, 0.5));
      expect(menuRect.width, closeTo(fieldRect.width, 0.5));
    });

    testWidgets('allows repeated qualifiers by default and opts out when multiple is false', (tester) async {
      final controller = LdQueryEditingController(
        qualifiers: buildQualifiers(stateMultiple: false),
      );
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: buildQualifiers(stateMultiple: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'state:');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, 'state:open ');

      // State is opted out of repetition, so fresh-token completion omits it.
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Is'), findsOneWidget);
      expect(find.text('State'), findsNothing);

      await tester.enterText(find.byType(TextField), 'state:open state');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);

      // Repeatable qualifiers can be completed again.
      await tester.enterText(find.byType(TextField), 'is:issue is');
      await tester.pumpAndSettle();
      expect(find.text('Is'), findsOneWidget);
    });

    testWidgets('flows opaque Value objects through the typed Token value and formatter', (tester) async {
      final qualifier = LdTypeaheadQualifier(
        id: 'label',
        label: 'Label',
        valueSuggestions: const [
          LdTypeaheadSuggestion(
            title: 'Good first issue',
            value: _Label('good first issue'),
          ),
          LdTypeaheadSuggestion(title: 'Bug', value: _Label('bug')),
        ],
        valueFormatter: (value) => (value as _Label).id,
        valueParser: (raw) => _Label(raw),
      );
      final controller = LdQueryEditingController(
        qualifiers: [qualifier],
      );
      final changes = <(String, LdQuery)>[];
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: [qualifier],
            onChanged: (text, query) => changes.add((text, query)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:good');
      await tester.pumpAndSettle();
      expect(find.text('Good first issue'), findsOneWidget);
      expect(find.text('Bug'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'label:"good first issue" ');
      final token = changes.last.$2.tokens.single;
      expect(token.kind, LdQueryTokenKind.qualifier);
      expect(token.rawValue, 'good first issue');
      expect(token.value, const _Label('good first issue'));
    });
  });
}

class _Label {
  const _Label(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _Label && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
