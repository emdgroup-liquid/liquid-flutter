/// Parses a raw Query Value into an app-defined typed value.
typedef LdTypeaheadValueParser = Object? Function(String rawValue);

/// Declarative definition of a Typeahead Qualifier.
///
/// The Query grammar recognizes `key:value` tokens whose key matches a
/// Qualifier [id] or one of its [aliases], case-insensitively. Matching
/// Qualifiers normalize their key to lowercase in the parsed Query.
///
/// This type currently carries the fields needed by the Query parser and
/// editing controller. Presentation and completion metadata are layered on by
/// the Typeahead component.
class LdTypeaheadQualifier {
  const LdTypeaheadQualifier({
    required this.id,
    this.aliases = const [],
    this.valueParser,
  });

  /// Canonical Qualifier id used in parsed tokens and serialized Queries.
  final String id;

  /// Additional keys accepted in place of [id], matched case-insensitively.
  final List<String> aliases;

  /// Optional mapper from the raw Value string to an opaque typed Value.
  final LdTypeaheadValueParser? valueParser;
}
