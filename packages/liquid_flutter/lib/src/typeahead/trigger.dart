import 'suggestion.dart';

/// Constraint controlling where a [LdTypeaheadTrigger] may activate.
enum LdTypeaheadTriggerConstraint {
  /// The trigger character may appear anywhere in a Token.
  none,

  /// The trigger character only activates at the start of a word, meaning it is
  /// preceded by whitespace, punctuation, the start of the text, or a leading
  /// `-` rather than a letter, digit, or underscore.
  wordStart,
}

/// Formats the text inserted when accepting a Trigger [LdTypeaheadSuggestion].
///
/// The returned text is inserted in place of the Trigger session and the
/// engine appends a trailing space when one is not already present. The
/// formatter may include the trigger character, for example `@sam`.
typedef LdTypeaheadTriggerFormatter = String Function(
  LdTypeaheadSuggestion suggestion,
);

/// Declarative definition of an inline Typeahead Trigger.
///
/// A Trigger activates when one of its [characters] is typed in the editable
/// Query and opens a Suggestion Menu session from the trigger start to the
/// caret. The matched [characters] can be single characters such as `@`, `/`,
/// or `#`, or multi-character sequences. [constraint] optionally restricts
/// activation, for example to the start of a word.
///
/// Suggestions are grouped into titled [LdTypeaheadSuggestionGroup]s from
/// either [suggestionGroups], which are filtered locally by the typed
/// fragment, or [asyncSuggestionGroups], which receives the typed fragment
/// and owns matching. [formatter] turns the accepted Suggestion into the
/// inserted text.
class LdTypeaheadTrigger {
  const LdTypeaheadTrigger({
    required this.characters,
    this.constraint = LdTypeaheadTriggerConstraint.none,
    this.suggestionGroups = const [],
    this.asyncSuggestionGroups,
    this.formatter,
  });

  /// Trigger character sequences that open this Trigger, such as `@` or `/`.
  final List<String> characters;

  /// Optional constraint controlling where the trigger may activate.
  final LdTypeaheadTriggerConstraint constraint;

  /// Static Suggestion Groups filtered locally by the typed fragment.
  final List<LdTypeaheadSuggestionGroup> suggestionGroups;

  /// Async Suggestion Group source that receives the typed fragment.
  ///
  /// The source owns matching: returned Suggestion Groups are shown as-is.
  /// When provided this takes precedence over [suggestionGroups]. Requests use
  /// the shared async pipeline: debounce (~200 ms), stale cancellation,
  /// stale-while-revalidate, loading indicator, and inline error with retry.
  final LdTypeaheadAsyncSuggestionGroupSource? asyncSuggestionGroups;

  /// Optional formatter for the inserted text of an accepted Suggestion.
  ///
  /// Falls back to the matched [character] followed by the Suggestion's string
  /// [LdTypeaheadSuggestion.value], [LdTypeaheadSuggestion.filterText], or
  /// [LdTypeaheadSuggestion.title].
  final LdTypeaheadTriggerFormatter? formatter;

  /// Formats [suggestion] for insertion after [character] matched this Trigger.
  String formatSuggestion(
    LdTypeaheadSuggestion suggestion,
    String character,
  ) {
    final customFormatter = formatter;
    if (customFormatter != null) return customFormatter(suggestion);
    final value = suggestion.value;
    final raw = switch (value) {
      final String value when value.isNotEmpty => value,
      _ => suggestion.filterText ?? suggestion.title,
    };
    return '$character$raw';
  }
}
