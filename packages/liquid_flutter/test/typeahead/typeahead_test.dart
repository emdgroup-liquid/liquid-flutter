import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Widget _wrap(Widget child, {LdTheme? theme, Locale? locale}) {
  return LdThemeProvider(
    theme: theme ?? (LdTheme()..platform = LdPlatform.macos),
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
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

    testWidgets('applies focusNode prop swaps and restores the previous node handler', (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      KeyEventResult originalHandler(FocusNode node, KeyEvent event) => KeyEventResult.ignored;
      first.onKeyEvent = originalHandler;
      const qualifiers = [
        LdTypeaheadQualifier(
          id: 'state',
          valueSuggestions: [LdTypeaheadSuggestion(title: 'Open', value: 'open')],
        ),
      ];
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      Widget build(FocusNode node) => _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: qualifiers,
              focusNode: node,
            ),
          );

      await tester.pumpWidget(build(first));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode,
        same(first),
      );
      expect(identical(first.onKeyEvent, originalHandler), isFalse);

      first.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'state:');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);

      await tester.pumpWidget(build(second));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode,
        same(second),
      );
      expect(identical(first.onKeyEvent, originalHandler), isTrue);
      expect(find.byType(LdTypeaheadMenu), findsNothing);

      second.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets(
      'restores external controller qualifiers and triggers when widget overrides become null',
      (tester) async {
        const ownQualifier = LdTypeaheadQualifier(
          id: 'state',
          valueSuggestions: [
            LdTypeaheadSuggestion(title: 'Open', value: 'open'),
          ],
        );
        const ownTrigger = LdTypeaheadTrigger(
          characters: ['@'],
          suggestionGroups: [
            LdTypeaheadSuggestionGroup(
              title: 'People',
              suggestions: [
                LdTypeaheadSuggestion(title: 'Alice', value: 'alice'),
              ],
            ),
          ],
        );
        final controller = LdQueryEditingController(
          text: 'state:open @alice',
          qualifiers: const [ownQualifier],
          triggers: const [ownTrigger],
        );
        addTearDown(controller.dispose);

        Widget build({
          List<LdTypeaheadQualifier>? qualifiers,
          List<LdTypeaheadTrigger>? triggers,
        }) {
          return _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: qualifiers,
              triggers: triggers,
            ),
          );
        }

        await tester.pumpWidget(
          build(
            qualifiers: const [LdTypeaheadQualifier(id: 'label')],
            triggers: const [
              LdTypeaheadTrigger(characters: ['#'])
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.qualifiers.single.id, 'label');
        expect(controller.triggers.single.characters, ['#']);
        expect(controller.query.tokens[0].kind, LdQueryTokenKind.freeText);
        expect(controller.query.tokens[1].kind, LdQueryTokenKind.freeText);

        await tester.pumpWidget(build());
        await tester.pumpAndSettle();
        expect(controller.qualifiers.single.id, 'state');
        expect(controller.triggers.single.characters, ['@']);
        expect(controller.query.tokens[0].kind, LdQueryTokenKind.qualifier);
        expect(
          controller.query.tokens[1].kind,
          LdQueryTokenKind.triggerMention,
        );

        await tester.pumpWidget(
          build(
            qualifiers: const [LdTypeaheadQualifier(id: 'label')],
            triggers: const [
              LdTypeaheadTrigger(characters: ['#'])
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.qualifiers.single.id, 'label');

        await tester.pumpWidget(_wrap(const SizedBox.shrink()));
        await tester.pumpAndSettle();
        expect(controller.qualifiers.single.id, 'state');
        expect(controller.triggers.single.characters, ['@']);
      },
    );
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
  group('LdTypeahead async suggestions and free-text group', () {
    List<LdTypeaheadQualifier> qualifiersWithAsyncLabel(
      LdTypeaheadAsyncSuggestionSource labelSource,
    ) {
      return [
        const LdTypeaheadQualifier(
          id: 'is',
          label: 'Is',
          valueSuggestions: [
            LdTypeaheadSuggestion(title: 'Issue', value: 'issue'),
            LdTypeaheadSuggestion(title: 'Pull request', value: 'pr'),
          ],
        ),
        const LdTypeaheadQualifier(
          id: 'state',
          label: 'State',
          valueSuggestions: [
            LdTypeaheadSuggestion(title: 'Open', value: 'open'),
            LdTypeaheadSuggestion(title: 'Closed', value: 'closed'),
          ],
        ),
        LdTypeaheadQualifier(
          id: 'label',
          label: 'Label',
          hint: 'Pick a label',
          asyncValueSuggestions: labelSource,
        ),
      ];
    }

    testWidgets('filters static Values locally for state:op without calling async sources', (tester) async {
      final labelCalls = <String>[];
      final qualifiers = qualifiersWithAsyncLabel((fragment) async {
        labelCalls.add(fragment);
        return const [];
      });
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'state:op');
      await tester.pumpAndSettle();

      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Closed'), findsNothing);
      expect(find.byType(LdLoader), findsNothing);
      expect(labelCalls, isEmpty);
    });

    testWidgets('debounces async Value requests by ~200 ms, shows loading, and receives the fragment', (tester) async {
      final calls = <String>[];
      final completer = Completer<List<LdTypeaheadSuggestion>>();
      final qualifiers = qualifiersWithAsyncLabel((fragment) {
        calls.add(fragment);
        return completer.future;
      });
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:go');
      await tester.pump();

      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.byType(LdLoader), findsOneWidget);
      expect(calls, isEmpty);

      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, isEmpty);
      await tester.pump(const Duration(milliseconds: 99));
      expect(calls, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(calls, ['go']);

      completer.complete([
        const LdTypeaheadSuggestion(
          title: 'Good first issue',
          value: 'good first issue',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.byType(LdLoader), findsNothing);
      expect(find.text('Good first issue'), findsOneWidget);
      expect(find.text('Pick a label'), findsOneWidget);
    });

    testWidgets('async Value source owns matching instead of local filtering', (tester) async {
      final calls = <String>[];
      final qualifiers = qualifiersWithAsyncLabel((fragment) async {
        calls.add(fragment);
        return [
          const LdTypeaheadSuggestion(
            title: 'Good first issue',
            value: 'good first issue',
          ),
        ];
      });
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:zzz');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(calls, ['zzz']);
      expect(find.text('Good first issue'), findsOneWidget);
    });

    testWidgets('keeps stale suggestions while revalidating and ignores stale responses', (tester) async {
      final calls = <String>[];
      final completers = <String, Completer<List<LdTypeaheadSuggestion>>>{};
      final qualifiers = qualifiersWithAsyncLabel((fragment) {
        calls.add(fragment);
        final completer = Completer<List<LdTypeaheadSuggestion>>();
        completers[fragment] = completer;
        return completer.future;
      });
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:o');
      await tester.pump(const Duration(milliseconds: 200));
      expect(calls, ['o']);

      await tester.enterText(find.byType(TextField), 'label:op');
      await tester.pump(const Duration(milliseconds: 200));
      expect(calls, ['o', 'op']);

      completers['o']!.complete([
        const LdTypeaheadSuggestion(title: 'Stale O', value: 'stale'),
      ]);
      await tester.pump();
      expect(find.text('Stale O'), findsNothing);
      expect(find.byType(LdLoader), findsOneWidget);

      completers['op']!.complete([
        const LdTypeaheadSuggestion(title: 'Open', value: 'open'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'label:ope');
      await tester.pump();
      expect(find.text('Open'), findsOneWidget);
      expect(find.byType(LdLoader), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      expect(calls, ['o', 'op', 'ope']);
      expect(find.text('Open'), findsOneWidget);
      expect(find.byType(LdLoader), findsOneWidget);

      completers['ope']!.complete([
        const LdTypeaheadSuggestion(title: 'Open only', value: 'open-only'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Open only'), findsOneWidget);
      expect(find.text('Open'), findsNothing);
      expect(find.byType(LdLoader), findsNothing);
    });

    testWidgets('keeps the menu usable on failure, shows inline error, and retries', (tester) async {
      final calls = <String>[];
      final retryCompleter = Completer<List<LdTypeaheadSuggestion>>();
      final qualifiers = qualifiersWithAsyncLabel((fragment) {
        calls.add(fragment);
        if (fragment == 'g') {
          return Future.value([
            const LdTypeaheadSuggestion(title: 'Good first issue', value: 'good first issue'),
          ]);
        }
        if (calls.length == 2) {
          return Future<List<LdTypeaheadSuggestion>>.error(StateError('offline'));
        }
        return retryCompleter.future;
      });
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:g');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Good first issue'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'label:go');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(calls, ['g', 'go']);
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Could not load suggestions'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Good first issue'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(calls, ['g', 'go', 'go']);
      expect(find.text('Could not load suggestions'), findsNothing);
      expect(find.byType(LdLoader), findsOneWidget);
      expect(find.text('Good first issue'), findsOneWidget);

      retryCompleter.complete([
        const LdTypeaheadSuggestion(title: 'Good first issue found', value: 'good first issue'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Good first issue found'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('localizes async labels and honors loading, retry, and error overrides', (tester) async {
      final qualifiers = qualifiersWithAsyncLabel(
        (fragment) async =>
            throw StateError('offline'),
      );

      final germanController = LdQueryEditingController(qualifiers: qualifiers);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: germanController,
            qualifiers: qualifiers,
          ),
          locale: const Locale('de'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:sam');
      await tester.pump();
      expect(find.text('Vorschläge werden geladen...'), findsOneWidget);
      expect(find.text('Loading suggestions'), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(
        find.text('Vorschläge konnten nicht geladen werden.'),
        findsOneWidget,
      );
      expect(find.text('Erneut versuchen'), findsOneWidget);
      expect(find.text('Could not load suggestions'), findsNothing);
      expect(find.text('Retry'), findsNothing);

      final overrideController = LdQueryEditingController(qualifiers: qualifiers);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: overrideController,
            qualifiers: qualifiers,
            loadingLabel: 'Looking up values',
            retryLabel: 'Try again',
            errorMessage: 'Values unavailable',
          ),
          locale: const Locale('de'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'label:sam');
      await tester.pump();
      expect(find.text('Looking up values'), findsOneWidget);
      expect(find.text('Vorschläge werden geladen...'), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Values unavailable'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Could not load suggestions'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('renders a configurable free-text group trailing and hides it in qualifier context', (tester) async {
      final freeTextCalls = <String>[];
      final qualifiers = qualifiersWithAsyncLabel((fragment) async => const []);
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
            freeTextSuggestions: (fragment) async {
              freeTextCalls.add(fragment);
              return [
                LdTypeaheadSuggestion(
                  title: 'statistics $fragment',
                  value: 'statistics $fragment',
                ),
              ];
            },
            freeTextGroupTitle: 'Search instead',
            freeTextGroupHint: 'Free text',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'sta');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(freeTextCalls, ['sta']);
      expect(find.text('Qualifiers'), findsOneWidget);
      expect(find.text('State'), findsOneWidget);
      expect(find.text('Search instead'), findsOneWidget);
      expect(find.text('Free text'), findsOneWidget);
      expect(find.text('statistics sta'), findsOneWidget);
      final qualifierTop = tester.getTopLeft(find.text('State')).dy;
      final freeTextTop = tester.getTopLeft(find.text('Search instead')).dy;
      expect(freeTextTop, greaterThan(qualifierTop));

      await tester.enterText(find.byType(TextField), 'state:');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Search instead'), findsNothing);
      expect(find.text('Free text'), findsNothing);
      expect(freeTextCalls, ['sta']);
    });

    testWidgets('accepting a free-text suggestion inserts canonical free text and closes the menu', (tester) async {
      final qualifiers = const [
        LdTypeaheadQualifier(id: 'state', label: 'State'),
      ];
      final controller = LdQueryEditingController(qualifiers: qualifiers);

      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: qualifiers,
            freeTextSuggestions: (fragment) async => const [
              LdTypeaheadSuggestion(
                title: 'statistics',
                value: 'statistics',
              ),
            ],
            freeTextGroupTitle: 'Free text',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'sta');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('State'), findsOneWidget);
      expect(find.text('statistics'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'statistics ');
      expect(find.byType(LdTypeaheadMenu), findsNothing);
    });

    testWidgets(
      'Enter and done are consumed while the menu is open with only loading content',
      (tester) async {
        final calls = <String>[];
        final completer = Completer<List<LdTypeaheadSuggestion>>();
        final qualifiers = qualifiersWithAsyncLabel((fragment) {
          calls.add(fragment);
          return completer.future;
        });
        final controller = LdQueryEditingController(qualifiers: qualifiers);
        final submissions = <String>[];

        await tester.pumpWidget(
          _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: qualifiers,
              onSubmitted: (text, query) => submissions.add(text),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'label:o');
        await tester.pump(const Duration(milliseconds: 200));
        expect(calls, ['o']);
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.byType(LdLoader), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(submissions, isEmpty);
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(submissions, isEmpty);

        completer.complete(const []);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Enter consumes and retries while the menu is open with only an error',
      (tester) async {
        final calls = <String>[];
        final retryCompleter = Completer<List<LdTypeaheadSuggestion>>();
        final qualifiers = qualifiersWithAsyncLabel((fragment) {
          calls.add(fragment);
          if (calls.length == 1) {
            return Future<List<LdTypeaheadSuggestion>>.error(
              StateError('offline'),
            );
          }
          return retryCompleter.future;
        });
        final controller = LdQueryEditingController(qualifiers: qualifiers);
        final submissions = <String>[];

        await tester.pumpWidget(
          _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: qualifiers,
              onSubmitted: (text, query) => submissions.add(text),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'label:o');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, ['o']);
        expect(find.text('Could not load suggestions'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(submissions, isEmpty);
        expect(calls, ['o', 'o']);
        expect(find.byType(LdLoader), findsOneWidget);
        expect(find.text('Could not load suggestions'), findsNothing);

        retryCompleter.complete(const []);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      're-queries free-text source when its callback changes for unchanged text',
      (tester) async {
        final firstCalls = <String>[];
        final secondCalls = <String>[];
        final controller = LdQueryEditingController();

        Widget build(LdTypeaheadAsyncSuggestionSource source) {
          return _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              freeTextSuggestions: source,
            ),
          );
        }

        await tester.pumpWidget(
          build((fragment) async {
            firstCalls.add(fragment);
            return const [
              LdTypeaheadSuggestion(title: 'First free', value: 'first'),
            ];
          }),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'st');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(firstCalls, ['st']);
        expect(find.text('First free'), findsOneWidget);

        await tester.pumpWidget(
          build((fragment) async {
            secondCalls.add(fragment);
            return const [
              LdTypeaheadSuggestion(title: 'Second free', value: 'second'),
            ];
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(secondCalls, ['st']);
        expect(find.text('Second free'), findsOneWidget);
        expect(find.text('First free'), findsNothing);
      },
    );

    testWidgets(
      're-queries qualifier async source when its callback changes for unchanged text',
      (tester) async {
        final firstCalls = <String>[];
        final secondCalls = <String>[];
        final controller = LdQueryEditingController();

        Widget build(LdTypeaheadAsyncSuggestionSource source) {
          final qualifiers = [
            LdTypeaheadQualifier(
              id: 'label',
              label: 'Label',
              asyncValueSuggestions: source,
            ),
          ];
          return _wrap(
            LdTypeahead(
              hint: 'Filter issues',
              controller: controller,
              qualifiers: qualifiers,
            ),
          );
        }

        await tester.pumpWidget(
          build((fragment) async {
            firstCalls.add(fragment);
            return const [
              LdTypeaheadSuggestion(title: 'First label', value: 'first'),
            ];
          }),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'label:go');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(firstCalls, ['go']);
        expect(find.text('First label'), findsOneWidget);

        await tester.pumpWidget(
          build((fragment) async {
            secondCalls.add(fragment);
            return const [
              LdTypeaheadSuggestion(title: 'Second label', value: 'second'),
            ];
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(secondCalls, ['go']);
        expect(find.text('Second label'), findsOneWidget);
        expect(find.text('First label'), findsNothing);
      },
    );

    testWidgets(
      're-queries trigger async source when its callback changes for unchanged text',
      (tester) async {
        final firstCalls = <String>[];
        final secondCalls = <String>[];
        final controller = LdQueryEditingController();

        LdTypeaheadTrigger triggerFor(
          LdTypeaheadAsyncSuggestionGroupSource source,
        ) {
          return LdTypeaheadTrigger(
            characters: const ['@'],
            constraint: LdTypeaheadTriggerConstraint.wordStart,
            asyncSuggestionGroups: source,
            formatter: (suggestion) => '@${suggestion.value}',
          );
        }

        Widget build(LdTypeaheadAsyncSuggestionGroupSource source) {
          return _wrap(
            LdTypeahead(
              hint: 'Mention someone',
              controller: controller,
              triggers: [triggerFor(source)],
            ),
          );
        }

        await tester.pumpWidget(
          build((fragment) async {
            firstCalls.add(fragment);
            return const [
              LdTypeaheadSuggestionGroup(
                title: 'First group',
                suggestions: [
                  LdTypeaheadSuggestion(
                    title: 'First Person',
                    value: 'first',
                  ),
                ],
              ),
            ];
          }),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '@sa');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(firstCalls, ['sa']);
        expect(find.text('First Person'), findsOneWidget);

        await tester.pumpWidget(
          build((fragment) async {
            secondCalls.add(fragment);
            return const [
              LdTypeaheadSuggestionGroup(
                title: 'Second group',
                suggestions: [
                  LdTypeaheadSuggestion(
                    title: 'Second Person',
                    value: 'second',
                  ),
                ],
              ),
            ];
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(secondCalls, ['sa']);
        expect(find.text('Second Person'), findsOneWidget);
        expect(find.text('First Person'), findsNothing);
      },
    );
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
