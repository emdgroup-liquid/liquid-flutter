import 'package:liquid_log/liquid_log.dart';

/// A bounded JSON Lines file store for [LiquidLogEntry] values.
///
/// This is the fallback implementation for platforms without native file APIs
/// (such as the web). It is a no-op sink: entries are accepted but never
/// persisted, so the in-memory history and export paths remain available. Use
/// [isSupported] to detect this before constructing a store.
class LiquidLogFileStore implements LiquidLogSink {
  /// Creates a no-op store.
  ///
  /// [directory] is accepted for API compatibility but is never touched. All
  /// retention settings are retained as configuration only.
  LiquidLogFileStore({
    required this.directory,
    this.baseName = 'liquid_log',
    this.maxBytes = 2 * 1024 * 1024,
    this.maxEntries = 5000,
    this.maxAge,
  });

  /// Whether native file persistence is available on this platform.
  static const bool isSupported = false;

  /// The requested directory. Persistence is unavailable on this platform.
  final Object? directory;

  /// The base name used for log files on supported platforms.
  final String baseName;

  /// The maximum number of bytes per file on supported platforms.
  final int maxBytes;

  /// The maximum number of entries retained on supported platforms.
  final int maxEntries;

  /// The maximum age of retained entries on supported platforms.
  final Duration? maxAge;

  /// Creates a no-op store.
  ///
  /// Persistence is unavailable on this platform, so the returned store
  /// accepts entries without writing them.
  static Future<LiquidLogFileStore> open({
    required Object? directory,
    String baseName = 'liquid_log',
    int maxBytes = 2 * 1024 * 1024,
    int maxEntries = 5000,
    Duration? maxAge,
  }) async {
    return LiquidLogFileStore(
      directory: directory,
      baseName: baseName,
      maxBytes: maxBytes,
      maxEntries: maxEntries,
      maxAge: maxAge,
    );
  }

  /// Accepts [entry] without persisting it.
  @override
  void add(LiquidLogEntry entry) {}

  /// Does nothing on this platform.
  @override
  Future<void> flush() async {}

  /// Does nothing on this platform.
  @override
  Future<void> close() async {}
}
