/// Parses a raw Query Value into an app-defined typed value.
typedef LdTypeaheadValueParser = Object? Function(String rawValue);

/// Constraint controlling where a [LdQueryTrigger] may activate.
enum LdTypeaheadTriggerConstraint {
  /// The trigger character may appear anywhere in a Token.
  none,

  /// The trigger character only activates at the start of a word, meaning it is
  /// preceded by whitespace, punctuation, the start of the text, or a leading
  /// `-` rather than a letter, digit, or underscore.
  wordStart,
}

/// Pure-Dart data contract for a Typeahead Qualifier used by [LdQuery].
///
/// Widget-bearing presentation definitions such as `LdTypeaheadQualifier`
/// implement this interface so Query parsing can run without Flutter.
abstract interface class LdQueryQualifier {
  /// Canonical Qualifier id used in parsed tokens and serialized Queries.
  String get id;

  /// Additional keys accepted in place of [id], matched case-insensitively.
  List<String> get aliases;

  /// Optional mapper from the raw Value string to an opaque typed Value.
  LdTypeaheadValueParser? get valueParser;
}

/// Pure-Dart data contract for a Typeahead Trigger used by [LdQuery].
///
/// Widget-bearing presentation definitions such as `LdTypeaheadTrigger`
/// implement this interface so Query parsing can run without Flutter.
abstract interface class LdQueryTrigger {
  /// Trigger character sequences that open this Trigger, such as `@` or `/`.
  List<String> get characters;

  /// Optional constraint controlling where the trigger may activate.
  LdTypeaheadTriggerConstraint get constraint;
}
