import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';

class _RecordingDelivery implements LiquidLogExportDelivery {
  LiquidLogExportDocument? document;

  @override
  Future<void> deliver(LiquidLogExportDocument document) async {
    this.document = document;
  }
}

class _SecretRedactor extends LiquidLogRedactor {
  const _SecretRedactor();

  @override
  String redact(String value) {
    return value.contains('secret') ? LiquidLogEntry.redactedValue : value;
  }
}

LiquidLogEntry _fullEntry() {
  return LiquidLogEntry(
    timestamp: DateTime.utc(2026, 12, 7, 12, 34, 56, 789),
    level: LiquidLogLevel.error,
    source: 'liquid',
    message: 'Button "save" pressed',
    category: 'interaction',
    action: 'pressed',
    componentType: 'button',
    componentId: 'save',
    route: '/settings',
    value: 'ascending',
    attributes: const {
      'policy': 'committed',
      'count': 2,
      'retryDelay': Duration(seconds: 2),
    },
    error: Exception('boom'),
    stackTrace: StackTrace.fromString('#0 frame-a\n#1 frame-b'),
  );
}

void main() {
  group('JSON export', () {
    test('includes a schema version and every structured field', () {
      final content = LiquidLogExportSerializer.json([_fullEntry()]);

      final decoded = jsonDecode(content) as Map<String, Object?>;
      expect(decoded['schemaVersion'], LiquidLogEntry.schemaVersion);
      expect(LiquidLogEntry.schemaVersion, 1);

      final entries = decoded['entries']! as List<Object?>;
      expect(entries, hasLength(1));

      final entry = entries.single! as Map<String, Object?>;
      expect(entry['schemaVersion'], LiquidLogEntry.schemaVersion);
      expect(entry['timestamp'], '2026-12-07T12:34:56.789Z');
      expect(entry['level'], 'error');
      expect(entry['source'], 'liquid');
      expect(entry['message'], 'Button "save" pressed');
      expect(entry['category'], 'interaction');
      expect(entry['action'], 'pressed');
      expect(entry['componentType'], 'button');
      expect(entry['componentId'], 'save');
      expect(entry['route'], '/settings');
      expect(entry['value'], 'ascending');
      expect(entry['attributes'], {
        'policy': 'committed',
        'count': 2,
        'retryDelay': '0:00:02.000000',
      });
      expect(entry['error'], 'Exception: boom');
      expect(entry['stackTrace'], '#0 frame-a\n#1 frame-b');
    });

    test('is valid JSON with an empty entry list', () {
      final decoded =
          jsonDecode(LiquidLogExportSerializer.json(const [])) as Map;
      expect(decoded['schemaVersion'], 1);
      expect(decoded['entries'], isEmpty);
    });
  });

  group('text export', () {
    test('includes timestamp, level, source, message, route, error and stack',
        () {
      final content = LiquidLogExportSerializer.text([_fullEntry()]);

      expect(content, contains('2026-12-07T12:34:56.789Z'));
      expect(content, contains('ERROR'));
      expect(content, contains('liquid'));
      expect(content, contains('Button "save" pressed'));
      expect(content, contains('route: /settings'));
      expect(content, contains('error: Exception: boom'));
      expect(content, contains('frame-a'));
      expect(content, contains('frame-b'));
    });

    test('omits optional fields that are not present', () {
      final content = LiquidLogExportSerializer.text([
        LiquidLogEntry(
          timestamp: DateTime.utc(2026, 12, 7, 12, 34, 56, 789),
          level: LiquidLogLevel.info,
          source: 'app',
          message: 'Plain entry',
        ),
      ]);

      expect(content, contains('Plain entry'));
      expect(content, isNot(contains('route:')));
      expect(content, isNot(contains('error:')));
      expect(content, isNot(contains('stack trace')));
    });
  });

  group('redaction', () {
    test('redacted values are absent from JSON and text exports', () {
      final log = LiquidLog(redactor: const _SecretRedactor());
      log.logger('app').info(
        'Token received',
        value: 'secret-123',
        attributes: const {'token': 'secret-456', 'count': 1},
      );

      final entries = log.entries;
      expect(entries, hasLength(1));

      final json = LiquidLogExportSerializer.json(entries);
      final text = LiquidLogExportSerializer.text(entries);

      for (final content in [json, text]) {
        expect(content, isNot(contains('secret-123')));
        expect(content, isNot(contains('secret-456')));
        expect(content, contains(LiquidLogEntry.redactedValue));
      }
    });
  });

  group('serializing exporter', () {
    test('delivers the selected format as a named file with a MIME type',
        () async {
      final delivery = _RecordingDelivery();
      final exporter = LiquidLogSerializingExporter(delivery: delivery);

      await exporter.export(
        LiquidLogExportRequest(
          entries: [_fullEntry()],
          format: LiquidLogExportFormat.json,
          suggestedFileName: 'liquid_log.json',
        ),
      );

      expect(delivery.document, isNotNull);
      expect(delivery.document!.fileName, 'liquid_log.json');
      expect(delivery.document!.mimeType, 'application/json');
      expect(delivery.document!.content, contains('"schemaVersion": 1'));

      await exporter.export(
        LiquidLogExportRequest(
          entries: [_fullEntry()],
          format: LiquidLogExportFormat.text,
          suggestedFileName: 'liquid_log.txt',
        ),
      );

      expect(delivery.document!.fileName, 'liquid_log.txt');
      expect(delivery.document!.mimeType, 'text/plain');
      expect(delivery.document!.content, contains('Button "save" pressed'));
    });
  });
}
