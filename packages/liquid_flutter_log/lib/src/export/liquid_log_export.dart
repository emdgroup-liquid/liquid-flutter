import 'dart:convert';

import 'package:liquid_log/liquid_log.dart';

/// The serialization format of a log export.
enum LiquidLogExportFormat {
  /// Machine-readable JSON with every structured entry field.
  json,

  /// Human-readable plain text.
  text;

  /// The file extension used for this format.
  String get fileExtension => switch (this) {
        LiquidLogExportFormat.json => 'json',
        LiquidLogExportFormat.text => 'txt',
      };

  /// The MIME type used when sharing or downloading this format.
  String get mimeType => switch (this) {
        LiquidLogExportFormat.json => 'application/json',
        LiquidLogExportFormat.text => 'text/plain',
      };
}

/// A request to export a specific set of log entries.
///
/// The console builds requests from the entries that are currently visible, so
/// [entries] is never the entire buffer when filters or a search are active.
class LiquidLogExportRequest {
  /// Creates an export request.
  const LiquidLogExportRequest({
    required this.entries,
    required this.format,
    required this.suggestedFileName,
  });

  /// The entries to export, oldest first.
  final List<LiquidLogEntry> entries;

  /// The format to serialize [entries] to.
  final LiquidLogExportFormat format;

  /// The file name suggested to the platform share sheet or browser download.
  final String suggestedFileName;
}

/// Platform-specific delivery of serialized log content.
///
/// Native platforms share a file through the platform share sheet; the web
/// downloads a file. Implementations are created by `createLiquidLogExporter`
/// (exported by the package) and are injectable for tests.
abstract interface class LiquidLogExporter {
  /// Delivers [request] to the user.
  Future<void> export(LiquidLogExportRequest request);
}

/// Serialized export content ready for platform delivery.
class LiquidLogExportDocument {
  /// Creates a serialized export document.
  const LiquidLogExportDocument({
    required this.fileName,
    required this.content,
    required this.mimeType,
  });

  /// The file name to suggest to the platform.
  final String fileName;

  /// The serialized file content.
  final String content;

  /// The MIME type of [content].
  final String mimeType;
}

/// A delivery seam for [LiquidLogSerializingExporter].
///
/// Tests can supply a fake delivery to assert the exact serialized document
/// without touching a share sheet or the browser.
abstract interface class LiquidLogExportDelivery {
  /// Delivers [document] to the user.
  Future<void> deliver(LiquidLogExportDocument document);
}

/// Serializes log entries to JSON or plain text.
abstract final class LiquidLogExportSerializer {
  /// Serializes [entries] as a JSON document.
  ///
  /// The top-level object contains the current [LiquidLogEntry.schemaVersion]
  /// and an `entries` array. Every entry is produced by
  /// [LiquidLogEntry.toJson], so all structured fields are retained and
  /// non-JSON attribute values fall back to their string form.
  static String json(List<LiquidLogEntry> entries) {
    return const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': LiquidLogEntry.schemaVersion,
      'entries': [for (final entry in entries) entry.toJson()],
    });
  }

  /// Serializes [entries] as human-readable plain text.
  ///
  /// Each entry includes its timestamp, level, source, and message. Route,
  /// value, error, and stack trace are added when present.
  static String text(List<LiquidLogEntry> entries) {
    final lines = <String>[];
    for (final entry in entries) {
      lines.add(
        '${entry.timestamp.toUtc().toIso8601String()} '
        '[${entry.level.name.toUpperCase()}] '
        '${entry.source}: ${entry.message}',
      );
      final route = entry.route;
      if (route != null) {
        lines.add('  route: $route');
      }
      final value = entry.value;
      if (value != null) {
        lines.add('  value: $value');
      }
      final error = entry.errorString;
      if (error != null) {
        lines.add('  error: $error');
      }
      final stackTrace = entry.stackTrace;
      if (stackTrace != null) {
        lines.add('  stack trace:');
        for (final frame in stackTrace.toString().trimRight().split('\n')) {
          lines.add('    $frame');
        }
      }
    }
    return lines.isEmpty ? '' : '${lines.join('\n')}\n';
  }

  /// Serializes [request] with its selected format.
  static String serialize(LiquidLogExportRequest request) {
    return switch (request.format) {
      LiquidLogExportFormat.json => json(request.entries),
      LiquidLogExportFormat.text => text(request.entries),
    };
  }

  /// Builds the serialized document for [request].
  static LiquidLogExportDocument createDocument(
    LiquidLogExportRequest request,
  ) {
    return LiquidLogExportDocument(
      fileName: request.suggestedFileName,
      content: serialize(request),
      mimeType: request.format.mimeType,
    );
  }
}

/// An exporter that serializes a request and hands it to a [delivery].
///
/// The default platform exporters use this class with a native share or browser
/// download delivery. Tests inject a fake [LiquidLogExportDelivery].
class LiquidLogSerializingExporter implements LiquidLogExporter {
  /// Creates an exporter that delegates delivery to [delivery].
  const LiquidLogSerializingExporter({required this.delivery});

  /// The platform-specific delivery mechanism.
  final LiquidLogExportDelivery delivery;

  @override
  Future<void> export(LiquidLogExportRequest request) {
    return delivery.deliver(LiquidLogExportSerializer.createDocument(request));
  }
}
