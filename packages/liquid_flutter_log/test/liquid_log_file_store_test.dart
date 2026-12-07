import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

const String _baseName = 'liquid_log';

class _MaskingRedactor implements LiquidLogRedactor {
  const _MaskingRedactor();

  @override
  String redact(String value) => value.replaceAll('secret', '***');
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

LiquidLogEntry _entry(
  String message, {
  DateTime? timestamp,
  LiquidLogLevel level = LiquidLogLevel.info,
  String source = 'app',
  String? category,
  String? action,
  String? componentType,
  String? componentId,
  String? route,
  String? value,
  Map<String, Object?> attributes = const {},
}) {
  return LiquidLogEntry(
    timestamp: timestamp ?? DateTime.now(),
    level: level,
    source: source,
    message: message,
    category: category,
    action: action,
    componentType: componentType,
    componentId: componentId,
    route: route,
    value: value,
    attributes: attributes,
  );
}

List<File> _logFiles(Directory directory) {
  final files = directory
      .listSync()
      .whereType<File>()
      .where((file) => _fileIndex(p.basename(file.path)) != null)
      .toList();
  files.sort((a, b) => _fileIndex(p.basename(a.path))!
      .compareTo(_fileIndex(p.basename(b.path))!));
  return files;
}

int? _fileIndex(String name) {
  if (name == '$_baseName.jsonl') {
    return 1 << 30;
  }
  final match = RegExp('^${RegExp.escape(_baseName)}\\.(\\d+)\\.jsonl\$')
      .firstMatch(name);
  return match == null ? null : int.parse(match.group(1)!);
}

Future<List<String>> _lines(Directory directory) async {
  final lines = <String>[];
  for (final file in _logFiles(directory)) {
    final content = await file.readAsString();
    lines.addAll(content.split('\n').where((line) => line.isNotEmpty));
  }
  return lines;
}

Future<List<String>> _messages(Directory directory) async {
  return [
    for (final line in await _lines(directory))
      (jsonDecode(line) as Map<String, Object?>)['message']! as String,
  ];
}

String _jsonLine(LiquidLogEntry entry) => '${jsonEncode(entry.toJson())}\n';

Future<Directory> _tempDirectory() async {
  final directory = await Directory.systemTemp.createTemp('liquid_log_store_');
  addTearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });
  return directory;
}

void main() {
  test('open writes JSON Lines with the entry schema', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(directory: directory);
    addTearDown(store.close);

    store.add(
      _entry(
        'first',
        level: LiquidLogLevel.warning,
        category: 'interaction',
        action: 'pressed',
        componentType: 'button',
        componentId: 'save',
        route: '/settings',
        value: 'detail',
        attributes: const {'policy': 'committed'},
      ),
    );
    store.add(_entry('second'));
    await store.flush();

    final files = _logFiles(directory);
    expect(files, hasLength(1));
    expect(p.basename(files.single.path), '$_baseName.jsonl');

    final lines = await _lines(directory);
    expect(lines, hasLength(2));

    final first = jsonDecode(lines.first) as Map<String, Object?>;
    expect(first['schemaVersion'], LiquidLogEntry.schemaVersion);
    expect(first['timestamp'], isA<String>());
    expect(DateTime.parse(first['timestamp']! as String).isUtc, isTrue);
    expect(first['level'], 'warning');
    expect(first['source'], 'app');
    expect(first['message'], 'first');
    expect(first['category'], 'interaction');
    expect(first['action'], 'pressed');
    expect(first['componentType'], 'button');
    expect(first['componentId'], 'save');
    expect(first['route'], '/settings');
    expect(first['value'], 'detail');
    expect(first['attributes'], {'policy': 'committed'});

    final restored = LiquidLogEntry.fromJson(first);
    expect(restored.message, 'first');
    expect(restored.level, LiquidLogLevel.warning);
    expect(restored.componentId, 'save');
  });

  test('reads back entries written through the public sink contract', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(directory: directory);
    addTearDown(store.close);

    final log = LiquidLog(sinks: [store]);
    addTearDown(log.close);
    log.logger('checkout').info('order started', category: 'app');

    await log.flush();

    final lines = await _lines(directory);
    expect(lines, hasLength(1));
    final restored = LiquidLogEntry.fromJson(
      jsonDecode(lines.single) as Map<String, Object?>,
    );
    expect(restored.source, 'checkout');
    expect(restored.message, 'order started');
    expect(restored.category, 'app');
  });

  test('queued writes preserve order and flush waits for all of them',
      () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(directory: directory);
    addTearDown(store.close);

    for (var index = 0; index < 50; index++) {
      store.add(_entry('entry-$index'));
    }
    await store.flush();

    expect(
      await _messages(directory),
      [for (var index = 0; index < 50; index++) 'entry-$index'],
    );
  });

  test('entry retention keeps only the newest entries', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxEntries: 3,
      maxBytes: 1 << 20,
    );
    addTearDown(store.close);

    for (var index = 0; index < 5; index++) {
      store.add(_entry('entry-$index'));
    }
    await store.flush();

    expect(await _messages(directory), ['entry-2', 'entry-3', 'entry-4']);
  });

  test('entry retention at the exact boundary keeps every entry', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxEntries: 3,
      maxBytes: 1 << 20,
    );
    addTearDown(store.close);

    for (var index = 0; index < 3; index++) {
      store.add(_entry('entry-$index'));
    }
    await store.flush();

    expect(await _messages(directory), ['entry-0', 'entry-1', 'entry-2']);
  });

  test('entry retention with maxEntries 1 keeps only the last entry', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxEntries: 1,
      maxBytes: 1 << 20,
    );
    addTearDown(store.close);

    store.add(_entry('first'));
    store.add(_entry('second'));
    await store.flush();

    expect(await _messages(directory), ['second']);
  });

  test('byte rotation starts a new file when the next line would overflow',
      () async {
    final directory = await _tempDirectory();
    final timestamp = DateTime.utc(2026);
    final first = _entry('a' * 100, timestamp: timestamp);
    final second = _entry('b' * 100, timestamp: timestamp);
    final third = _entry('c' * 100, timestamp: timestamp);
    final firstLine = _jsonLine(first);
    final secondLine = _jsonLine(second);
    final byteLimit =
        utf8.encode(firstLine).length + utf8.encode(secondLine).length;

    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxBytes: byteLimit,
      maxEntries: 100,
    );
    addTearDown(store.close);

    store.add(first);
    store.add(second);
    await store.flush();

    expect(_logFiles(directory), hasLength(1));
    expect(await _messages(directory), [first.message, second.message]);

    store.add(third);
    await store.flush();

    final files = _logFiles(directory);
    expect(files, hasLength(2));
    expect(
      await files.first.length(),
      utf8.encode(firstLine).length + utf8.encode(secondLine).length,
    );
    expect(await _messages(directory), [
      first.message,
      second.message,
      third.message,
    ]);
  });

  test('an oversized entry is still written and remains readable', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxBytes: 10,
      maxEntries: 100,
    );
    addTearDown(store.close);

    store.add(_entry('messages longer than the byte limit'));
    await store.flush();

    expect(await _messages(directory), ['messages longer than the byte limit']);
  });

  test('age retention drops entries older than maxAge', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxAge: const Duration(days: 1),
      maxEntries: 100,
      maxBytes: 1 << 20,
    );
    addTearDown(store.close);

    final now = DateTime.now();
    store.add(
        _entry('too old', timestamp: now.subtract(const Duration(days: 2))));
    store.add(
      _entry(
        'just inside',
        timestamp: now.subtract(const Duration(hours: 23)),
      ),
    );
    store.add(
      _entry(
        'just outside',
        timestamp: now.subtract(const Duration(hours: 25)),
      ),
    );
    store.add(_entry('fresh', timestamp: now));
    await store.flush();

    expect(await _messages(directory), ['just inside', 'fresh']);
  });

  test('age retention drops expired rotated files', () async {
    final directory = await _tempDirectory();
    final now = DateTime.now();
    final old =
        _entry('o' * 100, timestamp: now.subtract(const Duration(days: 2)));
    final fresh = _entry('f' * 100, timestamp: now);
    final byteLimit = utf8.encode(_jsonLine(old)).length;

    final store = await LiquidLogFileStore.open(
      directory: directory,
      maxAge: const Duration(days: 1),
      maxEntries: 100,
      maxBytes: byteLimit,
    );
    addTearDown(store.close);

    store.add(old);
    store.add(fresh);
    await store.flush();

    expect(_logFiles(directory), hasLength(1));
    expect(await _messages(directory), [fresh.message]);
  });

  test('open applies entry and age retention to existing files', () async {
    final directory = await _tempDirectory();
    final writer = await LiquidLogFileStore.open(
      directory: directory,
      maxEntries: 100,
      maxBytes: 1 << 20,
    );
    final now = DateTime.now();
    writer.add(
        _entry('expired', timestamp: now.subtract(const Duration(days: 3))));
    writer.add(_entry('one', timestamp: now));
    writer.add(_entry('two', timestamp: now));
    writer.add(_entry('three', timestamp: now));
    await writer.close();

    final reopened = await LiquidLogFileStore.open(
      directory: directory,
      maxEntries: 2,
      maxBytes: 1 << 20,
      maxAge: const Duration(days: 1),
    );
    addTearDown(reopened.close);

    expect(await _messages(directory), ['two', 'three']);
  });

  test('flush is deterministic and safe after close', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(directory: directory);

    store.add(_entry('durable'));
    await store.flush();
    expect(await _messages(directory), ['durable']);

    await store.close();
    await store.flush();
    expect(await _messages(directory), ['durable']);
  });

  test('close flushes queued entries, blocks new writes, and is idempotent',
      () async {
    final directory = await _tempDirectory();
    final store = LiquidLogFileStore(directory: directory);

    store.add(_entry('first'));
    store.add(_entry('second'));
    await store.close();

    expect(await _messages(directory), ['first', 'second']);

    store.add(_entry('after close'));
    await store.close();
    expect(await _messages(directory), ['first', 'second']);
  });

  test('a failing store never breaks the caller', () async {
    final directory = await _tempDirectory();
    final blocker = File(p.join(directory.path, 'not-a-directory'))
      ..writeAsStringSync('blocking file');

    final invalid = Directory(p.join(blocker.path, 'logs'));
    await expectLater(
      LiquidLogFileStore.open(directory: invalid),
      throwsA(isA<FileSystemException>()),
    );

    final store = LiquidLogFileStore(directory: invalid);
    expect(() => store.add(_entry('lost')), returnsNormally);
    await expectLater(store.flush(), completes);
    await expectLater(store.close(), completes);
  });

  test('redacted values never reach the file', () async {
    final directory = await _tempDirectory();
    final store = await LiquidLogFileStore.open(directory: directory);
    final log = LiquidLog(
      sinks: [store],
      redactor: const _MaskingRedactor(),
    );
    addTearDown(log.close);

    log.logger('app').interaction(
          LiquidLogInteraction(
            action: 'committed',
            componentType: 'input',
            componentId: 'email',
            value: 'my-secret',
            attributes: const {'token': 'my-secret'},
          ),
        );
    log.logger('app').info(
          'already redacted',
          value: LiquidLogEntry.redactedValue,
        );
    await log.flush();

    final content = await _logFiles(directory).single.readAsString();
    expect(content, isNot(contains('my-secret')));
    expect(content, contains('my-***'));
    expect(content, contains(LiquidLogEntry.redactedValue));
  });

  test('logging without an explicit sink does not create files', () async {
    final directory = await _tempDirectory();
    final previous = Directory.current;
    final controller = LiquidLogController();

    try {
      Directory.current = directory;
      controller.logger('app').info('memory only');
      controller.recordInteraction(
        LdInteractionEvent(
          action: 'pressed',
          componentType: 'button',
          componentId: 'save',
        ),
      );
      await controller.flush();
    } finally {
      Directory.current = previous;
      await controller.dispose();
    }

    expect(directory.listSync(recursive: true), isEmpty);
  });

  testWidgets('LiquidLogScope writes only to explicitly configured sinks',
      (tester) async {
    final sink = _RecordingSink();
    final controller = LiquidLogController(sinks: [sink]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      LiquidLogScope(
        controller: controller,
        captureErrors: false,
        child: LdThemeProvider(
          theme: LdTheme(),
          child: MaterialApp(
            localizationsDelegates: const [LiquidLocalizations.delegate],
            home: Scaffold(
              body: LdButton(
                eventKey: 'save',
                onPressed: () {},
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(sink.entries.single.componentId, 'save');
  });
}
