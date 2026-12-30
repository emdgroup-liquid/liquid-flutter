import 'package:material_ui/material_ui.dart';

import 'suggestion.dart';

/// Parses a raw Query Value into an app-defined typed value.
typedef LdTypeaheadValueParser = Object? Function(String rawValue);

/// Formats an opaque typed Value object into its raw Query Value text.
typedef LdTypeaheadValueFormatter = String Function(Object? value);

/// Declarative definition of a Typeahead Qualifier.
///
/// The Query grammar recognizes `key:value` tokens whose key matches a
/// Qualifier [id] or one of its [aliases], case-insensitively. Matching
/// Qualifiers normalize their key to lowercase in the parsed Query.
///
/// A Qualifier also describes how it is suggested and presented: optional
/// [label], [description], and [icon], a static [valueSuggestions] source,
/// [valueParser] / [valueFormatter] for opaque Value objects, and whether the
/// Qualifier may be repeated in the same Query ([multiple], true by default).
class LdTypeaheadQualifier {
  const LdTypeaheadQualifier({
    required this.id,
    this.aliases = const [],
    this.label,
    this.description,
    this.icon,
    this.hint,
    this.valueSuggestions = const [],
    this.asyncValueSuggestions,
    this.valueParser,
    this.valueFormatter,
    this.multiple = true,
  });

  /// Canonical Qualifier id used in parsed tokens and serialized Queries.
  final String id;

  /// Additional keys accepted in place of [id], matched case-insensitively.
  final List<String> aliases;

  /// Human-readable Qualifier label. Falls back to [id] when omitted.
  final String? label;

  /// Optional subtitle for the Qualifier's Suggestion row.
  final String? description;

  /// Optional leading widget (icon) for the Qualifier's Suggestion row.
  final Widget? icon;

  /// Optional hint header for the Qualifier's Values Suggestion Group.
  final String? hint;

  /// Static Value Suggestions filtered locally by the typed Value fragment.
  final List<LdTypeaheadSuggestion> valueSuggestions;

  /// Async Value Suggestions source that receives the typed Value fragment.
  ///
  /// The source owns matching: returned Suggestions are shown as-is. When
  /// provided this takes precedence over [valueSuggestions]. Requests are
  /// debounced (~200 ms), stale requests are ignored, the previous list stays
  /// visible while revalidating, and failures show an inline error with retry.
  final LdTypeaheadAsyncSuggestionSource? asyncValueSuggestions;

  /// Optional mapper from the raw Value string to an opaque typed Value.
  final LdTypeaheadValueParser? valueParser;

  /// Optional formatter from an opaque Value object to raw Value text.
  ///
  /// Used when accepting a Value Suggestion and to filter by its inserted
  /// value. Falls back to [LdTypeaheadSuggestion.value]'s `toString()` and
  /// then the Suggestion [LdTypeaheadSuggestion.title].
  final LdTypeaheadValueFormatter? valueFormatter;

  /// Whether this Qualifier may appear more than once in a Query.
  ///
  /// Defaults to true. When false, fresh-token completion hides the Qualifier
  /// after it is already present and value completion is suppressed for a
  /// repeated occurrence.
  final bool multiple;

  /// Display title for this Qualifier's Suggestion row.
  String get displayLabel => label ?? id;

  /// Formats [suggestion] into the raw Value text inserted into the Query.
  String formatSuggestionValue(LdTypeaheadSuggestion suggestion) {
    final formatter = valueFormatter;
    if (formatter != null) return formatter(suggestion.value);
    if (suggestion.value != null) return suggestion.value.toString();
    return suggestion.filterText ?? suggestion.title;
  }
}
