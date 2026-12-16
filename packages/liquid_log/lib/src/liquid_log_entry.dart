import 'dart:convert';

import 'package:meta/meta.dart';

import 'liquid_log_level.dart';

/// An immutable, structured log record.
///
/// Entries are created by [LiquidLogger] helpers or directly through
/// `LiquidLog.record`. [attributes] is an unmodifiable view of the supplied
/// map, and [toJson] produces a JSON-safe representation with
/// [schemaVersion] `1`.
@immutable
class LiquidLogEntry {
  /// Creates a log entry with an unmodifiable copy of [attributes].
  LiquidLogEntry({
    required this.timestamp,
    required this.level,
    required this.source,
    required this.message,
    this.category,
    this.action,
    this.componentType,
    this.componentId,
    this.route,
    this.value,
    Map<String, Object?> attributes = const {},
    this.error,
    this.stackTrace,
  }) : attributes = Map.unmodifiable(attributes);

  /// The JSON schema version emitted by [toJson].
  static const int schemaVersion = 1;

  /// The single sentinel used when a value has been redacted.
  static const String redactedValue = '[REDACTED]';

  /// When the entry was created.
  final DateTime timestamp;

  /// The severity of the entry.
  final LiquidLogLevel level;

  /// The logger source, usually a subsystem or type name.
  final String source;

  /// The human-readable message.
  final String message;

  /// Optional event category, such as `interaction`, `navigation`, or `error`.
  final String? category;

  /// Optional action, such as `pressed`, `changed`, or `selected`.
  final String? action;

  /// Optional component type, such as `button` or `select`.
  final String? componentType;

  /// Optional stable component identity.
  final String? componentId;

  /// Optional route associated with the entry.
  final String? route;

  /// Optional string value associated with the entry.
  final String? value;

  /// Structured extras, exposed as an immutable map.
  final Map<String, Object?> attributes;

  /// The original error object, retained only for in-process use.
  final Object? error;

  /// The original stack trace, retained only for in-process use.
  final StackTrace? stackTrace;

  /// [error] rendered as a string, or `null` when there is no error.
  String? get errorString => error?.toString();

  /// Serializes the entry to a JSON-safe map.
  ///
  /// `schemaVersion`, `timestamp` (ISO-8601 UTC), `level`, `source`, `message`,
  /// and `attributes` are always present. Other optional fields are omitted
  /// when `null`. Non-JSON attribute values are converted recursively; leaves
  /// that cannot be encoded fall back to `toString()`.
  Map<String, Object?> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'level': level.name,
      'source': source,
      'message': message,
      if (category != null) 'category': category,
      if (action != null) 'action': action,
      if (componentType != null) 'componentType': componentType,
      if (componentId != null) 'componentId': componentId,
      if (route != null) 'route': route,
      if (value != null) 'value': value,
      'attributes': {
        for (final entry in attributes.entries)
          entry.key: _jsonSafe(entry.value),
      },
      if (error != null) 'error': errorString,
      if (stackTrace != null) 'stackTrace': stackTrace.toString(),
    };
  }

  /// Restores an entry from a map produced by [toJson].
  factory LiquidLogEntry.fromJson(Map<String, Object?> json) {
    final rawAttributes = json['attributes'];
    final attributes = rawAttributes is Map
        ? <String, Object?>{
            for (final entry in rawAttributes.entries)
              entry.key.toString(): entry.value,
          }
        : <String, Object?>{};
    final rawStackTrace = json['stackTrace'];

    return LiquidLogEntry(
      timestamp: DateTime.parse(json['timestamp']! as String),
      level: LiquidLogLevel.parse(json['level']! as String),
      source: json['source']! as String,
      message: json['message']! as String,
      category: json['category'] as String?,
      action: json['action'] as String?,
      componentType: json['componentType'] as String?,
      componentId: json['componentId'] as String?,
      route: json['route'] as String?,
      value: json['value'] as String?,
      attributes: attributes,
      error: json['error'],
      stackTrace: rawStackTrace == null
          ? null
          : StackTrace.fromString(rawStackTrace as String),
    );
  }
}

Object? _jsonSafe(Object? value) {
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  if (value is List) {
    return [for (final item in value) _jsonSafe(item)];
  }
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): _jsonSafe(entry.value),
    };
  }
  try {
    jsonEncode(value);
    return value;
  } on Object {
    return value.toString();
  }
}
