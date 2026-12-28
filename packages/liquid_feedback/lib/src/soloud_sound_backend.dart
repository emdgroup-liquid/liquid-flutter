import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import 'sound_backend.dart';

/// Coordinates one-time lazy `SoLoud.init()` process-wide.
///
/// Calling `SoLoud.init()` again while initialized stops voices and unloads
/// sounds, so initialization is guarded and shared by every controller. The
/// engine stays initialized after a controller is disposed.
class SoLoudEngine {
  SoLoudEngine._();

  static final SoLoudEngine instance = SoLoudEngine._();

  Future<void>? _initializing;

  Future<void> ensureInitialized() {
    final soloud = SoLoud.instance;
    if (soloud.isInitialized) {
      return Future<void>.value();
    }
    final pending = _initializing;
    if (pending != null) {
      return pending;
    }
    final future = _initialize(soloud);
    _initializing = future;
    return future;
  }

  Future<void> _initialize(SoLoud soloud) async {
    try {
      await soloud.init();
    } finally {
      _initializing = null;
    }
  }
}

/// Default `flutter_soloud`-backed [LdFeedbackSoundBackend].
class SoLoudSoundBackend implements LdFeedbackSoundBackend {
  @override
  Future<void> ensureInitialized() => SoLoudEngine.instance.ensureInitialized();

  @override
  Future<LdFeedbackSoundSource> load(String key, Uint8List bytes) async {
    await ensureInitialized();
    final source = await SoLoud.instance.loadMem(
      key,
      bytes,
      autoDispose: false,
    );
    return _SoLoudSoundSource(key, source);
  }

  @override
  Future<void> play(LdFeedbackSoundSource source, double volume) async {
    final handle = source as _SoLoudSoundSource;
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) {
      return;
    }
    soloud.play(handle.audioSource, volume: volume);
  }

  @override
  Future<void> dispose(LdFeedbackSoundSource source) async {
    final handle = source as _SoLoudSoundSource;
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) {
      return;
    }
    if (soloud.isValidAudioSource(handle.audioSource)) {
      await soloud.disposeSource(handle.audioSource);
    }
  }
}

class _SoLoudSoundSource implements LdFeedbackSoundSource {
  const _SoLoudSoundSource(this.key, this.audioSource);

  final String key;
  final AudioSource audioSource;
}
