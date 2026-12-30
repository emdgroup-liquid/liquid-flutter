import 'dart:convert';

import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

class _Opaque {
  const _Opaque();

  @override
  String toString() => 'opaque-value';
}

void main() {
  group('LiquidLogEntry', () {
    test('exposes the redaction sentinel', () {
      expect(LiquidLogEntry.redactedValue, '[REDACTED]');
    });

    test('defaults attributes to an empty unmodifiable map', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.info,
        source: 'test',
        message: 'hello',
      );

      expect(entry.attributes, isEmpty);
      expect(() => entry.attributes['x'] = 1, throwsUnsupportedError);
    });

    test('copies attributes so later mutations do not leak in', () {
      final source = <String, Object?>{'a': 1};
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.info,
        source: 'test',
        message: 'hello',
        attributes: source,
      );

      source['b'] = 2;

      expect(entry.attributes, {'a': 1});
      expect(() => entry.attributes['c'] = 3, throwsUnsupportedError);
    });

    test('derives errorString from error', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.error,
        source: 'test',
        message: 'failed',
        error: StateError('boom'),
      );

      expect(entry.errorString, 'Bad state: boom');
    });

    test('errorString is null without an error', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.info,
        source: 'test',
        message: 'hello',
      );

      expect(entry.errorString, isNull);
    });

    test('serializes every populated field to JSON', () {
      final timestamp = DateTime.utc(2026, 1, 2, 3, 4, 5);
      final entry = LiquidLogEntry(
        timestamp: timestamp,
        level: LiquidLogLevel.warning,
        source: 'checkout',
        message: 'Select "sort" changed "ascending"',
        category: 'interaction',
        action: 'changed',
        componentType: 'select',
        componentId: 'sort',
        route: '/settings',
        value: 'ascending',
        attributes: {'policy': 'onChange', 'count': 2, 'enabled': true},
        error: StateError('boom'),
        stackTrace: StackTrace.fromString('trace-line'),
      );

      final json = entry.toJson();

      expect(json['schemaVersion'], 1);
      expect(json['timestamp'], '2026-01-02T03:04:05.000Z');
      expect(json['level'], 'warning');
      expect(json['source'], 'checkout');
      expect(json['message'], 'Select "sort" changed "ascending"');
      expect(json['category'], 'interaction');
      expect(json['action'], 'changed');
      expect(json['componentType'], 'select');
      expect(json['componentId'], 'sort');
      expect(json['route'], '/settings');
      expect(json['value'], 'ascending');
      expect(json['attributes'], {
        'policy': 'onChange',
        'count': 2,
        'enabled': true,
      });
      expect(json['error'], 'Bad state: boom');
      expect(json['stackTrace'], 'trace-line');
      expect(jsonEncode(json), isA<String>());
    });

    test('omits null optional fields but keeps required fields', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.info,
        source: 'test',
        message: 'hello',
      );

      final json = entry.toJson();

      expect(json.keys.toSet(), {
        'schemaVersion',
        'timestamp',
        'level',
        'source',
        'message',
        'attributes',
      });
      expect(json.containsKey('value'), isFalse);
      expect(json.containsKey('error'), isFalse);
    });

    test('serializes non-JSON attribute values safely', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.info,
        source: 'test',
        message: 'hello',
        attributes: {
          'time': DateTime.utc(2020, 6, 1),
          'opaque': const _Opaque(),
          'nested': {
            'when': DateTime.utc(2020, 6, 1),
            'list': [1, const _Opaque()],
          },
        },
      );

      final json = entry.toJson();

      expect(json['attributes'], {
        'time': DateTime.utc(2020, 6, 1).toString(),
        'opaque': 'opaque-value',
        'nested': {
          'when': DateTime.utc(2020, 6, 1).toString(),
          'list': [1, 'opaque-value'],
        },
      });
      expect(jsonEncode(json), isA<String>());
    });

    test('round-trips through JSON', () {
      final entry = LiquidLogEntry(
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
        level: LiquidLogLevel.fatal,
        source: 'server',
        message: 'crashed',
        category: 'error',
        action: 'uncaught',
        componentType: 'error',
        componentId: 'handler',
        route: '/api',
        value: '500',
        attributes: {'attempt': 3},
        error: StateError('boom'),
        stackTrace: StackTrace.fromString('trace-line'),
      );

      final restored = LiquidLogEntry.fromJson(entry.toJson());

      expect(restored.timestamp, entry.timestamp);
      expect(restored.level, entry.level);
      expect(restored.source, entry.source);
      expect(restored.message, entry.message);
      expect(restored.category, entry.category);
      expect(restored.action, entry.action);
      expect(restored.componentType, entry.componentType);
      expect(restored.componentId, entry.componentId);
      expect(restored.route, entry.route);
      expect(restored.value, entry.value);
      expect(restored.attributes, entry.attributes);
      expect(restored.errorString, entry.errorString);
      expect(restored.stackTrace.toString(), entry.stackTrace.toString());
    });

    test('fromJson tolerates missing attributes', () {
      final restored = LiquidLogEntry.fromJson({
        'schemaVersion': 1,
        'timestamp': '2026-01-02T03:04:05.000Z',
        'level': 'info',
        'source': 'test',
        'message': 'hello',
      });

      expect(restored.attributes, isEmpty);
      expect(restored.timestamp, DateTime.utc(2026, 1, 2, 3, 4, 5));
    });
  });
}
