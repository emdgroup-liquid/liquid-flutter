import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/demos/typeahead/issue_filter_demo.dart';
import 'package:liquid/demos/typeahead/issue_filter_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) {
  return LdThemeProvider(
    theme: LdTheme()..platform = LdPlatform.macos,
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  group('IssueFilterFixture', () {
    final fixture = IssueFilterFixture(labelLoadDelay: Duration.zero);

    test('parses is, state, and label qualifiers with quoted, negated, and free-text tokens', () {
      final query = fixture.parse(
        'is:issue -state:closed label:"good first issue" foo:bar',
      );

      expect(query.tokens, hasLength(4));

      expect(query.tokens[0].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[0].qualifierId, 'is');
      expect(query.tokens[0].rawValue, 'issue');

      expect(query.tokens[1].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[1].isNegated, isTrue);
      expect(query.tokens[1].qualifierId, 'state');
      expect(query.tokens[1].rawValue, 'closed');

      expect(query.tokens[2].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[2].qualifierId, 'label');
      expect(query.tokens[2].rawValue, 'good first issue');

      expect(query.tokens[3].kind, LdQueryTokenKind.freeText);
      expect(query.tokens[3].raw, 'foo:bar');
    });

    test('evaluates free text, negated, quoted, and combined tokens against local issues', () {
      expect(
        fixture.evaluate('flickers').map((issue) => issue.number),
        [101],
      );
      expect(
        fixture.evaluate('is:issue -state:closed').map((issue) => issue.number),
        [101, 105],
      );
      expect(
        fixture
            .evaluate('label:"good first issue"')
            .map((issue) => issue.number),
        [101, 104],
      );
      expect(
        fixture
            .evaluate('-label:"good first issue"')
            .map((issue) => issue.number),
        [102, 103, 105],
      );
      expect(
        fixture
            .evaluate('is:issue state:open label:"good first issue"')
            .map((issue) => issue.number),
        [101],
      );
      expect(
        fixture.evaluate('is:pr state:closed').map((issue) => issue.number),
        [104],
      );
      expect(
        fixture
            .evaluate('documentation label:"help wanted" -is:pr')
            .map((issue) => issue.number),
        [105],
      );
    });

    test('async label source receives the fragment and owns matching', () async {
      final suggestions = await fixture.loadLabelSuggestions('FIRST');
      expect(suggestions.map((suggestion) => suggestion.title), ['good first issue']);
      expect(suggestions.single.value, 'good first issue');

      final all = await fixture.loadLabelSuggestions('');
      expect(all, hasLength(defaultIssueLabels.length));

      final none = await fixture.loadLabelSuggestions('missing');
      expect(none, isEmpty);
    });
  });

  group('IssueFilterDemo', () {
    testWidgets('composes a filter with async labels, copies canonical text, and re-parses shared text', (
      tester,
    ) async {
      final clipboardWrites = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final arguments = call.arguments as Map<Object?, Object?>;
            clipboardWrites.add(arguments['text'] as String);
            return null;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final fixture = IssueFilterFixture(
        labelLoadDelay: const Duration(milliseconds: 50),
      );
      await tester.pumpWidget(_app(IssueFilterDemo(fixture: fixture)));
      await tester.pumpAndSettle();

      final typeaheadField = find.descendant(
        of: find.byKey(const ValueKey('issueFilterTypeahead')),
        matching: find.byType(TextField),
      );
      expect(find.byKey(const ValueKey('issueFilterIssue-101')), findsOneWidget);
      expect(find.byKey(const ValueKey('issueFilterIssue-105')), findsOneWidget);

      await tester.enterText(
        typeaheadField,
        'is:issue state:open label:',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byType(LdLoader), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('good first issue'), findsOneWidget);
      expect(find.text('bug'), findsOneWidget);

      await tester.tap(find.text('good first issue'));
      await tester.pumpAndSettle();

      final acceptedField = tester.widget<TextField>(typeaheadField);
      expect(
        acceptedField.controller!.text,
        'is:issue state:open label:"good first issue" ',
      );
      expect(find.byKey(const ValueKey('issueFilterIssue-101')), findsOneWidget);
      expect(find.byKey(const ValueKey('issueFilterIssue-105')), findsNothing);
      expect(find.byKey(const ValueKey('issueFilterIssue-104')), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('issueFilterCopyQuery')));
      await tester.tap(find.byKey(const ValueKey('issueFilterCopyQuery')));
      await tester.pumpAndSettle();

      expect(clipboardWrites, [
        'is:issue state:open label:"good first issue"',
      ]);
      expect(
        find.byKey(const ValueKey('issueFilterCopiedQuery')),
        findsOneWidget,
      );
      expect(
        find.text('Copied query: is:issue state:open label:"good first issue"'),
        findsOneWidget,
      );

      await tester.enterText(typeaheadField, 'state:closed');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('issueFilterIssue-103')), findsOneWidget);
      expect(find.byKey(const ValueKey('issueFilterIssue-101')), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('issueFilterApplySharedQuery')),
      );
      await tester.tap(find.byKey(const ValueKey('issueFilterApplySharedQuery')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(typeaheadField).controller!.text,
        'is:issue state:open label:"good first issue"',
      );
      expect(find.byKey(const ValueKey('issueFilterIssue-101')), findsOneWidget);
      expect(find.byKey(const ValueKey('issueFilterIssue-103')), findsNothing);

      final sharedInput = find.descendant(
        of: find.byKey(const ValueKey('issueFilterSharedQueryInput')),
        matching: find.byType(TextField),
      );
      await tester.enterText(
        sharedInput,
        'documentation label:"help wanted" -is:pr',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('issueFilterApplySharedQuery')),
      );
      await tester.tap(find.byKey(const ValueKey('issueFilterApplySharedQuery')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(typeaheadField).controller!.text,
        'documentation label:"help wanted" -is:pr',
      );
      expect(find.byKey(const ValueKey('issueFilterIssue-105')), findsOneWidget);
      expect(find.byKey(const ValueKey('issueFilterIssue-102')), findsNothing);
      expect(find.byKey(const ValueKey('issueFilterIssue-101')), findsNothing);
      expect(find.byKey(const ValueKey('issueFilterParsedTokens')), findsOneWidget);
      expect(find.text('documentation (free text)'), findsOneWidget);
      expect(find.text('label:help wanted (qualifier)'), findsOneWidget);
      expect(find.text('-is:pr (qualifier)'), findsOneWidget);
    });
  });
}
