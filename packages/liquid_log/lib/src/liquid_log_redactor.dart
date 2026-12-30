/// Converts string values before they reach sinks.
///
/// Implement this to mask or replace sensitive values such as tokens, personal
/// data, or credentials. [LiquidLogEntry.redactedValue] is the canonical
/// replacement for fully suppressed values.
abstract class LiquidLogRedactor {
  /// Allows subclasses to be `const`.
  const LiquidLogRedactor();

  /// Returns the redacted form of [value].
  String redact(String value);
}

/// A [LiquidLogRedactor] that returns values unchanged.
class LiquidLogPassthroughRedactor implements LiquidLogRedactor {
  /// Creates a passthrough redactor.
  const LiquidLogPassthroughRedactor();

  @override
  String redact(String value) => value;
}
