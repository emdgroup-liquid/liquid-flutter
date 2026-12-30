import 'package:liquid_flutter/src/typeahead/query.dart';
import 'package:test/test.dart';

class _Qualifier implements LdQueryQualifier {
  const _Qualifier({
    required this.id,
    this.aliases = const [],
    this.valueParser,
  });

  @override
  final String id;

  @override
  final List<String> aliases;

  @override
  final LdTypeaheadValueParser? valueParser;
}

class _Trigger implements LdQueryTrigger {
  const _Trigger({
    required this.characters,
    this.constraint = LdTypeaheadTriggerConstraint.none,
  });

  @override
  final List<String> characters;

  @override
  final LdTypeaheadTriggerConstraint constraint;
}

void main() {
  group('LdQuery.parse', () {
    test('parses whitespace-separated free text with implicit AND', () {
      final query = LdQuery.parse('hello world');

      expect(query.text, 'hello world');
      expect(query.tokens, hasLength(2));

      final first = query.tokens[0];
      expect(first.start, 0);
      expect(first.end, 5);
      expect(first.raw, 'hello');
      expect(first.kind, LdQueryTokenKind.freeText);
      expect(first.isNegated, isFalse);
      expect(first.qualifierId, isNull);
      expect(first.rawValue, isNull);
      expect(first.value, isNull);

      final second = query.tokens[1];
      expect(second.start, 6);
      expect(second.end, 11);
      expect(second.raw, 'world');
      expect(second.kind, LdQueryTokenKind.freeText);
    });

    test('parses a quoted qualifier value as one token', () {
      final qualifiers = [
        _Qualifier(
          id: 'label',
          valueParser: (raw) => 'typed:$raw',
        ),
      ];
      final query = LdQuery.parse(
        'label:"good first issue"',
        qualifiers: qualifiers,
      );

      expect(query.tokens, hasLength(1));
      final token = query.tokens.single;
      expect(token.start, 0);
      expect(token.end, 24);
      expect(token.raw, 'label:"good first issue"');
      expect(token.kind, LdQueryTokenKind.qualifier);
      expect(token.qualifierId, 'label');
      expect(token.rawValue, 'good first issue');
      expect(token.value, 'typed:good first issue');
      expect(token.isNegated, isFalse);
    });

    test('parses a negated qualifier token', () {
      final query = LdQuery.parse(
        '-state:open',
        qualifiers: [const _Qualifier(id: 'state')],
      );

      final token = query.tokens.single;
      expect(token.start, 0);
      expect(token.end, 11);
      expect(token.raw, '-state:open');
      expect(token.kind, LdQueryTokenKind.qualifier);
      expect(token.isNegated, isTrue);
      expect(token.qualifierId, 'state');
      expect(token.rawValue, 'open');
    });

    test('unknown key:value remains free text with no qualifier fields', () {
      final query = LdQuery.parse(
        'foo:bar',
        qualifiers: [const _Qualifier(id: 'state')],
      );

      final token = query.tokens.single;
      expect(token.kind, LdQueryTokenKind.freeText);
      expect(token.raw, 'foo:bar');
      expect(token.qualifierId, isNull);
      expect(token.rawValue, isNull);
      expect(token.value, isNull);
    });

    test('unknown key:value containing a trigger character remains free text', () {
      const wordStartTrigger = _Trigger(
        characters: ['@'],
        constraint: LdTypeaheadTriggerConstraint.wordStart,
      );
      const unconstrainedTrigger = _Trigger(characters: ['@']);

      final wordStart = LdQuery.parse(
        'foo:@bar',
        qualifiers: const [_Qualifier(id: 'state')],
        triggers: const [wordStartTrigger],
      );
      final wordStartToken = wordStart.tokens.single;
      expect(wordStartToken.kind, LdQueryTokenKind.freeText);
      expect(wordStartToken.raw, 'foo:@bar');
      expect(wordStartToken.qualifierId, isNull);
      expect(wordStartToken.rawValue, isNull);

      final unconstrained = LdQuery.parse(
        'foo:a@b',
        qualifiers: const [_Qualifier(id: 'state')],
        triggers: const [unconstrainedTrigger],
      );
      final unconstrainedToken = unconstrained.tokens.single;
      expect(unconstrainedToken.kind, LdQueryTokenKind.freeText);
      expect(unconstrainedToken.raw, 'foo:a@b');
      expect(unconstrainedToken.qualifierId, isNull);
      expect(unconstrainedToken.rawValue, isNull);
    });

    test('qualifier keys match case-insensitively and normalize to lowercase', () {
      final qualifiers = [
        const _Qualifier(id: 'state', aliases: ['st']),
      ];
      final query = LdQuery.parse(
        'STATE:open ST:draft',
        qualifiers: qualifiers,
      );

      expect(query.tokens, hasLength(2));
      expect(query.tokens[0].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[0].qualifierId, 'state');
      expect(query.tokens[0].rawValue, 'open');
      expect(query.tokens[1].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[1].qualifierId, 'state');
      expect(query.tokens[1].rawValue, 'draft');
    });

    test('supports typed values through the qualifier', () {
      final qualifiers = [
        _Qualifier(
          id: 'priority',
          valueParser: (raw) => int.tryParse(raw),
        ),
      ];
      final query = LdQuery.parse(
        'priority:3 priority:high',
        qualifiers: qualifiers,
      );

      expect(query.tokens[0].rawValue, '3');
      expect(query.tokens[0].value, 3);
      expect(query.tokens[1].rawValue, 'high');
      expect(query.tokens[1].value, isNull);
    });

    test('flags incomplete trailing tokens', () {
      final qualifiers = [const _Qualifier(id: 'state')];

      final trailing = LdQuery.parse('state:open', qualifiers: qualifiers);
      expect(trailing.tokens.single.isIncomplete, isTrue);
      expect(trailing.hasIncompleteTrailingToken, isTrue);
      expect(trailing.trailingToken?.raw, 'state:open');

      final complete = LdQuery.parse('state:open ', qualifiers: qualifiers);
      expect(complete.tokens.single.isIncomplete, isFalse);
      expect(complete.hasIncompleteTrailingToken, isFalse);

      final onlyLast = LdQuery.parse(
        'state:open is:',
        qualifiers: [const _Qualifier(id: 'state'), const _Qualifier(id: 'is')],
      );
      expect(onlyLast.tokens[0].isIncomplete, isFalse);
      expect(onlyLast.tokens[1].isIncomplete, isTrue);
      expect(onlyLast.tokens[1].rawValue, '');
    });

    test('handles empty and whitespace-only input', () {
      expect(LdQuery.parse('').tokens, isEmpty);
      expect(LdQuery.parse('   ').tokens, isEmpty);
    });

    test('supports escaped quotes inside a quoted value', () {
      final qualifiers = [const _Qualifier(id: 'label')];
      final query = LdQuery.parse(
        r'label:"say \"hi\"" ',
        qualifiers: qualifiers,
      );

      final token = query.tokens.single;
      expect(token.kind, LdQueryTokenKind.qualifier);
      expect(token.rawValue, 'say "hi"');
    });

    test('unclosed quote is parsed forgivingly as an incomplete token', () {
      final qualifiers = [const _Qualifier(id: 'label')];
      final query = LdQuery.parse(
        'label:"good first',
        qualifiers: qualifiers,
      );

      final token = query.tokens.single;
      expect(token.kind, LdQueryTokenKind.qualifier);
      expect(token.rawValue, 'good first');
      expect(token.isIncomplete, isTrue);
    });
  });

  group('LdQuery serialization', () {
    test('canonical serializer round-trips Query text', () {
      final qualifiers = [const _Qualifier(id: 'state'), const _Qualifier(id: 'label')];
      const canonical = 'is:issue state:open label:"good first issue" -draft';
      final query = LdQuery.parse(
        canonical,
        qualifiers: [...qualifiers, const _Qualifier(id: 'is')],
      );

      expect(query.serialize(), canonical);

      final reparsed =
          LdQuery.parse(query.serialize(), qualifiers: [...qualifiers, const _Qualifier(id: 'is')]);
      expect(reparsed.tokens, hasLength(query.tokens.length));
      for (var i = 0; i < query.tokens.length; i++) {
        expect(reparsed.tokens[i].raw, query.tokens[i].raw);
        expect(reparsed.tokens[i].kind, query.tokens[i].kind);
        expect(reparsed.tokens[i].isNegated, query.tokens[i].isNegated);
        expect(reparsed.tokens[i].qualifierId, query.tokens[i].qualifierId);
        expect(reparsed.tokens[i].rawValue, query.tokens[i].rawValue);
      }
    });

    test('normalizes spacing and quotes values containing spaces', () {
      final qualifiers = [const _Qualifier(id: 'label')];
      final query = LdQuery.parse(
        '  foo   label:"good first issue"  -STATE:open ',
        qualifiers: [...qualifiers, const _Qualifier(id: 'state')],
      );

      expect(
        query.serialize(),
        'foo label:"good first issue" -state:open',
      );
    });

    test('preserves existing free text when serializing tokens', () {
      final query = LdQuery.parse('MiXeD foo:bar baz qux');

      expect(query.serialize(), 'MiXeD foo:bar baz qux');
    });

    test('escapes quotes and backslashes in serialized quoted values', () {
      final qualifiers = [const _Qualifier(id: 'label')];
      final query = LdQuery.parse(
        r'label:"say \"hi\" \\ bye"',
        qualifiers: qualifiers,
      );

      expect(query.serialize(), r'label:"say \"hi\" \\ bye"');
    });

    test('serializes trigger mention tokens from the Token model', () {
      final token = LdQueryToken(
        start: 0,
        end: 4,
        raw: '@sam',
        kind: LdQueryTokenKind.triggerMention,
      );

      expect(LdQuery.serializeTokens([token]), '@sam');
    });

    test('parses word-start trigger mentions and applies negation', () {
      const trigger = _Trigger(
        characters: ['@'],
        constraint: LdTypeaheadTriggerConstraint.wordStart,
      );
      final query = LdQuery.parse(
        'hi @sam -@bob email@sam',
        triggers: const [trigger],
      );

      expect(query.tokens, hasLength(4));
      expect(query.tokens[1].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[1].raw, '@sam');
      expect(query.tokens[1].isNegated, isFalse);
      expect(query.tokens[2].kind, LdQueryTokenKind.triggerMention);
      expect(query.tokens[2].raw, '-@bob');
      expect(query.tokens[2].isNegated, isTrue);
      expect(query.tokens[3].kind, LdQueryTokenKind.freeText);
      expect(query.serialize(), 'hi @sam -@bob email@sam');
    });
  });
}
