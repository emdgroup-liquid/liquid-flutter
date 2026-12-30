/// Severity levels supported by the Liquid Log core.
///
/// Levels are ordered from least to most severe. A [LiquidLog] compares entry
/// levels against its minimum level using [severity].
enum LiquidLogLevel {
  /// Fine-grained diagnostic detail, usually only enabled temporarily.
  trace,

  /// Diagnostic detail useful while developing.
  debug,

  /// Normal operational events.
  info,

  /// Unexpected but recoverable conditions.
  warning,

  /// Failed operations that the application handled.
  error,

  /// Unrecoverable failures.
  fatal;

  /// Numeric severity, increasing with importance.
  int get severity => index;

  /// Whether this level is at least as severe as [other].
  bool isAtLeast(LiquidLogLevel other) => severity >= other.severity;

  /// Whether this level is more severe than [other].
  bool operator >(LiquidLogLevel other) => severity > other.severity;

  /// Whether this level is at least as severe as [other].
  bool operator >=(LiquidLogLevel other) => severity >= other.severity;

  /// Whether this level is less severe than [other].
  bool operator <(LiquidLogLevel other) => severity < other.severity;

  /// Whether this level is at most as severe as [other].
  bool operator <=(LiquidLogLevel other) => severity <= other.severity;

  /// Parses a level by its [name], ignoring case and surrounding whitespace.
  ///
  /// Throws an [ArgumentError] when [value] does not name a level.
  static LiquidLogLevel parse(String value) {
    final normalized = value.trim().toLowerCase();
    for (final level in LiquidLogLevel.values) {
      if (level.name == normalized) {
        return level;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown LiquidLogLevel name');
  }
}
