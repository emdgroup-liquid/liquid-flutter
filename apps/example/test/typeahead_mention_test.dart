import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/demos/typeahead/mention_demo.dart';
import 'package:liquid/demos/typeahead/mention_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

  group('MentionFixture', () {
    final fixture = MentionFixture();

    test('parser recognizes trigger mentions and fixture resolves mentioned people and teams', () {
      final query = fixture.parse('Hi @sam and @ada');
      expect(query.tokens, hasLength(4));
      expect(query.tokens[0].kind, LdQueryTokenKind.freeText);
      expect(query.tokens[1].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[1].raw, '@sam');
      expect(query.tokens[2].kind, LdQueryTokenKind.freeText);
      expect(query.tokens[3].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[3].raw, '@ada');

      expect(fixture.mentionedPeople('Hi @sam and @ada').map((person) => person.name), ['Sam Lee', 'Ada Chen']);
      expect(fixture.mentionedTeams('Ping @design-systems').map((team) => team.name), ['Design Systems']);
    });

    test('trigger defines grouped rich suggestions with avatars, icons, titles, and subtitles', () {
      final trigger = fixture.triggers.single;
      expect(trigger.characters, ['@']);
      expect(trigger.constraint, LdTypeaheadTriggerConstraint.wordStart);
      expect(trigger.suggestionGroups.map((group) => group.title), ['People', 'Teams']);
      final people = trigger.suggestionGroups.first;
      expect(people.hint, isNotNull);
      expect(people.suggestions, isNotEmpty);
      expect(people.suggestions.first.leading, isA<LdAvatar>());
      expect(people.suggestions.first.title, 'Sam Lee');
      expect(people.suggestions.first.subtitle, contains('@sam'));
      expect(trigger.formatSuggestion(people.suggestions.first, '@'), '@sam');

      final teams = trigger.suggestionGroups.last;
      expect(teams.suggestions.first.leading, isA<Icon>());
      expect(teams.suggestions.first.title, 'Design Systems');
      expect(teams.suggestions.first.subtitle, isNotNull);
      expect(trigger.formatSuggestion(teams.suggestions.first, '@'), '@design-systems');
    });
  });

  group('MentionDemo', () {
    testWidgets('typing @ shows grouped rich rows and accepting inserts a formatted mention', (tester) async {
      await tester.pumpWidget(_app(const MentionDemo()));
      await tester.pumpAndSettle();

      final mentionField = find.descendant(
        of: find.byKey(const ValueKey('mentionTypeahead')),
        matching: find.byType(TextField),
      );
      expect(mentionField, findsOneWidget);

      await tester.enterText(mentionField, 'Hi @');
      await tester.pumpAndSettle();

      expect(find.byType(LdTypeaheadMenu), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(find.text('Tagging teammates...'), findsOneWidget);
      expect(find.text('Teams'), findsOneWidget);
      expect(find.text('Notify a whole team'), findsOneWidget);
      expect(find.text('Sam Lee'), findsOneWidget);
      expect(find.text('@sam · Product lead'), findsOneWidget);
      expect(find.text('SL'), findsOneWidget);
      expect(find.byIcon(LucideIcons.users), findsNWidgets(2));

      await tester.enterText(mentionField, 'Hi @sa');
      await tester.pumpAndSettle();
      expect(find.text('Sam Lee'), findsOneWidget);
      expect(find.text('Design Systems'), findsNothing);
      expect(find.text('Teams'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final controller = tester.widget<TextField>(mentionField).controller!;
      expect(controller.text, 'Hi @sam ');
      expect(find.byType(LdTypeaheadMenu), findsNothing);
      expect(find.text('Hi @sam'), findsOneWidget);
      expect(find.text('Hi (free text)'), findsOneWidget);
      expect(find.text('@sam (trigger mention)'), findsOneWidget);
      expect(find.byKey(const ValueKey('mentionPerson-sam')), findsOneWidget);

      await tester.enterText(mentionField, 'Ping @design');
      await tester.pumpAndSettle();
      expect(find.text('Design Systems'), findsOneWidget);
      await tester.tap(find.text('Design Systems'));
      await tester.pumpAndSettle();

      expect(controller.text, 'Ping @design-systems ');
      expect(find.byType(LdTypeaheadMenu), findsNothing);
      expect(find.byKey(const ValueKey('mentionTeam-design-systems')), findsOneWidget);

      await tester.enterText(mentionField, 'email@sam');
      await tester.pumpAndSettle();
      expect(find.byType(LdTypeaheadMenu), findsNothing);
    });
  });
}
