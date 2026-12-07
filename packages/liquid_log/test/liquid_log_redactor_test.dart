import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

class _DigitRedactor extends LiquidLogRedactor {
  const _DigitRedactor();

  @override
  String redact(String value) => value.replaceAll(RegExp(r'\d'), '#');
}

class _WrappingRedactor extends LiquidLogRedactor {
  const _WrappingRedactor();

  @override
  String redact(String value) => '[$value]';
}

void main() {
  group('redactor primitives', () {
    test('passthrough returns values unchanged', () {
      const redactor = LiquidLogPassthroughRedactor();

      expect(redactor.redact('secret'), 'secret');
      expect(redactor.redact(''), '');
    });

    test('custom redactors transform strings', () {
      const redactor = _DigitRedactor();

      expect(redactor.redact('pin 1234'), 'pin ####');
    });

    test('keeps the redaction sentinel stable', () {
      expect(LiquidLogEntry.redactedValue, '[REDACTED]');
      const redactor = LiquidLogPassthroughRedactor();
      expect(
        redactor.redact(LiquidLogEntry.redactedValue),
        LiquidLogEntry.redactedValue,
      );
    });
  });

  group('LiquidLog redaction', () {
    test('redacts value and string attributes before storing and fan-out', () {
      final sink = _RecordingSink();
      final log = LiquidLog(redactor: const _DigitRedactor(), sinks: [sink]);
      final logger = log.logger('test');

      final entry = logger.info(
        'message',
        value: 'token 1234',
        attributes: {'code': 'abc 42', 'count': 42, 'enabled': true},
      );

      expect(entry!.value, 'token ####');
      expect(entry.attributes, {
        'code': 'abc ##',
        'count': 42,
        'enabled': true,
      });
      expect(log.entries.single.value, 'token ####');
      expect(sink.entries.single.attributes, {
        'code': 'abc ##',
        'count': 42,
        'enabled': true,
      });
    });

    test('does not re-redact the sentinel', () {
      final log = LiquidLog(redactor: const _DigitRedactor());
      final entry = log
          .logger('test')
          .info(
            'message',
            value: LiquidLogEntry.redactedValue,
            attributes: {'code': LiquidLogEntry.redactedValue},
          );

      expect(entry!.value, LiquidLogEntry.redactedValue);
      expect(entry.attributes['code'], LiquidLogEntry.redactedValue);
    });

    test('redacts interaction values before building the message', () {
      final log = LiquidLog(redactor: const _DigitRedactor());
      final entry = log
          .logger('ui')
          .interaction(
            LiquidLogInteraction(
              action: 'changed',
              componentType: 'select',
              componentId: 'code',
              value: '1234',
              attributes: {'pin': '5678'},
            ),
          );

      expect(entry!.value, '####');
      expect(entry.message, 'Select "code" changed "####"');
      expect(entry.attributes, {'pin': '####'});
    });

    test('redacts interaction values exactly once', () {
      final log = LiquidLog(redactor: const _WrappingRedactor());
      final entry = log
          .logger('ui')
          .interaction(
            LiquidLogInteraction(
              action: 'changed',
              componentType: 'select',
              componentId: 'code',
              value: 'v',
            ),
          );

      expect(entry!.value, '[v]');
      expect(entry.message, 'Select "code" changed "[v]"');
    });

    test('supports changing the redactor at runtime', () {
      final log = LiquidLog();
      expect(log.redactor, isNull);

      log.redactor = const _DigitRedactor();
      expect(log.redactor, isA<_DigitRedactor>());

      final entry = log.logger('test').info('message', value: 'a1');
      expect(entry!.value, 'a#');
    });

    test('passthrough leaves entries unchanged', () {
      final log = LiquidLog(redactor: const LiquidLogPassthroughRedactor());
      final entry = log.logger('test').info('message', value: 'a1');

      expect(entry!.value, 'a1');
    });
  });
}

class _RecordingSink implements LiquidLogSink {
  final List<LiquidLogEntry> entries = [];

  @override
  void add(LiquidLogEntry entry) => entries.add(entry);

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}
