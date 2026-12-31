import 'dart:ui' show Tristate;
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Widget _wrap(Widget child, {Locale? locale}) {
  return LdThemeProvider(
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
  group('LdTypeaheadMenu', () {
    testWidgets('renders titled groups, hint headers, and rich rows', (tester) async {
      var accepted = <LdTypeaheadSuggestion>[];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              groups: const [
                LdTypeaheadSuggestionGroup(
                  title: 'People',
                  hint: 'Tagging friends...',
                  suggestions: [
                    LdTypeaheadSuggestion(
                      title: 'Alice',
                      subtitle: 'Admin',
                      leading: Icon(Icons.person),
                      trailing: LdBadge(child: Text('Owner')),
                    ),
                    LdTypeaheadSuggestion(
                      title: 'Bob',
                      subtitle: 'Member',
                    ),
                  ],
                ),
              ],
              highlightedIndex: 0,
              onSuggestionAccepted: accepted.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdSuggestionMenu), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('Tagging friends...'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Member'), findsOneWidget);

      await tester.tap(find.text('Alice'));
      await tester.pumpAndSettle();
      expect(accepted.map((s) => s.title), ['Alice']);
    });

    testWidgets('renders an optional hint header above the menu content', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              hintHeader: 'Tagging friends...',
              groups: const [
                LdTypeaheadSuggestionGroup(
                  title: 'People',
                  suggestions: [LdTypeaheadSuggestion(title: 'Alice')],
                ),
              ],
              highlightedIndex: 0,
              onSuggestionAccepted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('typeaheadKeyboardHintHeader')),
        findsOneWidget,
      );
      expect(find.text('Tagging friends...'), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('uses a custom row builder when provided', (tester) async {
      final highlighted = <bool>[];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              groups: [
                LdTypeaheadSuggestionGroup(
                  title: 'People',
                  suggestions: [
                    LdTypeaheadSuggestion(
                      title: 'Alice',
                      rowBuilder: (context, suggestion, isHighlighted) {
                        highlighted.add(isHighlighted);
                        return Row(
                          key: const Key('custom-row'),
                          children: [
                            const Text('Custom '),
                            Text(suggestion.title),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ],
              highlightedIndex: 0,
              onSuggestionAccepted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-row')), findsOneWidget);
      expect(find.text('Custom '), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(highlighted, contains(true));
    });

    testWidgets('highlights the selected row and scrolls it into view', (tester) async {
      final suggestions = [
        for (var i = 0; i < 20; i++)
          LdTypeaheadSuggestion(title: 'Row $i', subtitle: 'Subtitle $i'),
      ];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              maxHeight: 160,
              groups: [
                LdTypeaheadSuggestionGroup(
                  title: 'All',
                  suggestions: suggestions,
                ),
              ],
              highlightedIndex: 0,
              onSuggestionAccepted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Row 0'), findsOneWidget);
      final menuRect = tester.getRect(find.byType(LdSuggestionMenu));
      expect(menuRect.height, lessThanOrEqualTo(160));

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              maxHeight: 160,
              groups: [
                LdTypeaheadSuggestionGroup(
                  title: 'All',
                  suggestions: suggestions,
                ),
              ],
              highlightedIndex: 12,
              onSuggestionAccepted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rowRect = tester.getRect(find.text('Row 12'));
      expect(rowRect.top, greaterThanOrEqualTo(menuRect.top));
      expect(rowRect.bottom, lessThanOrEqualTo(menuRect.bottom));
    });

    testWidgets('shows a loading indicator while keeping stale suggestions visible', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              groups: const [
                LdTypeaheadSuggestionGroup(
                  title: 'Label',
                  suggestions: [LdTypeaheadSuggestion(title: 'Open')],
                ),
              ],
              highlightedIndex: 0,
              isLoading: true,
              onSuggestionAccepted: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdLoader), findsOneWidget);
      expect(find.text('Loading suggestions'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('localizes loading and retry labels and honors label overrides', (tester) async {
      Widget menu({String? loadingLabel, String? retryLabel}) {
        return SizedBox(
          width: 320,
          child: LdTypeaheadMenu(
            groups: const [
              LdTypeaheadSuggestionGroup(
                title: 'Label',
                suggestions: [LdTypeaheadSuggestion(title: 'Open')],
              ),
            ],
            highlightedIndex: 0,
            isLoading: true,
            errorMessage: 'Fehler beim Laden',
            loadingLabel: loadingLabel,
            retryLabel: retryLabel,
            onRetry: () {},
            onSuggestionAccepted: (_) {},
          ),
        );
      }

      await tester.pumpWidget(
        _wrap(menu(), locale: const Locale('de')),
      );
      await tester.pump();
      expect(find.text('Vorschläge werden geladen...'), findsOneWidget);
      expect(find.text('Erneut versuchen'), findsOneWidget);
      expect(find.text('Loading suggestions'), findsNothing);
      expect(find.text('Retry'), findsNothing);

      await tester.pumpWidget(
        _wrap(
          menu(loadingLabel: 'Custom loading', retryLabel: 'Custom retry'),
          locale: const Locale('de'),
        ),
      );
      await tester.pump();
      expect(find.text('Custom loading'), findsOneWidget);
      expect(find.text('Custom retry'), findsOneWidget);
      expect(find.text('Vorschläge werden geladen...'), findsNothing);
      expect(find.text('Erneut versuchen'), findsNothing);
    });

    testWidgets('shows an inline error with a retry action that keeps the menu usable', (tester) async {
      var retries = 0;
      var accepted = <String>[];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              groups: const [
                LdTypeaheadSuggestionGroup(
                  title: 'Label',
                  suggestions: [LdTypeaheadSuggestion(title: 'Open')],
                ),
              ],
              highlightedIndex: 0,
              errorMessage: 'Could not load suggestions',
              onRetry: () => retries++,
              onSuggestionAccepted: (suggestion) => accepted.add(suggestion.title),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load suggestions'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(retries, 1);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(accepted, ['Open']);
    });

    testWidgets('exposes Suggestions, Suggestion Groups, selection, accept and close semantics', (tester) async {
      final semantics = tester.ensureSemantics();
      var closed = 0;
      var accepted = <String>[];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: LdTypeaheadMenu(
              groups: const [
                LdTypeaheadSuggestionGroup(
                  title: 'People',
                  hint: 'Tagging friends...',
                  suggestions: [
                    LdTypeaheadSuggestion(title: 'Alice', subtitle: 'Admin'),
                    LdTypeaheadSuggestion(title: 'Bob'),
                  ],
                ),
              ],
              highlightedIndex: 1,
              onSuggestionAccepted: (suggestion) => accepted.add(suggestion.title),
              onClose: () => closed++,
            ),
          ),
        ),
      );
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
              widget.properties.hint == 'Tagging friends...',
        ),
      );
      expect(groupSemantics.getSemanticsData().flagsCollection.isHeader, isTrue);

      final bobSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Bob',
        ),
      );
      expect(bobSemantics.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(
        bobSemantics.getSemanticsData().flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        bobSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );

      final aliceSemantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Alice, Admin',
        ),
      );
      expect(
        aliceSemantics.getSemanticsData().flagsCollection.isSelected,
        Tristate.isFalse,
      );

      await tester.tap(find.text('Alice'));
      await tester.pumpAndSettle();
      expect(accepted, ['Alice']);
      expect(closed, 0);
      semantics.dispose();
    });
  });
}
