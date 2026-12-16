import 'dart:developer' as developer;

import 'liquid_log_entry.dart';
import 'liquid_log_level.dart';
import 'liquid_log_sink.dart';

/// A sink that writes entries through `dart:developer`.
///
/// This uses the platform logging channel directly, without Flutter or any
/// third-party logger types. Entries below [minLevel] are ignored.
class LiquidLogConsoleSink implements LiquidLogSink {
  /// Creates a console sink.
  const LiquidLogConsoleSink({this.minLevel = LiquidLogLevel.debug});

  /// The minimum level written to the platform log.
  final LiquidLogLevel minLevel;

  @override
  void add(LiquidLogEntry entry) {
    if (entry.level < minLevel) {
      return;
    }

    developer.log(
      _format(entry),
      name: entry.source,
      level: _developerLevel(entry.level),
      error: entry.error,
      stackTrace: entry.stackTrace,
    );
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}

String _format(LiquidLogEntry entry) {
  final buffer = StringBuffer('[${entry.level.name}] ${entry.message}');
  final identity = [
    if (entry.componentType != null) entry.componentType!,
    if (entry.componentId != null) '"${entry.componentId}"',
  ];
  if (identity.isNotEmpty) {
    buffer.write(' (${identity.join(' ')})');
  }
  if (entry.route != null) {
    buffer.write(' route=${entry.route}');
  }
  return buffer.toString();
}

int _developerLevel(LiquidLogLevel level) {
  return switch (level) {
    LiquidLogLevel.trace => 300,
    LiquidLogLevel.debug => 500,
    LiquidLogLevel.info => 800,
    LiquidLogLevel.warning => 900,
    LiquidLogLevel.error => 1000,
    LiquidLogLevel.fatal => 1200,
  };
}
