import 'qualifier.dart';
import 'query.dart';
import 'suggestion.dart';
import 'trigger.dart';

/// The active completion context type in a Typeahead Query.
enum LdTypeaheadCompletionType {
  /// A fresh token or a Qualifier key being edited; suggests Qualifiers.
  qualifier,

  /// After `key:`; suggests the Qualifier's Values.
  qualifierValue,

  /// After an inline Trigger character.
  trigger,
}

/// The completion context around the caret in a Typeahead Query.
///
/// This model is shared by Qualifier completion and future inline Triggers:
/// each context identifies the type, the Token range being completed, the
/// typed [fragment] used for filtering, and any recognised [qualifier] or
/// [triggerCharacter].
class LdTypeaheadCompletionContext {
  const LdTypeaheadCompletionContext({
    required this.type,
    required this.start,
    required this.end,
    required this.caret,
    required this.fragment,
    this.isNegated = false,
    this.qualifier,
    this.triggerCharacter,
    this.trigger,
  });

  /// What kind of completion is active.
  final LdTypeaheadCompletionType type;

  /// Inclusive start offset of the Token range to replace on accept. Includes
  /// any leading `-` negation.
  final int start;

  /// Exclusive end offset of the Token range to replace on accept.
  final int end;

  /// Caret offset the context was resolved at.
  final int caret;

  /// Typed text used for local filtering, excluding syntax such as `-` or the
  /// Qualifier `key:` prefix.
  final String fragment;

  /// Whether the Token range being completed is negated with a leading `-`.
  final bool isNegated;

  /// The recognized Qualifier in a [LdTypeaheadCompletionType.qualifierValue]
  /// context.
  final LdTypeaheadQualifier? qualifier;

  /// The Trigger character in a [LdTypeaheadCompletionType.trigger] context.
  final String? triggerCharacter;

  /// The Trigger definition in a [LdTypeaheadCompletionType.trigger] context.
  final LdTypeaheadTrigger? trigger;

  /// Resolves the completion context at [caret] in [text].
  ///
  /// Returns `null` when no completion applies, for example after an unknown
  /// `foo:` key. Recognized Qualifier contexts take precedence over inline
  /// Triggers; otherwise the closest matching Trigger character before the
  /// caret that satisfies its constraint opens a Trigger context.
  static LdTypeaheadCompletionContext? resolve({
    required String text,
    required int caret,
    required Iterable<LdTypeaheadQualifier> qualifiers,
    Iterable<LdTypeaheadTrigger> triggers = const [],
  }) {
    final safeCaret = caret.clamp(0, text.length);
    final bounds = _findTokenBounds(text, safeCaret);

    if (bounds == null) {
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.qualifier,
        start: safeCaret,
        end: safeCaret,
        caret: safeCaret,
        fragment: '',
      );
    }

    final raw = text.substring(bounds.start, bounds.end);
    var isNegated = false;
    var bodyStart = 0;
    if (raw.length > 1 && raw.startsWith('-')) {
      isNegated = true;
      bodyStart = 1;
    }
    final body = raw.substring(bodyStart);
    final bodyOffset = bounds.start + bodyStart;
    final relativeCaret = (safeCaret - bodyOffset).clamp(0, body.length);

    final colonIndex = body.indexOf(':');
    LdTypeaheadQualifier? recognizedQualifier;
    if (colonIndex > 0) {
      recognizedQualifier = _qualifierForKey(
        qualifiers,
        body.substring(0, colonIndex),
      );
    }
    if (recognizedQualifier != null) {
      if (relativeCaret <= colonIndex) {
        final fragment = body.substring(0, relativeCaret);
        return LdTypeaheadCompletionContext(
          type: LdTypeaheadCompletionType.qualifier,
          start: bounds.start,
          end: bounds.end,
          caret: safeCaret,
          fragment: fragment,
          isNegated: isNegated,
        );
      }

      var fragment = body.substring(colonIndex + 1, relativeCaret);
      if (fragment.startsWith('"')) {
        fragment = fragment.substring(1);
      }
      if (fragment.endsWith('"')) {
        fragment = fragment.substring(0, fragment.length - 1);
      }
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.qualifierValue,
        start: bounds.start,
        end: bounds.end,
        caret: safeCaret,
        fragment: fragment,
        isNegated: isNegated,
        qualifier: recognizedQualifier,
      );
    }

    final triggerMatch = _findTriggerMatch(
      text: text,
      start: bodyOffset,
      caret: safeCaret,
      triggers: triggers,
    );
    if (triggerMatch != null) {
      final fragment = text.substring(
        triggerMatch.index + triggerMatch.character.length,
        safeCaret,
      );
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.trigger,
        start: triggerMatch.index,
        end: bounds.end,
        caret: safeCaret,
        fragment: fragment,
        isNegated: isNegated,
        triggerCharacter: triggerMatch.character,
        trigger: triggerMatch.trigger,
      );
    }

    if (colonIndex > 0) {
      return null;
    }
    if (colonIndex == 0) {
      return null;
    }

    final fragment = body.substring(0, relativeCaret);
    return LdTypeaheadCompletionContext(
      type: LdTypeaheadCompletionType.qualifier,
      start: bounds.start,
      end: bounds.end,
      caret: safeCaret,
      fragment: fragment,
      isNegated: isNegated,
    );
  }
}

/// Builds the Suggestion Groups for [context] given [query] and [qualifiers].
///
/// Fresh-token contexts suggest Qualifiers filtered locally by the typed
/// prefix, optionally followed by a trailing free-text group from
/// [freeTextSuggestions] titled [freeTextGroupTitle] with [freeTextGroupHint].
/// The free-text group is hidden during an active Qualifier context.
///
/// Qualifier Value contexts suggest the Qualifier's static Values filtered
/// locally by the typed fragment. When the Qualifier defines an async source,
/// [asyncValueSuggestions] is used as-is (the source owns matching) and the
/// static list is ignored. Non-repeatable Qualifiers are hidden when already
/// present elsewhere in the Query.
List<LdTypeaheadSuggestionGroup> ldBuildTypeaheadSuggestionGroups({
  required LdTypeaheadCompletionContext? context,
  required LdQuery query,
  required Iterable<LdTypeaheadQualifier> qualifiers,
  String qualifierGroupTitle = 'Qualifiers',
  String? qualifierGroupHint,
  List<LdTypeaheadSuggestion> freeTextSuggestions = const [],
  String freeTextGroupTitle = 'Suggestions',
  String? freeTextGroupHint,
  List<LdTypeaheadSuggestion> asyncValueSuggestions = const [],
  List<LdTypeaheadSuggestionGroup> asyncTriggerGroups = const [],
}) {
  if (context == null) return const [];
  final qualifierList = qualifiers.toList(growable: false);

  switch (context.type) {
    case LdTypeaheadCompletionType.qualifier:
      final usedIds = _usedQualifierIds(query, context);
      final fragment = context.fragment.toLowerCase();
      final suggestions = <LdTypeaheadSuggestion>[];
      for (final qualifier in qualifierList) {
        if (!_qualifierMatchesPrefix(qualifier, fragment)) continue;
        if (!qualifier.multiple && usedIds.contains(qualifier.id.toLowerCase())) {
          continue;
        }
        suggestions.add(
          LdTypeaheadSuggestion(
            title: qualifier.displayLabel,
            subtitle: qualifier.description,
            leading: qualifier.icon,
            value: qualifier,
            filterText: qualifier.id,
          ),
        );
      }
      final groups = <LdTypeaheadSuggestionGroup>[];
      if (suggestions.isNotEmpty) {
        groups.add(
          LdTypeaheadSuggestionGroup(
            title: qualifierGroupTitle,
            hint: qualifierGroupHint,
            suggestions: suggestions,
          ),
        );
      }
      if (freeTextSuggestions.isNotEmpty) {
        groups.add(
          LdTypeaheadSuggestionGroup(
            title: freeTextGroupTitle,
            hint: freeTextGroupHint,
            suggestions: List.unmodifiable(freeTextSuggestions),
          ),
        );
      }
      return groups;

    case LdTypeaheadCompletionType.qualifierValue:
      final qualifier = context.qualifier;
      if (qualifier == null) return const [];
      if (!qualifier.multiple &&
          _usedQualifierIds(query, context).contains(qualifier.id.toLowerCase())) {
        return const [];
      }
      final List<LdTypeaheadSuggestion> suggestions;
      if (qualifier.asyncValueSuggestions != null) {
        suggestions = List.unmodifiable(asyncValueSuggestions);
      } else {
        final fragment = context.fragment.toLowerCase();
        suggestions = qualifier.valueSuggestions.where((suggestion) {
          if (fragment.isEmpty) return true;
          return _suggestionMatchesFragment(
            suggestion,
            qualifier.formatSuggestionValue(suggestion),
            fragment,
          );
        }).toList(growable: false);
      }
      if (suggestions.isEmpty) return const [];
      return [
        LdTypeaheadSuggestionGroup(
          title: qualifier.displayLabel,
          hint: qualifier.hint,
          suggestions: suggestions,
        ),
      ];

    case LdTypeaheadCompletionType.trigger:
      final trigger = context.trigger;
      if (trigger == null) return const [];
      if (trigger.asyncSuggestionGroups != null) {
        return List.unmodifiable(asyncTriggerGroups);
      }
      final fragment = context.fragment.toLowerCase();
      final groups = <LdTypeaheadSuggestionGroup>[];
      for (final group in trigger.suggestionGroups) {
        final suggestions = group.suggestions.where((suggestion) {
          if (fragment.isEmpty) return true;
          return suggestion.searchableText.toLowerCase().contains(fragment);
        }).toList(growable: false);
        if (suggestions.isEmpty) continue;
        groups.add(
          LdTypeaheadSuggestionGroup(
            title: group.title,
            hint: group.hint,
            suggestions: suggestions,
          ),
        );
      }
      return groups;
  }
}

class _TokenBounds {
  const _TokenBounds(this.start, this.end);

  final int start;
  final int end;
}

class _TriggerMatch {
  const _TriggerMatch(this.trigger, this.character, this.index);

  final LdTypeaheadTrigger trigger;
  final String character;
  final int index;
}

_TriggerMatch? _findTriggerMatch({
  required String text,
  required int start,
  required int caret,
  required Iterable<LdTypeaheadTrigger> triggers,
}) {
  if (caret <= start) return null;
  final prefix = text.substring(start, caret);
  _TriggerMatch? best;
  for (final trigger in triggers) {
    for (final character in trigger.characters) {
      if (character.isEmpty || character.length > prefix.length) continue;
      var searchEnd = prefix.length - character.length;
      while (searchEnd >= 0) {
        final localIndex = prefix.lastIndexOf(character, searchEnd);
        if (localIndex < 0) break;
        final absoluteIndex = start + localIndex;
        if (_triggerAllowedAt(
          text,
          absoluteIndex,
          trigger.constraint,
        )) {
          if (best == null ||
              absoluteIndex > best.index ||
              (absoluteIndex == best.index &&
                  character.length > best.character.length)) {
            best = _TriggerMatch(trigger, character, absoluteIndex);
          }
          break;
        }
        searchEnd = localIndex - 1;
      }
    }
  }
  return best;
}

bool _triggerAllowedAt(
  String text,
  int index,
  LdTypeaheadTriggerConstraint constraint,
) {
  if (constraint == LdTypeaheadTriggerConstraint.none) return true;
  if (index == 0) return true;
  return !_isWordCharacter(text[index - 1]);
}

bool _isWordCharacter(String character) {
  final code = character.codeUnitAt(0);
  final isDigit = code >= 0x30 && code <= 0x39;
  final isUnderscore = code == 0x5F;
  final isLetter = character.toLowerCase() != character.toUpperCase();
  return isDigit || isUnderscore || isLetter;
}

_TokenBounds? _findTokenBounds(String text, int caret) {
  if (text.isEmpty) return null;

  if (caret > 0 && _isWhitespace(text[caret - 1])) {
    if (caret == text.length || _isWhitespace(text[caret])) {
      return null;
    }
  }
  if (caret == 0 && _isWhitespace(text[0])) {
    return null;
  }

  // Scan all tokens respecting quoted Values to find the one covering caret.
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
    final end = index;
    if (caret >= start && caret <= end) {
      return _TokenBounds(start, end);
    }
    if (caret < start) {
      return null;
    }
  }
  return null;
}

bool _isWhitespace(String char) => char.trim().isEmpty;

LdTypeaheadQualifier? _qualifierForKey(
  Iterable<LdTypeaheadQualifier> qualifiers,
  String key,
) {
  final lowerKey = key.toLowerCase();
  for (final qualifier in qualifiers) {
    if (qualifier.id.toLowerCase() == lowerKey) return qualifier;
    for (final alias in qualifier.aliases) {
      if (alias.toLowerCase() == lowerKey) return qualifier;
    }
  }
  return null;
}

Set<String> _usedQualifierIds(LdQuery query, LdTypeaheadCompletionContext context) {
  final used = <String>{};
  for (final token in query.tokens) {
    if (token.kind != LdQueryTokenKind.qualifier) continue;
    // The Token being edited is not counted as already used.
    if (token.start == context.start && token.end == context.end) continue;
    final qualifierId = token.qualifierId;
    if (qualifierId != null) {
      used.add(qualifierId.toLowerCase());
    }
  }
  return used;
}

bool _qualifierMatchesPrefix(LdTypeaheadQualifier qualifier, String prefix) {
  if (prefix.isEmpty) return true;
  if (qualifier.id.toLowerCase().startsWith(prefix)) return true;
  for (final alias in qualifier.aliases) {
    if (alias.toLowerCase().startsWith(prefix)) return true;
  }
  return qualifier.displayLabel.toLowerCase().startsWith(prefix);
}

bool _suggestionMatchesFragment(
  LdTypeaheadSuggestion suggestion,
  String formattedValue,
  String fragment,
) {
  if (suggestion.searchableText.toLowerCase().contains(fragment)) return true;
  return formattedValue.toLowerCase().contains(fragment);
}
