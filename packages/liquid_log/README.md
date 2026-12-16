# liquid_log

Pure-Dart structured logging for
[Liquid Flutter](https://github.com/emdgroup-liquid/liquid-flutter) applications
and any other Dart program. The package has **no Flutter dependency** and works
in CLIs, servers, tests, and Flutter apps alike.

Named loggers attach a source identity to immutable, structured log entries. A
`LiquidLog` instance owns level filtering, a bounded in-memory history, a live
broadcast stream, and sink fan-out. Entries serialize to JSON, and redaction
primitives keep sensitive values out of sinks.

## Installation

```bash
dart pub add liquid_log
```

## Quick start

```dart
import 'package:liquid_log/liquid_log.dart';

Future<void> main() async {
  final log = LiquidLog(
    capacity: 500,
    minLevel: LiquidLogLevel.info,
    sinks: [const LiquidLogConsoleSink()],
  );

  final logger = log.logger('import');

  logger.info('Import started', attributes: {'rows': 1200});
  logger.warning('Skipped malformed row', value: '42');

  try {
    throw StateError('database unavailable');
  } on Object catch (error, stackTrace) {
    logger.error('Import failed', error: error, stackTrace: stackTrace);
  }

  // Read the bounded history (oldest first).
  for (final entry in log.entries) {
    print('${entry.level.name}: ${entry.message}');
  }

  // Or consume entries live.
  final subscription = log.stream.listen((entry) {
    print('[${entry.source}] ${entry.message}');
  });
  logger.info('stream listener attached');

  await log.flush();
  await log.close();
  await subscription.cancel();
}
```

## Non-Flutter usage

The package has no Flutter dependency, so it works unchanged in CLIs, servers,
workers, and tests. Create one `LiquidLog` per process (or per isolated
subsystem), pass it to the collaborators that need it, and name each logger
after its subsystem:

```dart
import 'dart:async';
import 'package:liquid_log/liquid_log.dart';

Future<void> main(List<String> args) async {
  final log = LiquidLog(
    capacity: 2000,
    minLevel: LiquidLogLevel.info,
    sinks: [const LiquidLogConsoleSink()],
  );
  final shutdown = Completer<void>();

  final server = MyServer(log.logger('server'));
  final jobs = MyJobQueue(log.logger('jobs'));

  ProcessSignal.sigint.watch().listen((_) async {
    server.stop();
    await jobs.drain();
    await log.close();       // closes sinks and the stream
    shutdown.complete();
  });

  await server.start();
  await shutdown.future;
}
```

`LiquidLog` is instance-based: there is no global singleton and no ambient
transport. That keeps tests isolated and lets a host application embed several
independently configured logs. Call `flush()` before an orderly shutdown if a
sink buffers, and `close()` when the log is no longer needed.

For command-line output, the built-in `LiquidLogConsoleSink` writes through
`dart:developer`; implement `LiquidLogSink` to forward to files, HTTP, or an
existing telemetry pipeline.

## Using from Flutter

Flutter applications normally add
[`liquid_flutter_log`](https://pub.dev/packages/liquid_flutter_log) instead. It
re-exports this package and adds app-root activation, automatic Liquid component
instrumentation, a navigator observer, error capture, a State mixin, the Log
Console, export, and optional file persistence.

## Levels

`trace`, `debug`, `info`, `warning`, `error`, and `fatal` are ordered by
severity. `minLevel` defaults to `debug`; entries below it are dropped before
they reach memory, the stream, or sinks.

```dart
final log = LiquidLog(minLevel: LiquidLogLevel.warning);
log.logger('api').info('not stored');    // null
log.logger('api').warning('stored');     // LiquidLogEntry

log.minLevel = LiquidLogLevel.trace;     // adjust at runtime
LiquidLogLevel.parse('WARNING');         // LiquidLogLevel.warning
```

## Named sources

```dart
final api = log.logger('api');
final db = log.logger('db');

api.info('request received');
db.debug('query executed');

log.entries.last.source; // 'db'
```

Every level helper accepts the same structured fields:

```dart
logger.info(
  'Checkout submitted',
  category: 'interaction',
  action: 'succeeded',
  componentType: 'submit',
  componentId: 'checkout',
  route: '/checkout',
  value: 'order-123',
  attributes: {'items': 3},
  error: error,
  stackTrace: stackTrace,
);
```

## Bounded history and live stream

```dart
final log = LiquidLog(capacity: 2);
final logger = log.logger('test');

logger.info('one');
logger.info('two');
logger.info('three');

log.entries.map((entry) => entry.message); // (two, three)

final subscription = log.stream.listen((entry) => print(entry.message));
logger.info('four'); // delivered to the stream
```

`capacity` below `1` is treated as `1`. `entries` is an unmodifiable snapshot.
The stream is a broadcast stream with no replay. `clear()` empties the history
without affecting sinks or the stream. `close()` closes the stream and drops
further records.

## Sinks

Implement `LiquidLogSink` to forward entries to existing infrastructure:

```dart
class PrintSink implements LiquidLogSink {
  @override
  void add(LiquidLogEntry entry) => print(entry.toJson());

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}

final log = LiquidLog(sinks: [PrintSink()]);
log.addSink(const LiquidLogConsoleSink(minLevel: LiquidLogLevel.warning));
```

Every accepted entry goes to every sink. A sink that throws is isolated: the
log keeps fanning out to the remaining sinks, and `record`, `flush`, and `close`
never throw because of a sink. `flush()` and `close()` await every sink, even
when an earlier sink fails.

The built-in `LiquidLogConsoleSink` writes through `dart:developer` and has no
third-party dependencies.

## JSON serialization

```dart
final json = entry.toJson();
final restored = LiquidLogEntry.fromJson(json);
```

Each entry serializes with `schemaVersion: 1`, an ISO-8601 UTC `timestamp`, its
`level`, `source`, `message`, and `attributes`. Optional fields are omitted when
null. Attribute values are converted safely: JSON-encodable values pass through,
lists and maps are converted recursively, and other leaves fall back to
`toString()`.

## Redaction

`LiquidLogRedactor` converts strings before entries reach sinks. Set one on the
log, or use the standard passthrough/sentinel values:

```dart
class MaskDigits extends LiquidLogRedactor {
  const MaskDigits();

  @override
  String redact(String value) => value.replaceAll(RegExp(r'\d'), '#');
}

final log = LiquidLog(redactor: const MaskDigits());
final entry = log.logger('auth').info('login', value: 'pin 1234');
entry?.value; // 'pin ####'

LiquidLogEntry.redactedValue;            // '[REDACTED]'
const LiquidLogPassthroughRedactor();    // leaves values unchanged
```

The log redacts `value` and string-valued attributes, and uses the redacted
value when it builds an interaction message. Values that are already
`[REDACTED]` are not redacted again. Redaction is applied before sinks see an
entry.

## Interactions

`LiquidLogInteraction` describes a semantic user or component interaction and
renders a stable English message:

```dart
final interaction = LiquidLogInteraction(
  action: 'changed',
  componentType: 'select',
  componentId: 'sort',
  value: 'ascending',
);
interaction.resolvedMessage; // 'Select "sort" changed "ascending"'

log.logger('ui').interaction(interaction);
```

Messages use `<Type> "<id>" <action> "<value>"`, or omit the value segment when
there is none. Events without a stable component identity are skipped.

## Plain Dart mixin

```dart
class ImportService with LiquidLogMixin {
  ImportService(this.liquidLog);

  @override
  final LiquidLog liquidLog;

  void run() {
    logInfo('Starting import');
  }
}
```

`logSource` defaults to `runtimeType.toString()` and can be overridden. The
mixin provides `logger` plus `logTrace`, `logDebug`, `logInfo`, `logWarning`,
`logError`, `logFatal`, and `logInteraction` helpers.

## See also

- [`liquid_flutter_log`](https://pub.dev/packages/liquid_flutter_log) — Flutter
  activation, automatic component instrumentation, navigator observation, error
  capture, the Log Console, export, and persistence, with this package
  re-exported.
- [Liquid Log migration plan](../../docs/plans/liquid-log-migration.md) and
  [package boundaries](../../docs/adr/0001-liquid-log-package-boundaries.md).
- [Glossary](../../GLOSSARY.md) — shared domain vocabulary.

## License

Apache-2.0. See [LICENSE](LICENSE).
