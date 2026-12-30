import 'dart:async';

import 'liquid_log_entry.dart';
import 'liquid_log_interaction.dart';
import 'liquid_log_level.dart';
import 'liquid_log_redactor.dart';
import 'liquid_log_sink.dart';

/// A named source that creates [LiquidLogEntry] values for a [LiquidLog].
///
/// Obtain instances through [LiquidLog.logger]. Every helper applies the log's
/// minimum-level filter and returns the recorded entry, or `null` when the
/// entry was filtered out or the log is closed.
class LiquidLogger {
  LiquidLogger._(this._log, this.source);

  final LiquidLog _log;

  /// The source identity attached to every entry from this logger.
  final String source;

  /// Records a [LiquidLogLevel.trace] entry.
  LiquidLogEntry? trace(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.trace,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.debug] entry.
  LiquidLogEntry? debug(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.debug,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records an [LiquidLogLevel.info] entry.
  LiquidLogEntry? info(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.info,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.warning] entry.
  LiquidLogEntry? warning(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.warning,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records an [LiquidLogLevel.error] entry.
  LiquidLogEntry? error(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.error,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.fatal] entry.
  LiquidLogEntry? fatal(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _record(
      LiquidLogLevel.fatal,
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  LiquidLogEntry? _record(
    LiquidLogLevel level,
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    return _log.record(
      LiquidLogEntry(
        timestamp: DateTime.now(),
        level: level,
        source: source,
        message: message,
        category: category,
        action: action,
        componentType: componentType,
        componentId: componentId,
        route: route,
        value: value,
        attributes: attributes ?? const {},
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }

  /// Records [interaction] with a generated stable English message.
  ///
  /// [error] and [stackTrace] attach failure context to outcome interactions
  /// such as a failed submit action.
  ///
  /// Returns `null` when the interaction has no [LiquidLogInteraction.componentId]
  /// (empty identities count as absent), when its level is below the log's
  /// minimum level, or when the log is closed.
  LiquidLogEntry? interaction(
    LiquidLogInteraction interaction, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    final componentId = interaction.componentId;
    if (componentId == null || componentId.isEmpty) {
      return null;
    }

    final redactor = _log.redactor;
    final effective = redactor == null
        ? interaction
        : _redactedInteraction(interaction, redactor);

    return _log._acceptEntry(
      LiquidLogEntry(
        timestamp: DateTime.now(),
        level: effective.level,
        source: source,
        message: effective.resolvedMessage,
        category: effective.category,
        action: effective.action,
        componentType: effective.componentType,
        componentId: componentId,
        route: effective.route,
        value: effective.value,
        attributes: effective.attributes,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }

  LiquidLogInteraction _redactedInteraction(
    LiquidLogInteraction interaction,
    LiquidLogRedactor redactor,
  ) {
    final value = interaction.value;
    return LiquidLogInteraction(
      action: interaction.action,
      componentType: interaction.componentType,
      componentId: interaction.componentId,
      route: interaction.route,
      value: value == null ? null : _log._redact(redactor, value),
      attributes: {
        for (final attribute in interaction.attributes.entries)
          attribute.key: _log._redactAttributeValue(redactor, attribute.value),
      },
      level: interaction.level,
      category: interaction.category,
      message: _log._redact(redactor, interaction.resolvedMessage),
    );
  }
}

/// The in-process Liquid Log core.
///
/// A log owns a bounded history, a broadcast entry stream, level filtering, and
/// sink fan-out. It has no Flutter dependency and can be used from CLI, server,
/// and other plain Dart programs.
class LiquidLog {
  /// Creates a log.
  ///
  /// [capacity] bounds the in-memory history; values below `1` are treated as
  /// `1`. Entries below [minLevel] are dropped. [sinks] receive every accepted
  /// entry, and [redactor] rewrites the message, `value`, and attribute values
  /// before entries are stored or emitted.
  LiquidLog({
    int capacity = 1000,
    this.minLevel = LiquidLogLevel.debug,
    Iterable<LiquidLogSink> sinks = const [],
    this.redactor,
  }) : capacity = capacity < 1 ? 1 : capacity,
       _sinks = List.of(sinks);

  final StreamController<LiquidLogEntry> _controller =
      StreamController<LiquidLogEntry>.broadcast();
  final List<LiquidLogEntry> _entries = [];
  final List<LiquidLogSink> _sinks;

  /// The maximum number of entries retained in memory.
  final int capacity;

  /// The minimum level accepted by [record].
  LiquidLogLevel minLevel;

  /// The redactor applied to messages, `value`, and attributes, if any.
  ///
  /// String values are redacted directly. Other attribute values are stringified
  /// and redacted; the original typed value is kept when redaction does not
  /// change its text, otherwise the redacted string is stored. The
  /// [LiquidLogEntry.redactedValue] sentinel is never redacted again.
  LiquidLogRedactor? redactor;

  bool _closed = false;

  /// An unmodifiable snapshot of retained entries, oldest first.
  List<LiquidLogEntry> get entries =>
      List<LiquidLogEntry>.unmodifiable(_entries);

  /// A broadcast stream of accepted entries.
  ///
  /// The stream does not replay earlier entries and is closed by [close].
  Stream<LiquidLogEntry> get stream => _controller.stream;

  /// Creates a logger that attaches [source] to its entries.
  LiquidLogger logger(String source) => LiquidLogger._(this, source);

  /// Records [entry].
  ///
  /// Returns the stored entry, or `null` when [entry] is below [minLevel] or
  /// the log has been closed. Accepted entries are retained (evicting the
  /// oldest when [capacity] is exceeded), emitted on [stream], and added to
  /// every sink. Sink failures are isolated.
  LiquidLogEntry? record(LiquidLogEntry entry) {
    if (!_accepts(entry.level)) {
      return null;
    }
    return _accept(_redactEntry(entry));
  }

  LiquidLogEntry? _acceptEntry(LiquidLogEntry entry) {
    if (!_accepts(entry.level)) {
      return null;
    }
    return _accept(entry);
  }

  bool _accepts(LiquidLogLevel level) => !_closed && level >= minLevel;

  LiquidLogEntry _accept(LiquidLogEntry accepted) {
    _entries.add(accepted);
    if (_entries.length > capacity) {
      _entries.removeRange(0, _entries.length - capacity);
    }
    _controller.add(accepted);

    for (final sink in List<LiquidLogSink>.of(_sinks)) {
      try {
        sink.add(accepted);
      } on Object {
        // A failing sink must not break the logging path or other sinks.
      }
    }

    return accepted;
  }

  /// Removes all retained entries. Sinks and the stream are unaffected.
  void clear() => _entries.clear();

  /// Adds [sink] to the fan-out list. No-op after [close].
  void addSink(LiquidLogSink sink) {
    if (!_closed) {
      _sinks.add(sink);
    }
  }

  /// Removes [sink] from the fan-out list.
  void removeSink(LiquidLogSink sink) => _sinks.remove(sink);

  /// Flushes every sink, isolating failures.
  Future<void> flush() async {
    for (final sink in List<LiquidLogSink>.of(_sinks)) {
      try {
        await sink.flush();
      } on Object {
        // Keep flushing the remaining sinks.
      }
    }
  }

  /// Closes every sink and the stream. Further records are dropped.
  ///
  /// Each sink is closed even when a previous sink throws. Closing twice is a
  /// no-op.
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;

    final sinks = List<LiquidLogSink>.of(_sinks);
    _sinks.clear();

    await _controller.close();

    for (final sink in sinks) {
      try {
        await sink.close();
      } on Object {
        // Keep closing the remaining sinks.
      }
    }
  }

  LiquidLogEntry _redactEntry(LiquidLogEntry entry) {
    final redactor = this.redactor;
    if (redactor == null) {
      return entry;
    }

    final value = entry.value;
    return LiquidLogEntry(
      timestamp: entry.timestamp,
      level: entry.level,
      source: entry.source,
      message: _redact(redactor, entry.message),
      category: entry.category,
      action: entry.action,
      componentType: entry.componentType,
      componentId: entry.componentId,
      route: entry.route,
      value: value == null ? null : _redact(redactor, value),
      attributes: {
        for (final attribute in entry.attributes.entries)
          attribute.key: _redactAttributeValue(redactor, attribute.value),
      },
      error: entry.error,
      stackTrace: entry.stackTrace,
    );
  }

  Object? _redactAttributeValue(LiquidLogRedactor redactor, Object? value) {
    if (value is String) {
      return _redact(redactor, value);
    }
    if (value == null) {
      return null;
    }
    final text = value.toString();
    final redacted = _redact(redactor, text);
    return redacted == text ? value : redacted;
  }

  String _redact(LiquidLogRedactor redactor, String value) {
    return value == LiquidLogEntry.redactedValue
        ? value
        : redactor.redact(value);
  }
}
