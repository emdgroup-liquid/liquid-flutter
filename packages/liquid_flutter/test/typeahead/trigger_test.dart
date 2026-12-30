import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Future<List<LdTypeaheadSuggestionGroup>> _emptyAsyncTriggerGroups(
  String fragment,
) async =>
    const [];

void main() {
  group('LdQuery trigger mentions', () {
    const mentionTrigger = LdTypeaheadTrigger(
      characters: ['@'],
      constraint: LdTypeaheadTriggerConstraint.wordStart,
    );

    test('parses trigger mention tokens when triggers are configured', () {
      final query = LdQuery.parse(
        'hi @sam -@bob',
        triggers: const [mentionTrigger],
      );

      expect(query.tokens, hasLength(3));
      expect(query.tokens[0].kind, LdQueryTokenKind.freeText);
      expect(query.tokens[1].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[1].raw, '@sam');
      expect(query.tokens[1].isNegated, isFalse);
      expect(query.tokens[2].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[2].raw, '-@bob');
      expect(query.tokens[2].isNegated, isTrue);
      expect(query.serialize(), 'hi @sam -@bob');
    });

    test('leaves trigger characters as free text when no trigger is configured', () {
      final query = LdQuery.parse('hi @sam');

      expect(query.tokens[1].kind, LdQueryTokenKind.freeText);
    });

    test('keeps qualifier tokens when triggers are configured', () {
      final query = LdQuery.parse(
        'state:open @sam',
        qualifiers: const [LdTypeaheadQualifier(id: 'state')],
        triggers: const [mentionTrigger],
      );

      expect(query.tokens[0].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[1].kind, LdQueryTokenKind.triggerMention);
    });

    test('recognizes unconstrained triggers inside a token but keeps word-start triggers at word start', () {
      final unconstrained = LdQuery.parse(
        'email@sam',
        triggers: const [
          LdTypeaheadTrigger(characters: ['@'])
        ],
      );
      expect(unconstrained.tokens.single.kind, LdQueryTokenKind.triggerMention);

      final wordStart = LdQuery.parse(
        'email@sam',
        triggers: const [mentionTrigger],
      );
      expect(wordStart.tokens.single.kind, LdQueryTokenKind.freeText);
    });

    test('does not treat a trigger inside a recognized qualifier value as a mention', () {
      final query = LdQuery.parse(
        'label:@sam',
        qualifiers: const [LdTypeaheadQualifier(id: 'label')],
        triggers: const [
          LdTypeaheadTrigger(characters: ['@'])
        ],
      );

      expect(query.tokens.single.kind, LdQueryTokenKind.qualifier);
      expect(query.tokens.single.qualifierId, 'label');
    });
  });

  group('LdTypeaheadTrigger formatting', () {
    test('uses a custom formatter when provided', () {
      const trigger = LdTypeaheadTrigger(
        characters: ['@'],
        formatter: _formatHandle,
      );

      expect(
        trigger.formatSuggestion(
          const LdTypeaheadSuggestion(title: 'Sam Lee', value: 'sam'),
          '@',
        ),
        '@sam',
      );
    });

    test('defaults to the matched trigger character plus filter text or title', () {
      const trigger = LdTypeaheadTrigger(characters: ['/', '#']);

      expect(
        trigger.formatSuggestion(
          const LdTypeaheadSuggestion(title: 'Help', filterText: 'help'),
          '/',
        ),
        '/help',
      );
      expect(
        trigger.formatSuggestion(
          const LdTypeaheadSuggestion(title: 'Design'),
          '#',
        ),
        '#Design',
      );
    });
  });

  group('LdTypeaheadCompletionContext trigger resolution', () {
    const wordStartTrigger = LdTypeaheadTrigger(
      characters: ['@'],
      constraint: LdTypeaheadTriggerConstraint.wordStart,
    );
    const unconstrainedTrigger = LdTypeaheadTrigger(characters: ['@']);
    const qualifiers = [LdTypeaheadQualifier(id: 'state')];

    test('resolves a trigger context from the trigger start to the token end', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'hi @sa',
        caret: 6,
        qualifiers: qualifiers,
        triggers: const [wordStartTrigger],
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.trigger);
      expect(context.start, 3);
      expect(context.end, 6);
      expect(context.caret, 6);
      expect(context.fragment, 'sa');
      expect(context.triggerCharacter, '@');
      expect(context.trigger, same(wordStartTrigger));
    });

    test('resolves an empty fragment right after the trigger character', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: '@',
        caret: 1,
        qualifiers: qualifiers,
        triggers: const [wordStartTrigger],
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.trigger);
      expect(context.start, 0);
      expect(context.end, 1);
      expect(context.fragment, '');
    });

    test('enforces the word-start constraint', () {
      final blocked = LdTypeaheadCompletionContext.resolve(
        text: 'email@ex',
        caret: 8,
        qualifiers: qualifiers,
        triggers: const [wordStartTrigger],
      );
      expect(blocked!.type, isNot(LdTypeaheadCompletionType.trigger));
      expect(blocked.triggerCharacter, isNull);

      final allowedAfterSpace = LdTypeaheadCompletionContext.resolve(
        text: 'email @ex',
        caret: 9,
        qualifiers: qualifiers,
        triggers: const [wordStartTrigger],
      );
      expect(allowedAfterSpace!.type, LdTypeaheadCompletionType.trigger);
      expect(allowedAfterSpace.start, 6);
      expect(allowedAfterSpace.fragment, 'ex');
    });

    test('matches triggers inside tokens when unconstrained', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'email@ex',
        caret: 8,
        qualifiers: qualifiers,
        triggers: const [unconstrainedTrigger],
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.trigger);
      expect(context.start, 5);
      expect(context.end, 8);
      expect(context.fragment, 'ex');
    });

    test('picks the closest trigger character from multiple triggers', () {
      const triggers = [
        LdTypeaheadTrigger(characters: ['/', '#']),
        LdTypeaheadTrigger(characters: ['@']),
      ];
      final context = LdTypeaheadCompletionContext.resolve(
        text: '#one @two',
        caret: 9,
        qualifiers: qualifiers,
        triggers: triggers,
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.trigger);
      expect(context.triggerCharacter, '@');
      expect(context.start, 5);
      expect(context.fragment, 'two');

      final slash = LdTypeaheadCompletionContext.resolve(
        text: 'hello /cmd',
        caret: 10,
        qualifiers: qualifiers,
        triggers: triggers,
      );
      expect(slash!.triggerCharacter, '/');
      expect(slash.fragment, 'cmd');
    });

    test('does not open a trigger context with no triggers configured', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'hi @sa',
        caret: 6,
        qualifiers: qualifiers,
      );

      expect(context!.type, LdTypeaheadCompletionType.qualifier);
      expect(context.triggerCharacter, isNull);
    });

    test('keeps recognized qualifier value context ahead of trigger detection', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'state:@op',
        caret: 9,
        qualifiers: qualifiers,
        triggers: const [unconstrainedTrigger],
      );

      expect(context!.type, LdTypeaheadCompletionType.qualifierValue);
      expect(context.qualifier?.id, 'state');
    });
  });

  group('ldBuildTypeaheadSuggestionGroups for triggers', () {
    const trigger = LdTypeaheadTrigger(
      characters: ['@'],
      suggestionGroups: [
        LdTypeaheadSuggestionGroup(
          title: 'People',
          hint: 'Tagging teammates...',
          suggestions: [
            LdTypeaheadSuggestion(title: 'Alice', subtitle: 'Admin'),
            LdTypeaheadSuggestion(title: 'Bob', subtitle: 'Member'),
          ],
        ),
        LdTypeaheadSuggestionGroup(
          title: 'Teams',
          suggestions: [
            LdTypeaheadSuggestion(title: 'Design'),
          ],
        ),
      ],
    );

    LdTypeaheadCompletionContext contextFor(String fragment) {
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.trigger,
        start: 0,
        end: 2 + fragment.length,
        caret: 2 + fragment.length,
        fragment: fragment,
        triggerCharacter: '@',
        trigger: trigger,
      );
    }

    test('filters static grouped suggestions locally and keeps group titles and hints', () {
      final groups = ldBuildTypeaheadSuggestionGroups(
        context: contextFor('al'),
        query: const LdQuery(text: '@al', tokens: []),
        qualifiers: const [],
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'People');
      expect(groups.single.hint, 'Tagging teammates...');
      expect(groups.single.suggestions.map((s) => s.title), ['Alice']);

      final design = ldBuildTypeaheadSuggestionGroups(
        context: contextFor('design'),
        query: const LdQuery(text: '@design', tokens: []),
        qualifiers: const [],
      );
      expect(design, hasLength(1));
      expect(design.single.title, 'Teams');
      expect(design.single.suggestions.map((s) => s.title), ['Design']);

      final none = ldBuildTypeaheadSuggestionGroups(
        context: contextFor('zzz'),
        query: const LdQuery(text: '@zzz', tokens: []),
        qualifiers: const [],
      );
      expect(none, isEmpty);
    });

    test('shows all static groups for an empty fragment', () {
      final groups = ldBuildTypeaheadSuggestionGroups(
        context: contextFor(''),
        query: const LdQuery(text: '@', tokens: []),
        qualifiers: const [],
      );

      expect(groups.map((g) => g.title), ['People', 'Teams']);
    });

    test('uses async grouped suggestions as-is without local filtering', () {
      const asyncTrigger = LdTypeaheadTrigger(
        characters: ['@'],
        suggestionGroups: [
          LdTypeaheadSuggestionGroup(
            title: 'Static only',
            suggestions: [LdTypeaheadSuggestion(title: 'Static')],
          ),
        ],
        asyncSuggestionGroups: _emptyAsyncTriggerGroups,
      );
      final context = LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.trigger,
        start: 0,
        end: 4,
        caret: 4,
        fragment: 'zzz',
        triggerCharacter: '@',
        trigger: asyncTrigger,
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: const LdQuery(text: '@zzz', tokens: []),
        qualifiers: const [],
        asyncTriggerGroups: const [
          LdTypeaheadSuggestionGroup(
            title: 'Remote People',
            hint: 'From the server',
            suggestions: [LdTypeaheadSuggestion(title: 'Zoe')],
          ),
        ],
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Remote People');
      expect(groups.single.hint, 'From the server');
      expect(groups.single.suggestions.single.title, 'Zoe');

      final loading = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: const LdQuery(text: '@zzz', tokens: []),
        qualifiers: const [],
      );
      expect(loading, isEmpty);
    });

    test('does not append free-text suggestions during a trigger context', () {
      final groups = ldBuildTypeaheadSuggestionGroups(
        context: contextFor('al'),
        query: const LdQuery(text: '@al', tokens: []),
        qualifiers: const [],
        freeTextSuggestions: const [LdTypeaheadSuggestion(title: 'al free text')],
        freeTextGroupTitle: 'Free text',
      );

      expect(groups.map((g) => g.title), ['People']);
    });
  });
}

String _formatHandle(LdTypeaheadSuggestion suggestion) {
  return '@${suggestion.value}';
}
