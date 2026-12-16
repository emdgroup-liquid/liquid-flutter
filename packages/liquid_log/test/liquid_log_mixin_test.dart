import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

class _Service with LiquidLogMixin {
  _Service(this.liquidLog);

  @override
  final LiquidLog liquidLog;
}

class _CustomSource with LiquidLogMixin {
  _CustomSource(this.liquidLog);

  @override
  final LiquidLog liquidLog;

  @override
  String get logSource => 'custom-source';
}

void main() {
  group('LiquidLogMixin', () {
    test('derives the logger source from the runtime type', () {
      final log = LiquidLog();
      final service = _Service(log);

      expect(service.logSource, '_Service');
      expect(service.logger.source, '_Service');
    });

    test('allows overriding the log source', () {
      final log = LiquidLog();
      final service = _CustomSource(log);

      service.logInfo('custom');

      expect(service.logger.source, 'custom-source');
      expect(log.entries.single.source, 'custom-source');
    });

    test('records all levels through the mixin helpers', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.trace);
      final service = _Service(log);

      service.logTrace('trace');
      service.logDebug('debug');
      service.logInfo('info');
      service.logWarning('warning');
      service.logError('error');
      service.logFatal('fatal');

      expect(log.entries.map((entry) => entry.level), LiquidLogLevel.values);
      expect(log.entries.map((entry) => entry.message), [
        'trace',
        'debug',
        'info',
        'warning',
        'error',
        'fatal',
      ]);
    });

    test('applies the log minimum level', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.warning);
      final service = _Service(log);

      service.logInfo('ignored');
      service.logWarning('kept');

      expect(log.entries.map((entry) => entry.message), ['kept']);
    });

    test('forwards structured fields and error context', () {
      final log = LiquidLog();
      final service = _Service(log);
      final error = StateError('boom');
      final stackTrace = StackTrace.fromString('trace-line');

      service.logError(
        'failed',
        category: 'error',
        action: 'thrown',
        componentType: 'error',
        componentId: 'handler',
        route: '/api',
        value: '500',
        attributes: {'attempt': 2},
        error: error,
        stackTrace: stackTrace,
      );

      final entry = log.entries.single;
      expect(entry.level, LiquidLogLevel.error);
      expect(entry.source, '_Service');
      expect(entry.category, 'error');
      expect(entry.action, 'thrown');
      expect(entry.componentType, 'error');
      expect(entry.componentId, 'handler');
      expect(entry.route, '/api');
      expect(entry.value, '500');
      expect(entry.attributes, {'attempt': 2});
      expect(entry.error, same(error));
      expect(entry.stackTrace, same(stackTrace));
    });

    test('records interactions through the mixin helper', () {
      final log = LiquidLog();
      final service = _Service(log);

      service.logInteraction(
        LiquidLogInteraction(
          action: 'pressed',
          componentType: 'button',
          componentId: 'save',
        ),
      );

      final entry = log.entries.single;
      expect(entry.message, 'Button "save" pressed');
      expect(entry.source, '_Service');
      expect(entry.category, 'interaction');
      expect(entry.componentId, 'save');
    });
  });
}
