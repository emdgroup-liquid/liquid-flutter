import 'package:material_ui/material_ui.dart';

/// Builds custom row content for a [LdTypeaheadSuggestion].
///
/// Replaces the default leading/title/subtitle/trailing layout. The Suggestion
/// Menu still provides highlighting, tap handling, padding, and accessibility
/// semantics around the returned widget.
typedef LdTypeaheadSuggestionRowBuilder = Widget Function(
  BuildContext context,
  LdTypeaheadSuggestion suggestion,
  bool isHighlighted,
);

/// Loads Suggestions for a typed [fragment] asynchronously.
///
/// The source receives the typed fragment and owns matching: returned
/// Suggestions are shown as-is without local fragment filtering.
typedef LdTypeaheadAsyncSuggestionSource = Future<List<LdTypeaheadSuggestion>>
    Function(String fragment);

/// Loads grouped Suggestions for a typed [fragment] asynchronously.
///
/// Used by Trigger sources. The source receives the typed fragment and owns
/// matching: returned Suggestion Groups are shown as-is without local fragment
/// filtering.
typedef LdTypeaheadAsyncSuggestionGroupSource
    = Future<List<LdTypeaheadSuggestionGroup>> Function(String fragment);

/// One completable item in a Suggestion Menu.
///
/// A Suggestion can present rich content such as [leading] widget (icon or
/// avatar), [title], [subtitle], [trailing] widget (for example a badge), and
/// an optional [rowBuilder] for a fully custom row. [value] carries an opaque
/// Value object for Qualifier Values or an app-defined object for future
/// Triggers.
class LdTypeaheadSuggestion {
  const LdTypeaheadSuggestion({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.value,
    this.filterText,
    this.rowBuilder,
  });

  /// Primary row text and the fallback value text when [value] is null.
  final String title;

  /// Optional secondary row text.
  final String? subtitle;

  /// Optional leading widget, such as an icon or avatar.
  final Widget? leading;

  /// Optional trailing widget, such as a badge.
  final Widget? trailing;

  /// Opaque typed Value object carried by this Suggestion.
  ///
  /// For a Qualifier Value the Qualifier's value formatter turns this object
  /// into the inserted raw Value text, and the Qualifier's value parser turns
  /// the parsed raw Value back into an opaque object on the Token.
  final Object? value;

  /// Optional text used for local filtering and fallback value formatting.
  final String? filterText;

  /// Optional custom row builder.
  final LdTypeaheadSuggestionRowBuilder? rowBuilder;

  /// Text used when filtering this Suggestion locally.
  String get searchableText => [
        title,
        if (subtitle case final subtitle?) subtitle,
        if (filterText case final filterText?) filterText,
      ].join(' ');

  @override
  String toString() => 'LdTypeaheadSuggestion($title, value: $value)';
}

/// A titled cluster of Suggestions in a Suggestion Menu.
///
/// [title] is always rendered as the group header. [hint] is an optional
/// contextual hint header shown with the title.
class LdTypeaheadSuggestionGroup {
  const LdTypeaheadSuggestionGroup({
    required this.title,
    this.hint,
    this.suggestions = const [],
  });

  /// Group title, for example `Qualifiers`, `People`, or the Qualifier label.
  final String title;

  /// Optional hint header displayed beneath the title.
  final String? hint;

  /// Suggestions belonging to this group, in display order.
  final List<LdTypeaheadSuggestion> suggestions;

  @override
  String toString() =>
      'LdTypeaheadSuggestionGroup($title, hint: $hint, suggestions: ${suggestions.length})';
}
