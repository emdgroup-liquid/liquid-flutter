import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

void main() {
  group('LdTypeaheadCompletionContext.resolve', () {
    const qualifiers = [
      LdTypeaheadQualifier(id: 'is'),
      LdTypeaheadQualifier(id: 'state', aliases: ['st']),
      LdTypeaheadQualifier(id: 'label'),
    ];

    test('resolves fresh-token qualifier context with typed prefix', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'is',
        caret: 2,
        qualifiers: qualifiers,
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.qualifier);
      expect(context.start, 0);
      expect(context.end, 2);
      expect(context.caret, 2);
      expect(context.fragment, 'is');
      expect(context.isNegated, isFalse);
      expect(context.qualifier, isNull);
    });

    test('resolves a fresh token after whitespace at the caret', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'state:open ',
        caret: 11,
        qualifiers: qualifiers,
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.qualifier);
      expect(context.start, 11);
      expect(context.end, 11);
      expect(context.fragment, '');
    });

    test('resolves qualifier value context after key colon', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'state:',
        caret: 6,
        qualifiers: qualifiers,
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.qualifierValue);
      expect(context.start, 0);
      expect(context.end, 6);
      expect(context.fragment, '');
      expect(context.qualifier?.id, 'state');
    });

    test('resolves qualifier value fragment and strips opening quote', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'label:"good',
        caret: 11,
        qualifiers: qualifiers,
      );

      expect(context, isNotNull);
      expect(context!.type, LdTypeaheadCompletionType.qualifierValue);
      expect(context.fragment, 'good');
      expect(context.qualifier?.id, 'label');
    });

    test('resolves aliases case-insensitively and preserves negation range', () {
      final valueContext = LdTypeaheadCompletionContext.resolve(
        text: '-ST:op',
        caret: 6,
        qualifiers: qualifiers,
      );

      expect(valueContext, isNotNull);
      expect(valueContext!.type, LdTypeaheadCompletionType.qualifierValue);
      expect(valueContext.isNegated, isTrue);
      expect(valueContext.start, 0);
      expect(valueContext.end, 6);
      expect(valueContext.fragment, 'op');
      expect(valueContext.qualifier?.id, 'state');

      final freshContext = LdTypeaheadCompletionContext.resolve(
        text: '-sta',
        caret: 4,
        qualifiers: qualifiers,
      );
      expect(freshContext, isNotNull);
      expect(freshContext!.type, LdTypeaheadCompletionType.qualifier);
      expect(freshContext.isNegated, isTrue);
      expect(freshContext.start, 0);
      expect(freshContext.fragment, 'sta');
    });

    test('returns null for unknown key:value text', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'foo:bar',
        caret: 7,
        qualifiers: qualifiers,
      );

      expect(context, isNull);
    });
  });

  group('ldBuildTypeaheadSuggestionGroups', () {
    final qualifiers = [
      const LdTypeaheadQualifier(id: 'is', label: 'Is'),
      const LdTypeaheadQualifier(id: 'state', label: 'State', aliases: ['st']),
      const LdTypeaheadQualifier(
        id: 'label',
        label: 'Label',
        hint: 'Pick a label',
        valueSuggestions: [
          LdTypeaheadSuggestion(title: 'Good first issue', value: 'good first issue'),
          LdTypeaheadSuggestion(title: 'bug', value: 'bug'),
          LdTypeaheadSuggestion(title: 'documentation', value: 'docs'),
        ],
      ),
    ];

    test('suggests qualifiers filtered locally by typed prefix', () {
      const context = LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.qualifier,
        start: 0,
        end: 2,
        caret: 2,
        fragment: 'st',
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: const LdQuery(text: 'st', tokens: []),
        qualifiers: qualifiers,
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Qualifiers');
      expect(groups.single.suggestions.map((s) => s.title), ['State']);

      final allGroups = ldBuildTypeaheadSuggestionGroups(
        context: const LdTypeaheadCompletionContext(
          type: LdTypeaheadCompletionType.qualifier,
          start: 0,
          end: 0,
          caret: 0,
          fragment: '',
        ),
        query: const LdQuery(text: '', tokens: []),
        qualifiers: qualifiers,
      );
      expect(allGroups.single.suggestions.map((s) => s.title), ['Is', 'State', 'Label']);
    });

    test('filters static value suggestions locally by typed fragment', () {
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'label:docs',
        caret: 10,
        qualifiers: qualifiers,
      );
      final query = LdQuery.parse('label:docs', qualifiers: qualifiers);

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: qualifiers,
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Label');
      expect(groups.single.hint, 'Pick a label');
      expect(groups.single.suggestions.map((s) => s.title), ['documentation']);
    });

    test('hides non-repeatable qualifiers already present at fresh token', () {
      const repeatable = LdTypeaheadQualifier(id: 'state', multiple: true);
      const single = LdTypeaheadQualifier(id: 'is', multiple: false);
      final query = LdQuery.parse(
        'is:issue ',
        qualifiers: const [repeatable, single],
      );
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'is:issue ',
        caret: 9,
        qualifiers: const [repeatable, single],
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: const [repeatable, single],
      );

      expect(groups.single.suggestions.map((s) => s.title), ['state']);
    });

    test('allows repeated qualifiers by default at fresh token', () {
      const repeatable = LdTypeaheadQualifier(id: 'state');
      final query = LdQuery.parse(
        'state:open ',
        qualifiers: const [repeatable],
      );
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'state:open ',
        caret: 11,
        qualifiers: const [repeatable],
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: const [repeatable],
      );

      expect(groups.single.suggestions.map((s) => s.title), ['state']);
    });

    test('suppresses repeated value completion when multiple is false', () {
      const qualifier = LdTypeaheadQualifier(
        id: 'state',
        multiple: false,
        valueSuggestions: [
          LdTypeaheadSuggestion(title: 'Open', value: 'open'),
        ],
      );
      final query = LdQuery.parse(
        'state:open state:',
        qualifiers: const [qualifier],
      );
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'state:open state:',
        caret: 17,
        qualifiers: const [qualifier],
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: const [qualifier],
      );

      expect(groups, isEmpty);
    });

    test('appends a configurable free-text group after matching qualifiers', () {
      const context = LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.qualifier,
        start: 0,
        end: 2,
        caret: 2,
        fragment: 'st',
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: const LdQuery(text: 'st', tokens: []),
        qualifiers: qualifiers,
        freeTextSuggestions: const [
          LdTypeaheadSuggestion(title: 'statistics'),
        ],
        freeTextGroupTitle: 'Search instead',
        freeTextGroupHint: 'Free text',
      );

      expect(groups, hasLength(2));
      expect(groups[0].title, 'Qualifiers');
      expect(groups[0].suggestions.map((s) => s.title), ['State']);
      expect(groups[1].title, 'Search instead');
      expect(groups[1].hint, 'Free text');
      expect(groups[1].suggestions.map((s) => s.title), ['statistics']);
    });

    test('shows the free-text group even without matching qualifiers', () {
      const context = LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.qualifier,
        start: 0,
        end: 3,
        caret: 3,
        fragment: 'zzz',
      );

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: const LdQuery(text: 'zzz', tokens: []),
        qualifiers: qualifiers,
        freeTextSuggestions: const [
          LdTypeaheadSuggestion(title: 'zzz free text'),
        ],
        freeTextGroupTitle: 'Free text',
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Free text');
      expect(groups.single.suggestions.single.title, 'zzz free text');
    });

    test('hides the free-text group during an active qualifier context', () {
      final valueContext = LdTypeaheadCompletionContext.resolve(
        text: 'label:bug',
        caret: 9,
        qualifiers: qualifiers,
      );
      final query = LdQuery.parse('label:bug', qualifiers: qualifiers);

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: valueContext,
        query: query,
        qualifiers: qualifiers,
        freeTextSuggestions: const [
          LdTypeaheadSuggestion(title: 'bug free text'),
        ],
        freeTextGroupTitle: 'Free text',
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Label');
      expect(groups.single.suggestions.map((s) => s.title), ['bug']);
    });

    test('uses async Value suggestions as-is without local filtering', () {
      const qualifier = LdTypeaheadQualifier(
        id: 'label',
        label: 'Label',
        valueSuggestions: [
          LdTypeaheadSuggestion(title: 'Static only', value: 'static'),
        ],
        asyncValueSuggestions: _emptyAsyncValueSource,
      );
      final context = LdTypeaheadCompletionContext.resolve(
        text: 'label:zzz',
        caret: 9,
        qualifiers: const [qualifier],
      );
      final query = LdQuery.parse('label:zzz', qualifiers: const [qualifier]);

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: const [qualifier],
        asyncValueSuggestions: const [
          LdTypeaheadSuggestion(title: 'Good first issue', value: 'good first issue'),
        ],
      );

      expect(groups, hasLength(1));
      expect(groups.single.title, 'Label');
      expect(groups.single.suggestions.map((s) => s.title), ['Good first issue']);

      final loadingGroups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: const [qualifier],
      );
      expect(loadingGroups, isEmpty);
    });

    test('filters opaque Value suggestions through the qualifier formatter', () {
      final qualifier = LdTypeaheadQualifier(
        id: 'label',
        valueSuggestions: const [
          LdTypeaheadSuggestion(
            title: 'Good first issue',
            value: _TestLabel('good first issue'),
          ),
          LdTypeaheadSuggestion(
            title: 'Bug',
            value: _TestLabel('bug'),
          ),
        ],
        valueFormatter: (value) => (value as _TestLabel).id,
        valueParser: (raw) => _TestLabel(raw),
      );
      final text = 'label:good';
      final context = LdTypeaheadCompletionContext.resolve(
        text: text,
        caret: text.length,
        qualifiers: [qualifier],
      );
      final query = LdQuery.parse(text, qualifiers: [qualifier]);

      final groups = ldBuildTypeaheadSuggestionGroups(
        context: context,
        query: query,
        qualifiers: [qualifier],
      );

      expect(groups.single.suggestions.single.value, const _TestLabel('good first issue'));
      expect(
        qualifier.formatSuggestionValue(groups.single.suggestions.single),
        'good first issue',
      );
      expect(LdQuery.serializeValue('good first issue'), '"good first issue"');
      final parsed = LdQuery.parse(
        'label:${LdQuery.serializeValue('good first issue')}',
        qualifiers: [qualifier],
      );
      expect(parsed.tokens.single.value, const _TestLabel('good first issue'));
    });
  });
}

Future<List<LdTypeaheadSuggestion>> _emptyAsyncValueSource(String fragment) async => const [];

class _TestLabel {
  const _TestLabel(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _TestLabel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
