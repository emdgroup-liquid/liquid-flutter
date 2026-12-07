import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:liquid_log/liquid_log.dart';
import 'package:path/path.dart' as p;

/// A bounded JSON Lines file store for [LiquidLogEntry] values.
///
/// The store appends one JSON object per line to `<directory>/<baseName>.jsonl`
/// and rotates the active file to `<baseName>.<n>.jsonl` when the next entry
/// would exceed [maxBytes] or when the active file reaches [maxEntries]
/// entries. Retention is applied deterministically at [flush], [close], file
/// rotation, and store initialization:
///
/// * rotated files are deleted once removing them keeps at least [maxEntries]
///   entries, and partial files are trimmed to exactly [maxEntries] entries;
/// * entries older than [maxAge] are dropped, even when they are not the oldest
///   entry in a file.
///
/// Entries are serialized with [LiquidLogEntry.toJson], so every line carries
/// the current `schemaVersion`. Writes are queued; [add] never performs file
/// I/O and never throws. A failure disables further writes for this store but
/// is never reported to the caller, so persistence cannot break application
/// interactions. Redaction happens in [LiquidLog] before entries reach this
/// sink, so redacted values are never written.
///
/// Persistence is opt-in: construct a store and pass it to [LiquidLog] (or
/// `LiquidLogScope(sinks: ...)`). Installing a scope never creates a store.
class LiquidLogFileStore implements LiquidLogSink {
  /// Creates a file store.
  ///
  /// The store does not touch the filesystem until the first [add], [flush], or
  /// [open]. Use [open] when initialization errors should be reported.
  ///
  /// [maxBytes] and [maxEntries] are clamped to at least `1`. A [maxAge] of
  /// zero or less drops every entry that already exists; `null` disables age
  /// retention.
  LiquidLogFileStore({
    required this.directory,
    this.baseName = 'liquid_log',
    int maxBytes = 2 * 1024 * 1024,
    int maxEntries = 5000,
    this.maxAge,
  })  : maxBytes = maxBytes < 1 ? 1 : maxBytes,
        maxEntries = maxEntries < 1 ? 1 : maxEntries;

  /// Whether native file persistence is available on this platform.
  static const bool isSupported = true;

  /// The directory that contains the JSON Lines files.
  final Directory directory;

  /// The base name of the active file; rotated files add a numeric suffix.
  final String baseName;

  /// The maximum number of bytes written to one file before rotation.
  final int maxBytes;

  /// The maximum number of entries retained across all files.
  final int maxEntries;

  /// The maximum age of retained entries, or `null` for no age retention.
  final Duration? maxAge;

  Future<void>? _initialized;
  Future<void> _tail = Future<void>.value();
  RandomAccessFile? _active;
  int _activeBytes = 0;
  int _activeEntries = 0;
  List<_RotatedFile> _rotated = <_RotatedFile>[];
  int _nextRotation = 1;
  bool _closed = false;
  bool _failed = false;

  /// Creates a store and eagerly initializes its directory and retention.
  ///
  /// Unlike the constructor, this reports initialization failures (for example
  /// an unwritable directory) to the caller.
  static Future<LiquidLogFileStore> open({
    required Directory directory,
    String baseName = 'liquid_log',
    int maxBytes = 2 * 1024 * 1024,
    int maxEntries = 5000,
    Duration? maxAge,
  }) async {
    final store = LiquidLogFileStore(
      directory: directory,
      baseName: baseName,
      maxBytes: maxBytes,
      maxEntries: maxEntries,
      maxAge: maxAge,
    );
    await store._ensureInitialized();
    return store;
  }

  /// Queues [entry] for the next asynchronous write batch.
  ///
  /// Returns immediately; file I/O and JSON encoding happen off the caller's
  /// stack. Never throws, even when persistence is unavailable or failing.
  @override
  void add(LiquidLogEntry entry) {
    if (_closed || _failed) {
      return;
    }
    unawaited(_ensureInitialized().catchError((Object _) {}));
    _enqueue(() async {
      await _ensureInitialized();
      if (_failed) {
        return;
      }
      await _append(entry);
    });
  }

  /// Waits for queued writes and applies retention.
  ///
  /// Safe to call multiple times and after [close]; failures are swallowed.
  @override
  Future<void> flush() {
    if (_closed || _failed || _initialized == null) {
      return Future<void>.value();
    }
    return _enqueue(() async {
      await _ensureInitialized();
      await _applyRetention();
      await _active?.flush();
    });
  }

  /// Flushes queued writes, applies retention, and closes the active file.
  ///
  /// After this call [add] is a no-op. Safe to call more than once. Failures are
  /// swallowed.
  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    try {
      await _tail;
      if (_initialized == null) {
        return;
      }
      if (!_failed) {
        await _applyRetention();
        await _active?.flush();
      }
      await _active?.close();
    } on Object {
      // Persistence failures must never escape the sink contract.
    } finally {
      _active = null;
    }
  }

  Future<void> _enqueue(Future<void> Function() task) {
    _tail = _tail.then((_) => task()).catchError((Object _) {
      _failed = true;
    });
    return _tail;
  }

  Future<void> _ensureInitialized() {
    return _initialized ??= _initialize();
  }

  Future<void> _initialize() async {
    await directory.create(recursive: true);

    final rotated = <_RotatedFile>[];
    var nextRotation = 1;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final match = _rotationPattern.firstMatch(p.basename(entity.path));
      if (match == null) {
        continue;
      }
      final index = int.parse(match.group(1)!);
      rotated.add(
        _RotatedFile(index, entity, await _countLines(entity)),
      );
      if (index >= nextRotation) {
        nextRotation = index + 1;
      }
    }

    rotated.sort((a, b) => a.index.compareTo(b.index));
    _rotated = rotated;
    _nextRotation = nextRotation;
    await _openActive();
    await _applyRetention();
  }

  Future<void> _append(LiquidLogEntry entry) async {
    final bytes = utf8.encode('${jsonEncode(entry.toJson())}\n');

    if (_active == null) {
      await _openActive();
    }
    if ((_activeBytes > 0 && _activeBytes + bytes.length > maxBytes) ||
        _activeEntries >= maxEntries) {
      await _rotate();
    }

    await _active!.writeFrom(bytes);
    _activeBytes += bytes.length;
    _activeEntries += 1;
    await _dropWholeRotatedFiles();
  }

  Future<void> _rotate() async {
    final active = _active;
    if (active == null) {
      return;
    }

    await active.flush();
    await active.close();
    _active = null;

    if (await _activeFile.exists() && await _activeFile.length() > 0) {
      final target = File(
        p.join(directory.path, '$baseName.$_nextRotation.jsonl'),
      );
      await _activeFile.rename(target.path);
      _rotated.add(_RotatedFile(_nextRotation, target, _activeEntries));
      _nextRotation += 1;
    }

    _activeBytes = 0;
    _activeEntries = 0;
    await _applyRetention();
    await _openActive();
  }

  Future<void> _openActive() async {
    _active = await _activeFile.open(mode: FileMode.append);
    _activeBytes = await _activeFile.length();
    _activeEntries = await _countLines(_activeFile);
  }

  Future<void> _applyRetention() async {
    final age = maxAge;
    if (age != null) {
      await _dropExpiredEntries(age);
    }
    await _applyEntryRetention();
    await _dropWholeRotatedFiles();
  }

  Future<void> _applyEntryRetention() async {
    while (_rotated.isNotEmpty && _totalEntries > maxEntries) {
      final oldest = _rotated.first;
      if (_totalEntries - oldest.entries >= maxEntries) {
        await _delete(oldest.file);
        _rotated.removeAt(0);
        continue;
      }

      final drop = _totalEntries - maxEntries;
      final lines = await _readLines(oldest.file);
      if (drop >= lines.length) {
        await _delete(oldest.file);
        _rotated.removeAt(0);
        continue;
      }
      final kept = lines.sublist(drop);
      await _writeLines(oldest.file, kept);
      oldest.entries = kept.length;
      break;
    }

    if (_active != null && _totalEntries > maxEntries) {
      await _active?.flush();
      final lines = await _readLines(_activeFile);
      final drop = _totalEntries - maxEntries;
      final kept = drop >= lines.length ? <String>[] : lines.sublist(drop);
      await _rewriteActive(kept);
    }
  }

  Future<void> _dropWholeRotatedFiles() async {
    while (_rotated.isNotEmpty && _totalEntries > maxEntries) {
      final oldest = _rotated.first;
      if (_totalEntries - oldest.entries < maxEntries) {
        break;
      }
      await _delete(oldest.file);
      _rotated.removeAt(0);
    }
  }

  Future<void> _dropExpiredEntries(Duration age) async {
    final cutoff = DateTime.now().toUtc().subtract(age);

    final remaining = <_RotatedFile>[];
    for (final rotated in _rotated) {
      final lines = await _readLines(rotated.file);
      final kept = [
        for (final line in lines)
          if (_isNewerThan(line, cutoff)) line,
      ];
      if (kept.length != lines.length) {
        if (kept.isEmpty) {
          await _delete(rotated.file);
          continue;
        }
        await _writeLines(rotated.file, kept);
        rotated.entries = kept.length;
      }
      remaining.add(rotated);
    }
    _rotated = remaining;

    if (_active != null) {
      await _active?.flush();
      final lines = await _readLines(_activeFile);
      final kept = [
        for (final line in lines)
          if (_isNewerThan(line, cutoff)) line,
      ];
      if (kept.length != lines.length) {
        await _rewriteActive(kept);
      }
    }
  }

  Future<void> _rewriteActive(List<String> lines) async {
    final active = _active;
    if (active == null) {
      return;
    }
    await active.close();
    _active = null;
    _activeEntries = 0;
    _activeBytes = 0;
    await _writeLines(_activeFile, lines);
    await _openActive();
  }

  int get _totalEntries {
    var total = _activeEntries;
    for (final rotated in _rotated) {
      total += rotated.entries;
    }
    return total;
  }

  File get _activeFile => File(p.join(directory.path, '$baseName.jsonl'));

  RegExp get _rotationPattern =>
      RegExp('^${RegExp.escape(baseName)}\\.(\\d+)\\.jsonl\$');

  Future<int> _countLines(File file) async => (await _readLines(file)).length;

  Future<List<String>> _readLines(File file) async {
    if (!await file.exists()) {
      return <String>[];
    }
    final content = await file.readAsString();
    return content.split('\n').where((line) => line.isNotEmpty).toList();
  }

  Future<void> _writeLines(File file, List<String> lines) async {
    final content = lines.isEmpty ? '' : '${lines.join('\n')}\n';
    await file.writeAsString(content);
  }

  Future<void> _delete(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
  }

  bool _isNewerThan(String line, DateTime cutoff) {
    try {
      final decoded = jsonDecode(line);
      if (decoded is Map) {
        final timestamp = decoded['timestamp'];
        if (timestamp is String) {
          return !DateTime.parse(timestamp).isBefore(cutoff);
        }
      }
    } on Object {
      // Keep lines whose timestamp cannot be parsed.
    }
    return true;
  }
}

class _RotatedFile {
  _RotatedFile(this.index, this.file, this.entries);

  final int index;
  final File file;
  int entries;
}
