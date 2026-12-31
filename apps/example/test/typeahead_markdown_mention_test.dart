import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/demos/typeahead/markdown_mention_demo.dart';
import 'package:liquid/demos/typeahead/markdown_mention_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) {
  return LdThemeProvider(
    theme: LdTheme(),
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

  group('MarkdownMentionFixture', () {
    test('configures mention Triggers, chip builder, and canonical Markdown parsing', () {
      final fixture = MarkdownMentionFixture();
      final controller = fixture.createController();
      addTearDown(controller.dispose);

      expect(controller.text, defaultMarkdownMentionSource);
      expect(controller.triggers, fixture.triggers);
      expect(controller.chipBuilder, isNotNull);
      expect(fixture.parse(controller.text).tokens.any((t) => t.isTriggerMention), isTrue);
      expect(fixture.mentionedPeople(controller.text).map((person) => person.name), ['Ada Chen']);

      final trigger = fixture.triggers.single;
      expect(trigger.characters, ['@']);
      expect(trigger.suggestionGroups.map((group) => group.title), ['People', 'Teams']);
      expect(trigger.suggestionGroups.first.hint, isNotNull);
      expect(trigger.suggestionGroups.last.hint, isNotNull);
      expect(trigger.suggestionGroups.first.suggestions.first.leading, isA<LdAvatar>());
      expect(trigger.suggestionGroups.last.suggestions.first.trailing, isA<LdBadge>());
    });

    test('Markdown-aware parsing and mention lookup skip code, links, and fences', () {
      final fixture = MarkdownMentionFixture();
      const excluded = '`@sam` [@ada](https://x)\n```\n@ada\n```';
      expect(fixture.parse(excluded).tokens.where((token) => token.isTriggerMention), isEmpty);
      expect(fixture.mentionedPeople(excluded), isEmpty);

      expect(fixture.mentionedPeople('Ping @ada and not `@sam`').map((person) => person.name), ['Ada Chen']);
      expect(fixture.mentionedTeams('Ping @platform and not [@design-systems](https://x)').map((team) => team.name), [
        'Platform',
      ]);
    });
  });

  group('MarkdownMentionDemo', () {
    testWidgets(
      'typing @ in the Markdown editor shows grouped rich rows and accepting inserts a mention with canonical source preserved',
      (tester) async {
        await tester.pumpWidget(_app(const MarkdownMentionDemo()));
        await tester.pumpAndSettle();

        final editorField = find.descendant(
          of: find.byKey(const ValueKey('markdownMentionEditor')),
          matching: find.byType(TextField),
        );
        expect(editorField, findsOneWidget);
        expect(find.byKey(const ValueKey('markdownMentionChip-@ada')), findsOneWidget);

        await tester.tap(editorField);
        await tester.pumpAndSettle();
        await tester.enterText(editorField, '# Plan\n\nPing @');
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

        await tester.enterText(editorField, '# Plan\n\nPing @design-s');
        await tester.pumpAndSettle();
        expect(find.text('Design Systems'), findsOneWidget);
        expect(find.text('Sam Lee'), findsNothing);
        expect(find.text('Ada Chen'), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(editorField);
        expect(field.controller!.text, '# Plan\n\nPing @design-systems ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(find.byKey(const ValueKey('markdownMentionChip-@design-systems')), findsOneWidget);
        expect(find.byKey(const ValueKey('markdownMentionTeam-design-systems')), findsOneWidget);
        expect(find.text('@design-systems (trigger mention)'), findsOneWidget);
        expect(find.byKey(const ValueKey('markdownMentionCanonicalSource')), findsOneWidget);

        await tester.enterText(editorField, '`@sam` [@ada](https://x)');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(find.textContaining('(trigger mention)'), findsNothing);
        expect(find.byKey(const ValueKey('markdownMentionPerson-sam')), findsNothing);
        expect(find.byKey(const ValueKey('markdownMentionPerson-ada')), findsNothing);

        await tester.enterText(editorField, 'email@sam');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);

        await tester.enterText(editorField, 'Ping @ghost and @ada later');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(find.byKey(const ValueKey('markdownMentionChip-@ghost')), findsNothing);
        expect(find.byKey(const ValueKey('markdownMentionChip-@ada')), findsOneWidget);
        expect(find.byKey(const ValueKey('markdownMentionPerson-ada')), findsOneWidget);
      },
    );
  });
}
