import 'dart:typed_data';

/// Opaque handle to a loaded sound source returned by
/// [LdFeedbackSoundBackend.load].
abstract interface class LdFeedbackSoundSource {}

/// Low-level sound engine seam used by `LdFeedbackController`.
///
/// The default implementation uses `flutter_soloud`; tests and custom hosts
/// can supply their own backend through
/// `LdFeedbackController(soundBackend: ...)`.
abstract interface class LdFeedbackSoundBackend {
  /// Initializes the underlying audio engine. Called once per controller
  /// before loading; the default engine is also shared process-wide.
  Future<void> ensureInitialized();

  /// Loads WAV [bytes] as a reusable source identified by [key].
  Future<LdFeedbackSoundSource> load(String key, Uint8List bytes);

  /// Plays a previously loaded [source] at [volume] in the range `0..1`.
  Future<void> play(LdFeedbackSoundSource source, double volume);

  /// Disposes a previously loaded [source].
  Future<void> dispose(LdFeedbackSoundSource source);
}

/// Loads raw WAV asset bytes for a package asset key.
///
/// The default loader resolves the asset through Flutter's `rootBundle`,
/// falling back to the unprefixed package path when running tests inside the
/// package itself.
typedef LdSoundAssetLoader = Future<Uint8List> Function(String assetKey);
