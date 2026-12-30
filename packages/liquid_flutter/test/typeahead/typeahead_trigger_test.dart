import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    theme: LdTheme()..platform = LdPlatform.macos,
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Scaffold(
        body: Center(child: child),
      ),
    ),
  );
}

RenderEditable? _findRenderEditable(WidgetTester tester, Finder finder) {
  final root = tester.renderObject(finder);
  RenderEditable? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node is RenderEditable) {
      found = node;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}

LdTypeaheadTrigger _mentionTrigger({
  LdTypeaheadTriggerFormatter? formatter,
  List<LdTypeaheadSuggestionGroup>? groups,
  LdTypeaheadAsyncSuggestionGroupSource? asyncGroups,
}) {
  return LdTypeaheadTrigger(
    characters: const ['@'],
    constraint: LdTypeaheadTriggerConstraint.wordStart,
    suggestionGroups: groups ??
        const [
          LdTypeaheadSuggestionGroup(
            title: 'People',
            hint: 'Tagging teammates...',
            suggestions: [
              LdTypeaheadSuggestion(
                title: 'Alice',
                subtitle: 'Admin',
                leading: Icon(Icons.person),
                trailing: LdBadgeWidget(child: Text('Owner')),
                value: 'alice',
                filterText: 'alice',
              ),
              LdTypeaheadSuggestion(
                title: 'Bob',
                subtitle: 'Member',
                value: 'bob',
                filterText: 'bob',
              ),
            ],
          ),
          LdTypeaheadSuggestionGroup(
            title: 'Teams',
            hint: 'Notify a team',
            suggestions: [
              LdTypeaheadSuggestion(
                title: 'Design',
                subtitle: 'Design systems team',
                leading: Icon(Icons.group),
                value: 'design',
                filterText: 'design',
              ),
            ],
          ),
        ],
    asyncSuggestionGroups: asyncGroups,
    formatter: formatter,
  );
}

void main() {
  group('LdTypeahead inline Triggers', () {
    testWidgets('typing @ opens a caret-anchored menu with grouped rich rows', (tester) async {
      final trigger = _mentionTrigger();
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 360,
            child: LdTypeahead(
              hint: 'Mention someone',
              controller: controller,
              triggers: [trigger],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hi @');
      await tester.pumpAndSettle();

      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('Tagging teammates...'), findsOneWidget);
      expect(find.text('Teams'), findsOneWidget);
      expect(find.text('Notify a team'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.text('Design'), findsOneWidget);
      expect(find.text('Design systems team'), findsOneWidget);
      expect(find.byIcon(Icons.group), findsOneWidget);

      final editable = _findRenderEditable(tester, find.byType(EditableText));
      expect(editable, isNotNull);
      final caretOffset = controller.selection.extentOffset;
      final localCaret = editable!.getLocalRectForCaret(
        TextPosition(offset: caretOffset),
      );
      final globalCaretTopLeft = editable.localToGlobal(localCaret.topLeft);
      final caretRect = globalCaretTopLeft & localCaret.size;

      final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
      expect(menuRect.left, closeTo(caretRect.left, 1.5));
      expect(menuRect.top, closeTo(caretRect.bottom + 4, 1.5));
    });

    testWidgets('renders a custom row builder inside a trigger group', (tester) async {
      final trigger = _mentionTrigger(
        groups: [
          LdTypeaheadSuggestionGroup(
            title: 'Custom',
            suggestions: [
              LdTypeaheadSuggestion(
                title: 'Widget row',
                value: 'widget',
                rowBuilder: (context, suggestion, isHighlighted) {
                  return Row(
                    key: const Key('custom-trigger-row'),
                    children: [
                      Flexible(child: Text('Custom ${suggestion.title}')),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      );
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-trigger-row')), findsOneWidget);
      expect(find.text('Custom Widget row'), findsOneWidget);
    });

    testWidgets('accepting a Trigger Suggestion inserts formatted text, adds a trailing space, and closes the menu', (
      tester,
    ) async {
      final trigger = _mentionTrigger(
        formatter: (suggestion) => '@${suggestion.value}',
      );
      final controller = LdQueryEditingController(triggers: [trigger]);
      final changes = <(String, LdQuery)>[];
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
            onChanged: (text, query) => changes.add((text, query)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hi @ali');
      await tester.pumpAndSettle();
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsNothing);

      await tester.tap(find.text('Alice'));
      await tester.pumpAndSettle();

      expect(controller.text, 'hi @alice ');
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, controller.text.length);
      expect(find.byType(LdTypeaheadMenu), findsNothing);
      expect(changes.last.$1, 'hi @alice ');
      final query = changes.last.$2;
      expect(query.tokens, hasLength(2));
      expect(query.tokens[0].kind, LdQueryTokenKind.freeText);
      expect(query.tokens[1].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[1].raw, '@alice');
      expect(query.tokens[1].isIncomplete, isFalse);

      // Returning to normal editing keeps the menu closed for plain text.
      await tester.enterText(find.byType(TextField), 'hi @alice please review');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);
    });

    testWidgets('supports multiple configured triggers and their static groups', (tester) async {
      const triggers = [
        LdTypeaheadTrigger(
          characters: ['@'],
          constraint: LdTypeaheadTriggerConstraint.wordStart,
          suggestionGroups: [
            LdTypeaheadSuggestionGroup(
              title: 'People',
              suggestions: [LdTypeaheadSuggestion(title: 'Alice')],
            ),
          ],
        ),
        LdTypeaheadTrigger(
          characters: ['/'],
          constraint: LdTypeaheadTriggerConstraint.wordStart,
          suggestionGroups: [
            LdTypeaheadSuggestionGroup(
              title: 'Commands',
              suggestions: [LdTypeaheadSuggestion(title: 'Summarize')],
            ),
          ],
        ),
      ];
      final controller = LdQueryEditingController(triggers: triggers);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Type a command',
            controller: controller,
            triggers: triggers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '/su');
      await tester.pumpAndSettle();
      expect(find.text('Commands'), findsOneWidget);
      expect(find.text('Summarize'), findsOneWidget);
      expect(find.text('People'), findsNothing);

      await tester.enterText(find.byType(TextField), '@a');
      await tester.pumpAndSettle();
      expect(find.text('People'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Commands'), findsNothing);
    });

    testWidgets('word-start constraint suppresses triggers inside a word', (tester) async {
      final trigger = _mentionTrigger();
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'email@ali');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);

      await tester.enterText(find.byType(TextField), 'email @ali');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('async grouped trigger source debounces, shows loading, and handles errors with retry', (tester) async {
      final calls = <String>[];
      var attempts = 0;
      final trigger = _mentionTrigger(
        formatter: (suggestion) => '@${suggestion.value}',
        asyncGroups: (fragment) async {
          calls.add(fragment);
          attempts++;
          if (fragment == 'sa') {
            return const [
              LdTypeaheadSuggestionGroup(
                title: 'People',
                hint: 'From the server',
                suggestions: [
                  LdTypeaheadSuggestion(
                    title: 'Sam Lee',
                    subtitle: 'Product',
                    value: 'sam',
                  ),
                ],
              ),
            ];
          }
          if (attempts == 2) {
            throw StateError('offline');
          }
          return const [
            LdTypeaheadSuggestionGroup(
              title: 'People',
              hint: 'Recovered',
              suggestions: [
                LdTypeaheadSuggestion(
                  title: 'Samantha Reed',
                  subtitle: 'Design',
                  value: 'samantha',
                ),
              ],
            ),
          ];
        },
      );
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@sa');
      await tester.pump();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.byType(LdLoader), findsOneWidget);
      expect(calls, isEmpty);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(calls, ['sa']);
      expect(find.byType(LdLoader), findsNothing);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('From the server'), findsOneWidget);
      expect(find.text('Sam Lee'), findsOneWidget);
      expect(find.text('Product'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '@sam');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(calls, ['sa', 'sam']);
      expect(find.text('Could not load suggestions'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Sam Lee'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(calls, ['sa', 'sam', 'sam']);
      expect(find.text('Could not load suggestions'), findsNothing);
      expect(find.text('Samantha Reed'), findsOneWidget);
      expect(find.text('Recovered'), findsOneWidget);
      expect(find.text('Sam Lee'), findsNothing);
    });

    testWidgets('Backspace edits normally, does not delete whole tokens, and deleting the trigger closes the menu', (
      tester,
    ) async {
      final trigger = _mentionTrigger();
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@al');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(controller.text, '@a');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(controller.text, '@');
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(controller.text, '');
      expect(find.byType(LdTypeaheadMenu), findsNothing);
    });

    testWidgets('deleting the trigger closes the menu even when Qualifiers are configured', (
      tester,
    ) async {
      final trigger = _mentionTrigger();
      const qualifiers = [
        LdTypeaheadQualifier(id: 'state', label: 'State'),
      ];
      final controller = LdQueryEditingController(
        qualifiers: qualifiers,
        triggers: [trigger],
      );
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            qualifiers: qualifiers,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('State'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(controller.text, '');
      expect(find.byType(LdTypeaheadMenu), findsNothing);

      // Normal fresh-token Qualifier completion still works afterwards.
      await tester.enterText(find.byType(TextField), 'sta');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('State'), findsOneWidget);
    });

    testWidgets('arrow/Tab navigation scrolls the selected row into view, Enter accepts, and Esc closes', (
      tester,
    ) async {
      final suggestions = [
        for (var i = 0; i < 15; i++)
          LdTypeaheadSuggestion(
            title: 'Row $i',
            subtitle: 'Subtitle $i',
            value: 'row$i',
            filterText: 'row$i',
          ),
      ];
      final trigger = _mentionTrigger(
        formatter: (suggestion) => '@${suggestion.value}',
        groups: [
          LdTypeaheadSuggestionGroup(title: 'Rows', suggestions: suggestions),
        ],
      );
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@row');
      await tester.pumpAndSettle();

      for (var i = 0; i < 13; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byType(LdSuggestionMenu));
      final selectedRect = tester.getRect(find.text('Row 14'));
      expect(selectedRect.top, greaterThanOrEqualTo(menuRect.top));
      expect(selectedRect.bottom, lessThanOrEqualTo(menuRect.bottom));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, '@row14 ');
      expect(find.byType(LdTypeaheadMenu), findsNothing);

      await tester.enterText(find.byType(TextField), '@row');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);
      expect(controller.text, '@row');
    });

    testWidgets('exposes accessibility semantics for the caret-anchored trigger menu', (tester) async {
      final semantics = tester.ensureSemantics();
      final trigger = _mentionTrigger(
        formatter: (suggestion) => '@${suggestion.value}',
      );
      final controller = LdQueryEditingController(triggers: [trigger]);
      await tester.pumpWidget(
        _wrap(
          LdTypeahead(
            hint: 'Mention someone',
            controller: controller,
            triggers: [trigger],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pumpAndSettle();

      final menuSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.label == 'Suggestions',
        ),
      );
      expect(menuSemantics.label, 'Suggestions');
      expect(menuSemantics.hint, contains('Enter to accept'));
      expect(
        menuSemantics.getSemanticsData().hasAction(SemanticsAction.dismiss),
        isTrue,
      );

      final groupSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'People' &&
              widget.properties.hint == 'Tagging teammates...',
        ),
      );
      expect(groupSemantics.getSemanticsData().flagsCollection.isHeader, isTrue);

      final aliceSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.label == 'Alice, Admin',
        ),
      );
      expect(aliceSemantics.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(
        aliceSemantics.getSemanticsData().flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        aliceSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      final bobSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.label == 'Bob, Member',
        ),
      );
      expect(
        bobSemantics.getSemanticsData().flagsCollection.isSelected,
        Tristate.isTrue,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.text, '@bob ');
      semantics.dispose();
    });
  });
}
