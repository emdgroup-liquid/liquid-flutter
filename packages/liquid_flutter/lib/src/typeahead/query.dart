export 'query_types.dart';

import 'query_types.dart';

/// The kind of one Token in an [LdQuery].
enum LdQueryTokenKind {
  /// Plain text without a recognized Qualifier. Unknown `key:value` text stays
  /// Free text.
  freeText,

  /// A `key:value` Token whose key matched a registered Qualifier.
  qualifier,

  /// An inline Trigger mention or command inserted by a Trigger.
  triggerMention,
}

/// One whitespace-separated unit of an [LdQuery].
class LdQueryToken {
  const LdQueryToken({
    required this.start,
    required this.end,
    required this.raw,
    required this.kind,
    this.isNegated = false,
    this.qualifierId,
    this.rawValue,
    this.value,
    this.isIncomplete = false,
  });

  /// Inclusive start offset in the canonical Query text.
  final int start;

  /// Exclusive end offset in the canonical Query text.
  final int end;

  /// Raw source text of the Token, including any leading `-` or quotes.
  final String raw;

  /// Whether this Token is Free text, a Qualifier, or a Trigger mention.
  final LdQueryTokenKind kind;

  /// Whether a leading `-` negated this Token.
  final bool isNegated;

  /// Normalized lowercase Qualifier id for Qualifier Tokens.
  final String? qualifierId;

  /// Raw value after `key:` without surrounding quotes, when this is a
  /// Qualifier Token.
  final String? rawValue;

  /// Typed value produced by the Qualifier's value parser, when configured.
  final Object? value;

  /// Whether this is the trailing Token and has no whitespace delimiter after
  /// it, so the user may still be editing it.
  final bool isIncomplete;

  /// Character length of the Token range.
  int get length => end - start;

  /// Whether this Token is a recognized Qualifier Token.
  bool get isQualifier => kind == LdQueryTokenKind.qualifier;

  /// Whether this Token is Free text.
  bool get isFreeText => kind == LdQueryTokenKind.freeText;

  /// Whether this Token is a Trigger mention.
  bool get isTriggerMention => kind == LdQueryTokenKind.triggerMention;

  @override
  bool operator ==(Object other) {
    return other is LdQueryToken &&
        other.start == start &&
        other.end == end &&
        other.raw == raw &&
        other.kind == kind &&
        other.isNegated == isNegated &&
        other.qualifierId == qualifierId &&
        other.rawValue == rawValue &&
        other.value == value &&
        other.isIncomplete == isIncomplete;
  }

  @override
  int get hashCode => Object.hash(
        start,
        end,
        raw,
        kind,
        isNegated,
        qualifierId,
        rawValue,
        value,
        isIncomplete,
      );

  @override
  String toString() => 'LdQueryToken($start..$end, ${kind.name}, raw: $raw, '
      'negated: $isNegated, qualifierId: $qualifierId, '
      'rawValue: $rawValue, value: $value, incomplete: $isIncomplete)';
}

/// A parsed Typeahead Query.
///
/// [text] is the canonical flat Query text. Tokens are derived from it and
/// never replace it as the source of truth. The parser is forgiving: unknown
/// `key:value` text remains Free text and no error state is produced.
class LdQuery {
  const LdQuery({required this.text, required this.tokens});

  /// Canonical raw Query text.
  final String text;

  /// Ordered Tokens parsed from [text].
  final List<LdQueryToken> tokens;

  /// Parses [text] into an [LdQuery] using the registered [qualifiers].
  ///
  /// The grammar is whitespace-separated Tokens combined with implicit AND:
  /// optional leading `-` negation, `key:value` Qualifier Tokens matched
  /// case-insensitively against [qualifiers] ids and aliases, quoted Values
  /// with `"` (supporting `\"` and `\\` escapes), and plain Free text for
  /// everything else. There is no `OR`, grouping, or parentheses.
  factory LdQuery.parse(
    String text, {
    Iterable<LdQueryQualifier> qualifiers = const [],
    Iterable<LdQueryTrigger> triggers = const [],
  }) {
    final triggerList = triggers.toList(growable: false);
    final qualifierByKey = <String, LdQueryQualifier>{};
    for (final qualifier in qualifiers) {
      qualifierByKey.putIfAbsent(
        qualifier.id.toLowerCase(),
        () => qualifier,
      );
    }
    for (final qualifier in qualifiers) {
      for (final alias in qualifier.aliases) {
        qualifierByKey.putIfAbsent(alias.toLowerCase(), () => qualifier);
      }
    }

    final rawTokens = _scanRawTokens(text);
    final tokens = <LdQueryToken>[];

    for (var index = 0; index < rawTokens.length; index++) {
      final rawToken = rawTokens[index];
      final isTrailing = index == rawTokens.length - 1;
      final isIncomplete = isTrailing && rawToken.end == text.length;

      var isNegated = false;
      var body = rawToken.raw;
      var bodyOffset = rawToken.start;
      if (body.length > 1 && body.startsWith('-')) {
        isNegated = true;
        body = body.substring(1);
        bodyOffset++;
      }

      LdQueryTokenKind kind = LdQueryTokenKind.freeText;
      String? qualifierId;
      String? rawValue;
      Object? value;

      final colonIndex = body.indexOf(':');
      final qualifier = colonIndex > 0
          ? qualifierByKey[body.substring(0, colonIndex).toLowerCase()]
          : null;
      final hasUnrecognizedKey = colonIndex > 0 && qualifier == null;
      if (qualifier != null) {
        kind = LdQueryTokenKind.qualifier;
        qualifierId = qualifier.id.toLowerCase();
        rawValue = _parseRawValue(body.substring(colonIndex + 1));
        value = qualifier.valueParser?.call(rawValue);
      } else if (!hasUnrecognizedKey &&
          _containsTriggerMention(
            text: text,
            bodyOffset: bodyOffset,
            body: body,
            triggers: triggerList,
          )) {
        kind = LdQueryTokenKind.triggerMention;
      }

      tokens.add(
        LdQueryToken(
          start: rawToken.start,
          end: rawToken.end,
          raw: rawToken.raw,
          kind: kind,
          isNegated: isNegated,
          qualifierId: qualifierId,
          rawValue: rawValue,
          value: value,
          isIncomplete: isIncomplete,
        ),
      );
    }

    return LdQuery(text: text, tokens: List.unmodifiable(tokens));
  }

  /// The final Token when present.
  LdQueryToken? get trailingToken => tokens.isEmpty ? null : tokens.last;

  /// The incomplete trailing Token when the Query ends mid-token.
  LdQueryToken? get incompleteTrailingToken => hasIncompleteTrailingToken ? tokens.last : null;

  /// Whether the Query's final Token is incomplete.
  bool get hasIncompleteTrailingToken => tokens.isNotEmpty && tokens.last.isIncomplete;

  bool get isEmpty => tokens.isEmpty;

  bool get isNotEmpty => tokens.isNotEmpty;

  /// Serializes this Query to canonical flat text.
  ///
  /// Existing Free text is preserved as written, Qualifier keys are emitted in
  /// normalized lowercase, and Values are quoted only when they contain
  /// whitespace, quotes, or backslashes.
  String serialize() => serializeTokens(tokens);

  /// Serializes one raw Qualifier Value, quoting it only when needed.
  static String serializeValue(String rawValue) {
    return _requiresQuoting(rawValue) ? '"${_escapeValue(rawValue)}"' : rawValue;
  }

  /// Serializes [tokens] to canonical flat Query text.
  ///
  /// Whitespace-separated Tokens are joined by single spaces. Contiguous
  /// Tokens, such as Markdown-aware tokens split out of one source word, are
  /// joined without inserting extra whitespace.
  static String serializeTokens(Iterable<LdQueryToken> tokens) {
    final buffer = StringBuffer();
    LdQueryToken? previous;
    for (final token in tokens) {
      if (previous != null && token.start > previous.end) {
        buffer.write(' ');
      }
      buffer.write(_serializeToken(token));
      previous = token;
    }
    return buffer.toString();
  }

  static String _serializeToken(LdQueryToken token) {
    switch (token.kind) {
      case LdQueryTokenKind.freeText:
      case LdQueryTokenKind.triggerMention:
        if (token.isNegated && !token.raw.startsWith('-')) {
          return '-${token.raw}';
        }
        return token.raw;
      case LdQueryTokenKind.qualifier:
        final key = token.qualifierId ?? '';
        final rawValue = token.rawValue ?? '';
        final value = serializeValue(rawValue);
        return '${token.isNegated ? '-' : ''}$key:$value';
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! LdQuery || other.text != text) return false;
    if (other.tokens.length != tokens.length) return false;
    for (var i = 0; i < tokens.length; i++) {
      if (other.tokens[i] != tokens[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(text, Object.hashAll(tokens));

  @override
  String toString() => 'LdQuery(text: $text, tokens: $tokens)';
}

class _RawToken {
  const _RawToken(this.start, this.end, this.raw);

  final int start;
  final int end;
  final String raw;
}

bool _isWhitespace(String char) => char.trim().isEmpty;

List<_RawToken> _scanRawTokens(String text) {
  final tokens = <_RawToken>[];
  var index = 0;
  while (index < text.length) {
    while (index < text.length && _isWhitespace(text[index])) {
      index++;
    }
    if (index >= text.length) break;

    final start = index;
    var inQuote = false;
    var escaped = false;
    while (index < text.length) {
      final char = text[index];
      if (inQuote) {
        if (escaped) {
          escaped = false;
          index++;
          continue;
        }
        if (char == r'\') {
          escaped = true;
          index++;
          continue;
        }
        if (char == '"') {
          inQuote = false;
        }
        index++;
        continue;
      }
      if (_isWhitespace(char)) break;
      if (char == '"') {
        inQuote = true;
      }
      index++;
    }
    tokens.add(_RawToken(start, index, text.substring(start, index)));
  }
  return tokens;
}

bool _containsTriggerMention({
  required String text,
  required int bodyOffset,
  required String body,
  required List<LdQueryTrigger> triggers,
}) {
  for (final trigger in triggers) {
    for (final character in trigger.characters) {
      if (character.isEmpty) continue;
      var searchStart = 0;
      while (true) {
        final index = body.indexOf(character, searchStart);
        if (index < 0) break;
        final absoluteIndex = bodyOffset + index;
        if (trigger.constraint == LdTypeaheadTriggerConstraint.none ||
            absoluteIndex == 0 ||
            !_isWordCharacter(text[absoluteIndex - 1])) {
          return true;
        }
        searchStart = index + 1;
      }
    }
  }
  return false;
}

bool _isWordCharacter(String character) {
  final code = character.codeUnitAt(0);
  final isDigit = code >= 0x30 && code <= 0x39;
  final isUnderscore = code == 0x5F;
  final isLetter = character.toLowerCase() != character.toUpperCase();
  return isDigit || isUnderscore || isLetter;
}

String _parseRawValue(String raw) {
  if (!raw.startsWith('"')) return raw;

  final buffer = StringBuffer();
  var escaped = false;
  for (var i = 1; i < raw.length; i++) {
    final char = raw[i];
    if (escaped) {
      buffer.write(char);
      escaped = false;
      continue;
    }
    if (char == r'\') {
      escaped = true;
      continue;
    }
    if (char == '"') {
      break;
    }
    buffer.write(char);
  }
  if (escaped) {
    buffer.write(r'\');
  }
  return buffer.toString();
}

bool _requiresQuoting(String value) {
  if (value.isEmpty) return false;
  if (value.contains('"') || value.contains(r'\')) return true;
  for (var i = 0; i < value.length; i++) {
    if (_isWhitespace(value[i])) return true;
  }
  return false;
}

String _escapeValue(String value) {
  final buffer = StringBuffer();
  for (var i = 0; i < value.length; i++) {
    final char = value[i];
    if (char == r'\' || char == '"') {
      buffer.write(r'\');
    }
    buffer.write(char);
  }
  return buffer.toString();
}
