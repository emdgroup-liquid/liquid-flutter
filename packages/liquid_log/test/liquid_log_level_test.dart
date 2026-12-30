import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

void main() {
  group('LiquidLogLevel', () {
    test('orders levels by severity', () {
      expect(
        LiquidLogLevel.trace.severity,
        lessThan(LiquidLogLevel.debug.severity),
      );
      expect(
        LiquidLogLevel.debug.severity,
        lessThan(LiquidLogLevel.info.severity),
      );
      expect(
        LiquidLogLevel.info.severity,
        lessThan(LiquidLogLevel.warning.severity),
      );
      expect(
        LiquidLogLevel.warning.severity,
        lessThan(LiquidLogLevel.error.severity),
      );
      expect(
        LiquidLogLevel.error.severity,
        lessThan(LiquidLogLevel.fatal.severity),
      );
    });

    test('supports severity comparisons', () {
      expect(LiquidLogLevel.info.isAtLeast(LiquidLogLevel.debug), isTrue);
      expect(LiquidLogLevel.debug.isAtLeast(LiquidLogLevel.info), isFalse);
      expect(LiquidLogLevel.warning > LiquidLogLevel.info, isTrue);
      expect(LiquidLogLevel.info >= LiquidLogLevel.info, isTrue);
      expect(LiquidLogLevel.info < LiquidLogLevel.error, isTrue);
      expect(LiquidLogLevel.fatal <= LiquidLogLevel.fatal, isTrue);
    });

    test('parses names case-insensitively and trims whitespace', () {
      expect(LiquidLogLevel.parse('trace'), LiquidLogLevel.trace);
      expect(LiquidLogLevel.parse('DEBUG'), LiquidLogLevel.debug);
      expect(LiquidLogLevel.parse(' Info '), LiquidLogLevel.info);
      expect(LiquidLogLevel.parse('warning'), LiquidLogLevel.warning);
      expect(LiquidLogLevel.parse('ERROR'), LiquidLogLevel.error);
      expect(LiquidLogLevel.parse('Fatal'), LiquidLogLevel.fatal);
    });

    test('round-trips every name', () {
      for (final level in LiquidLogLevel.values) {
        expect(LiquidLogLevel.parse(level.name), level);
      }
    });

    test('rejects unknown names', () {
      expect(() => LiquidLogLevel.parse('verbose'), throwsArgumentError);
      expect(() => LiquidLogLevel.parse(''), throwsArgumentError);
    });
  });
}
