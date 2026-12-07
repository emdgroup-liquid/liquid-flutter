import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

LiquidLogEntry _entry({
  LiquidLogLevel level = LiquidLogLevel.info,
  Object? error,
}) {
  return LiquidLogEntry(
    timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
    level: level,
    source: 'console',
    message: 'hello console',
    error: error,
    stackTrace: error == null ? null : StackTrace.fromString('trace-line'),
  );
}

void main() {
  group('LiquidLogConsoleSink', () {
    test('is const constructible with a default minimum level', () {
      const sink = LiquidLogConsoleSink();

      expect(sink.minLevel, LiquidLogLevel.debug);
    });

    test('accepts a custom minimum level', () {
      const sink = LiquidLogConsoleSink(minLevel: LiquidLogLevel.error);

      expect(sink.minLevel, LiquidLogLevel.error);
    });

    test('writes entries at or above its minimum level', () {
      const sink = LiquidLogConsoleSink(minLevel: LiquidLogLevel.warning);

      expect(
        () => sink.add(_entry(level: LiquidLogLevel.warning)),
        returnsNormally,
      );
      expect(
        () => sink.add(
          _entry(level: LiquidLogLevel.error, error: StateError('boom')),
        ),
        returnsNormally,
      );
    });

    test('ignores entries below its minimum level', () {
      const sink = LiquidLogConsoleSink(minLevel: LiquidLogLevel.error);

      expect(
        () => sink.add(_entry(level: LiquidLogLevel.info)),
        returnsNormally,
      );
    });

    test('works as a log sink', () async {
      const sink = LiquidLogConsoleSink(minLevel: LiquidLogLevel.trace);
      final log = LiquidLog(minLevel: LiquidLogLevel.trace, sinks: [sink]);

      log.logger('test').info('message');
      log
          .logger('test')
          .error(
            'failure',
            error: StateError('boom'),
            stackTrace: StackTrace.current,
          );

      await expectLater(log.flush(), completes);
      await expectLater(log.close(), completes);
    });
  });
}
