import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

LiquidLogEntry _entry(
  String message, {
  LiquidLogLevel level = LiquidLogLevel.info,
}) {
  return LiquidLogEntry(
    timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
    level: level,
    source: 'manual',
    message: message,
  );
}

Future<void> _flushEvents() => Future<void>.delayed(Duration.zero);

void main() {
  group('LiquidLog levels', () {
    test('defaults to debug minimum and filters lower levels', () {
      final log = LiquidLog();
      final logger = log.logger('test');

      expect(log.minLevel, LiquidLogLevel.debug);
      expect(logger.trace('ignored'), isNull);
      expect(logger.debug('kept'), isNotNull);
      expect(log.entries.single.message, 'kept');
    });

    test('honours a custom minimum level', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.warning);
      final logger = log.logger('test');

      expect(logger.info('ignored'), isNull);
      expect(logger.warning('kept'), isNotNull);
      expect(log.entries.single.level, LiquidLogLevel.warning);
    });

    test('allows the minimum level to change at runtime', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.error);
      final logger = log.logger('test');

      expect(logger.warning('ignored'), isNull);

      log.minLevel = LiquidLogLevel.warning;
      expect(logger.warning('kept'), isNotNull);
      expect(log.entries.single.message, 'kept');
    });

    test(
      'record returns null below the minimum level without storing',
      () async {
        final log = LiquidLog(minLevel: LiquidLogLevel.warning);
        final received = <LiquidLogEntry>[];
        final subscription = log.stream.listen(received.add);

        expect(
          log.record(_entry('ignored', level: LiquidLogLevel.debug)),
          isNull,
        );
        await _flushEvents();

        expect(log.entries, isEmpty);
        expect(received, isEmpty);

        await subscription.cancel();
        await log.close();
      },
    );

    test('supports all six levels on named loggers', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.trace);
      final logger = log.logger('worker');

      final entries = <LiquidLogEntry?>[
        logger.trace('trace'),
        logger.debug('debug'),
        logger.info('info'),
        logger.warning('warning'),
        logger.error('error'),
        logger.fatal('fatal'),
      ];

      expect(entries.map((entry) => entry!.level), LiquidLogLevel.values);
      expect(entries.map((entry) => entry!.source).toSet(), {'worker'});
      expect(log.entries.map((entry) => entry.message), [
        'trace',
        'debug',
        'info',
        'warning',
        'error',
        'fatal',
      ]);
    });

    test('forwards structured fields from logger helpers', () {
      final log = LiquidLog();
      final attributes = <String, Object?>{'policy': 'onChange'};
      final error = StateError('boom');
      final stackTrace = StackTrace.fromString('trace-line');

      final entry = log
          .logger('ui')
          .info(
            'Select "sort" changed "ascending"',
            category: 'interaction',
            action: 'changed',
            componentType: 'select',
            componentId: 'sort',
            route: '/settings',
            value: 'ascending',
            attributes: attributes,
            error: error,
            stackTrace: stackTrace,
          );

      expect(entry, isNotNull);
      expect(entry!.source, 'ui');
      expect(entry.level, LiquidLogLevel.info);
      expect(entry.message, 'Select "sort" changed "ascending"');
      expect(entry.category, 'interaction');
      expect(entry.action, 'changed');
      expect(entry.componentType, 'select');
      expect(entry.componentId, 'sort');
      expect(entry.route, '/settings');
      expect(entry.value, 'ascending');
      expect(entry.attributes, {'policy': 'onChange'});
      expect(entry.error, same(error));
      expect(entry.stackTrace, same(stackTrace));
      expect(entry.attributes, isNot(same(attributes)));
    });
  });

  group('LiquidLog sources', () {
    test('keeps source identity per logger', () {
      final log = LiquidLog();
      final api = log.logger('api');
      final db = log.logger('db');

      api.info('request');
      db.info('query');

      expect(log.entries.map((entry) => entry.source), ['api', 'db']);
      expect(api.source, 'api');
      expect(db.source, 'db');
    });
  });

  group('LiquidLog capacity', () {
    test('defaults to 1000 entries', () {
      expect(LiquidLog().capacity, 1000);
    });

    test('reports a configured capacity', () {
      expect(LiquidLog(capacity: 3).capacity, 3);
    });

    test('evicts the oldest entries beyond capacity', () {
      final log = LiquidLog(capacity: 3);
      final logger = log.logger('test');

      for (var index = 0; index < 5; index++) {
        logger.info('entry $index');
      }

      expect(log.entries.map((entry) => entry.message), [
        'entry 2',
        'entry 3',
        'entry 4',
      ]);
      expect(log.entries, hasLength(3));
    });

    test('treats a zero capacity as one', () {
      final log = LiquidLog(capacity: 0);
      final logger = log.logger('test');

      logger.info('first');
      logger.info('second');

      expect(log.capacity, 1);
      expect(log.entries.map((entry) => entry.message), ['second']);
    });

    test('treats a negative capacity as one', () {
      final log = LiquidLog(capacity: -4);
      final logger = log.logger('test');

      logger.info('first');
      logger.info('second');

      expect(log.capacity, 1);
      expect(log.entries.map((entry) => entry.message), ['second']);
    });

    test('exposes an unmodifiable snapshot unaffected by later entries', () {
      final log = LiquidLog(capacity: 5);
      final logger = log.logger('test');

      logger.info('first');
      final snapshot = log.entries;
      logger.info('second');

      expect(snapshot.map((entry) => entry.message), ['first']);
      expect(() => snapshot.add(_entry('nope')), throwsUnsupportedError);
      expect(log.entries.map((entry) => entry.message), ['first', 'second']);
    });

    test('clear removes all entries without affecting the log', () {
      final log = LiquidLog();
      final logger = log.logger('test');
      logger.info('first');

      log.clear();

      expect(log.entries, isEmpty);
      expect(logger.info('second'), isNotNull);
      expect(log.entries.single.message, 'second');
    });
  });

  group('LiquidLog stream', () {
    test('emits accepted entries to every listener', () async {
      final log = LiquidLog();
      final first = <String>[];
      final second = <String>[];
      final firstSubscription = log.stream.listen(
        (entry) => first.add(entry.message),
      );
      final secondSubscription = log.stream.listen(
        (entry) => second.add(entry.message),
      );

      log.logger('test').info('heard');
      await _flushEvents();

      expect(first, ['heard']);
      expect(second, ['heard']);

      await firstSubscription.cancel();
      await secondSubscription.cancel();
      await log.close();
    });

    test('does not replay earlier entries to late listeners', () async {
      final log = LiquidLog();
      log.logger('test').info('before');

      final received = <String>[];
      final subscription = log.stream.listen(
        (entry) => received.add(entry.message),
      );
      log.logger('test').info('after');
      await _flushEvents();

      expect(received, ['after']);

      await subscription.cancel();
      await log.close();
    });
  });

  group('LiquidLog close', () {
    test('closes the stream and drops later records', () async {
      final log = LiquidLog();
      final logger = log.logger('test');
      logger.info('before');

      final drained = log.stream.drain<void>();
      await log.close();
      await drained;

      expect(logger.info('after'), isNull);
      expect(log.entries.map((entry) => entry.message), ['before']);
    });

    test('is idempotent', () async {
      final log = LiquidLog();

      await log.close();
      await log.close();

      expect(log.record(_entry('after')), isNull);
    });
  });
}
