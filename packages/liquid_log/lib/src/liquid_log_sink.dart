import 'liquid_log_entry.dart';

/// A destination for accepted [LiquidLogEntry] values.
///
/// Sinks receive every entry that passes the minimum-level filter. Failures
/// thrown by a sink are isolated by [LiquidLog]; they never escape `record`,
/// [flush], or [close].
abstract interface class LiquidLogSink {
  /// Adds an entry to the sink.
  void add(LiquidLogEntry entry);

  /// Flushes buffered work. The default implementation does nothing.
  Future<void> flush() async {}

  /// Releases resources held by the sink. The default implementation does
  /// nothing.
  Future<void> close() async {}
}
