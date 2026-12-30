import 'dart:async';

import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

class _RecordingSink implements LiquidLogSink {
  final List<LiquidLogEntry> entries = [];
  int flushCalls = 0;
  int closeCalls = 0;

  @override
  void add(LiquidLogEntry entry) => entries.add(entry);

  @override
  Future<void> flush() async {
    flushCalls++;
  }

  @override
  Future<void> close() async {
    closeCalls++;
  }
}

class _ThrowingAddSink implements LiquidLogSink {
  int addCalls = 0;

  @override
  void add(LiquidLogEntry entry) {
    addCalls++;
    throw StateError('sink add failed');
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}

class _ThrowingFlushSink implements LiquidLogSink {
  int flushCalls = 0;

  @override
  void add(LiquidLogEntry entry) {}

  @override
  Future<void> flush() async {
    flushCalls++;
    throw StateError('sink flush failed');
  }

  @override
  Future<void> close() async {}
}

class _ThrowingCloseSink implements LiquidLogSink {
  int closeCalls = 0;

  @override
  void add(LiquidLogEntry entry) {}

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {
    closeCalls++;
    throw StateError('sink close failed');
  }
}

class _BlockingSink implements LiquidLogSink {
  final Completer<void> flushStarted = Completer<void>();
  final Completer<void> flushRelease = Completer<void>();
  final Completer<void> closeStarted = Completer<void>();
  final Completer<void> closeRelease = Completer<void>();

  @override
  void add(LiquidLogEntry entry) {}

  @override
  Future<void> flush() {
    if (!flushStarted.isCompleted) {
      flushStarted.complete();
    }
    return flushRelease.future;
  }

  @override
  Future<void> close() {
    if (!closeStarted.isCompleted) {
      closeStarted.complete();
    }
    return closeRelease.future;
  }
}

LiquidLogEntry _entry(String message) {
  return LiquidLogEntry(
    timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
    level: LiquidLogLevel.info,
    source: 'manual',
    message: message,
  );
}

void main() {
  group('LiquidLog sink fan-out', () {
    test('delivers accepted entries to every sink in order', () {
      final first = _RecordingSink();
      final second = _RecordingSink();
      final log = LiquidLog(sinks: [first, second]);
      final logger = log.logger('test');

      logger.info('one');
      logger.info('two');

      expect(first.entries.map((entry) => entry.message), ['one', 'two']);
      expect(second.entries.map((entry) => entry.message), ['one', 'two']);
    });

    test('does not deliver filtered entries to sinks', () {
      final sink = _RecordingSink();
      final log = LiquidLog(minLevel: LiquidLogLevel.warning, sinks: [sink]);
      final logger = log.logger('test');

      logger.info('ignored');
      logger.warning('kept');

      expect(sink.entries.map((entry) => entry.message), ['kept']);
    });

    test('supports adding and removing sinks at runtime', () {
      final sink = _RecordingSink();
      final log = LiquidLog();
      final logger = log.logger('test');

      logger.info('before add');
      log.addSink(sink);
      logger.info('after add');
      log.removeSink(sink);
      logger.info('after remove');

      expect(sink.entries.map((entry) => entry.message), ['after add']);
    });
  });

  group('LiquidLog sink failure isolation', () {
    test('a throwing sink does not stop the log or later sinks', () {
      final throwing = _ThrowingAddSink();
      final recording = _RecordingSink();
      final log = LiquidLog(sinks: [throwing, recording]);
      final logger = log.logger('test');

      final first = logger.info('one');

      expect(first, isNotNull);
      expect(throwing.addCalls, 1);
      expect(recording.entries.map((entry) => entry.message), ['one']);
      expect(log.entries.map((entry) => entry.message), ['one']);

      expect(logger.info('two'), isNotNull);
      expect(throwing.addCalls, 2);
      expect(recording.entries.map((entry) => entry.message), ['one', 'two']);
    });
  });

  group('LiquidLog flush', () {
    test('flushes every sink', () async {
      final first = _RecordingSink();
      final second = _RecordingSink();
      final log = LiquidLog(sinks: [first, second]);

      await log.flush();

      expect(first.flushCalls, 1);
      expect(second.flushCalls, 1);
    });

    test('awaits sink flushes', () async {
      final blocking = _BlockingSink();
      final log = LiquidLog(sinks: [blocking]);
      var completed = false;

      final future = log.flush().then((_) => completed = true);

      await blocking.flushStarted.future;
      expect(completed, isFalse);

      blocking.flushRelease.complete();
      await future;
      expect(completed, isTrue);
    });

    test('keeps flushing when a sink throws', () async {
      final throwing = _ThrowingFlushSink();
      final recording = _RecordingSink();
      final log = LiquidLog(sinks: [throwing, recording]);

      await expectLater(log.flush(), completes);

      expect(throwing.flushCalls, 1);
      expect(recording.flushCalls, 1);
    });
  });

  group('LiquidLog sink close', () {
    test('closes every sink, even when one throws', () async {
      final throwing = _ThrowingCloseSink();
      final recording = _RecordingSink();
      final log = LiquidLog(sinks: [throwing, recording]);

      await expectLater(log.close(), completes);

      expect(throwing.closeCalls, 1);
      expect(recording.closeCalls, 1);
    });

    test('awaits sink closes', () async {
      final blocking = _BlockingSink();
      final log = LiquidLog(sinks: [blocking]);
      var completed = false;

      final future = log.close().then((_) => completed = true);

      await blocking.closeStarted.future;
      expect(completed, isFalse);

      blocking.closeRelease.complete();
      await future;
      expect(completed, isTrue);
    });

    test('clears sinks so later flushes do not reach them', () async {
      final sink = _RecordingSink();
      final log = LiquidLog(sinks: [sink]);

      await log.close();
      await log.flush();

      expect(sink.flushCalls, 0);
      log.addSink(sink);
      expect(log.record(_entry('after close')), isNull);
      expect(sink.entries, isEmpty);
    });
  });
}
