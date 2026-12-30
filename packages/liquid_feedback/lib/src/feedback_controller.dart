import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

import 'cues.dart';
import 'mapper.dart';
import 'soloud_sound_backend.dart';
import 'sound_assets.dart';
import 'sound_backend.dart';

part 'provider.dart';

/// Host-owned controller for `liquid_feedback`.
///
/// Deliberately a plain class rather than a [ChangeNotifier]: toggles and
/// volume are mutable fields read live by the backend, so changing them never
/// triggers widget rebuilds. The host creates and disposes one controller per
/// feedback scope.
class LdFeedbackController {
  /// Creates a controller and immediately starts asynchronously preloading all
  /// 30 generated WAV assets.
  LdFeedbackController({
    this.soundsEnabled = true,
    this.hapticsEnabled = true,
    double volume = 1.0,
    this.burstSpacing = const Duration(milliseconds: 45),
    LdFeedbackSoundBackend? soundBackend,
    LdSoundAssetLoader? assetLoader,
  }) : _volume = volume.clamp(0.0, 1.0).toDouble(),
       _backend = soundBackend ?? SoLoudSoundBackend(),
       _assetLoader = assetLoader ?? _loadDefaultAsset {
    _preloadFuture = _preload();
  }

  /// Whether sound cues are played. Read live.
  bool soundsEnabled;

  /// Whether haptic cues and delegated UI haptics are played. Read live.
  ///
  /// Core theme `feedbackConfig.hapticsEnabled` and per-emit flags still apply
  /// on top of this.
  bool hapticsEnabled;

  /// Spacing between repeated same-cue triggers in a synchronous batch.
  Duration burstSpacing;

  double _volume;

  /// Playback volume in the range `0..1`. Only affects sound playback.
  double get volume => _volume;

  set volume(double value) {
    _volume = value.clamp(0.0, 1.0).toDouble();
  }

  final LdFeedbackSoundBackend _backend;
  final LdSoundAssetLoader _assetLoader;
  final math.Random _random = math.Random();
  final Map<String, LdFeedbackSoundSource> _sources = {};
  final Map<LdSoundCue, int> _lastVariant = {};
  final Map<LdSoundCue, _BurstState> _burstStates = {};
  final Set<Timer> _pendingTimers = {};

  late final Future<void> _preloadFuture;
  bool _disposed = false;

  /// Completes when the eager asset preload started at construction finishes.
  ///
  /// Individual asset or engine failures are swallowed during preload, so this
  /// future still completes on failure. Hosts and integration tests can await
  /// it to wait for sound cues to become playable.
  Future<void> get preloadComplete => _preloadFuture;

  bool get _isForeground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  bool get _canPlaySound => !_disposed && soundsEnabled && _isForeground;

  bool _canPlayHaptics(LdFeedbackConfig config) {
    return !_disposed &&
        hapticsEnabled &&
        config.hapticsEnabled &&
        _isForeground;
  }

  /// Disposes loaded sound sources and cancels pending burst timers.
  ///
  /// Idempotent. The process-wide SoLoud engine stays initialized.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
    for (final state in _burstStates.values) {
      state.resetTimer?.cancel();
    }
    _burstStates.clear();
    final sources = _sources.values.toList(growable: false);
    _sources.clear();
    _lastVariant.clear();
    for (final source in sources) {
      unawaited(_disposeSource(source));
    }
  }

  Future<void> _preload() async {
    try {
      await _backend.ensureInitialized();
    } catch (error, stackTrace) {
      _debugLog('failed to initialize sound engine', error, stackTrace);
      return;
    }
    if (_disposed) {
      return;
    }
    for (final cue in LdSoundCue.values) {
      for (var variant = 0; variant < ldSoundVariantCount; variant++) {
        if (_disposed) {
          return;
        }
        final fileName = ldSoundAssetFileName(cue, variant);
        final assetKey = ldSoundAssetPackageKey(cue, variant);
        try {
          final bytes = await _assetLoader(assetKey);
          if (_disposed) {
            return;
          }
          final source = await _backend.load(fileName, bytes);
          if (_disposed) {
            await _disposeSource(source);
            return;
          }
          _sources[fileName] = source;
        } catch (error, stackTrace) {
          _debugLog('failed to preload $fileName', error, stackTrace);
        }
      }
    }
  }

  Future<void> _disposeSource(LdFeedbackSoundSource source) async {
    try {
      await _backend.dispose(source);
    } catch (error, stackTrace) {
      _debugLog('failed to dispose sound source', error, stackTrace);
    }
  }

  void _dispatch({
    required LdFeedbackConfig config,
    required List<_Action> actions,
    required LdFeedbackBackend hapticBackend,
  }) {
    if (_disposed) {
      return;
    }

    unawaited(
      _executeActions(
        config: config,
        actions: actions,
        hapticBackend: hapticBackend,
      ),
    );
  }

  Duration _reserveBurstDelay(LdSoundCue cue) {
    final spacing = burstSpacing;
    if (spacing <= Duration.zero) {
      return Duration.zero;
    }
    final state = _burstStates.putIfAbsent(cue, _BurstState.new);
    final delay = spacing * state.nextIndex;
    state.nextIndex++;
    state.resetTimer?.cancel();
    state.resetTimer = Timer(spacing, () {
      state.resetTimer = null;
      if (identical(_burstStates[cue], state)) {
        _burstStates.remove(cue);
      }
    });
    return delay;
  }

  Future<void> _executeActions({
    required LdFeedbackConfig config,
    required List<_Action> actions,
    required LdFeedbackBackend hapticBackend,
  }) async {
    if (_disposed) {
      return;
    }
    if (actions.any((action) => action is _SoundAction)) {
      await _preloadFuture;
      if (_disposed) {
        return;
      }
    }

    // Burst offsets are reserved only after preload is ready. Reserving at
    // emit time collapses spacing when a slow preload resumes all delayed
    // callbacks together.
    var delay = Duration.zero;
    if (_canPlaySound) {
      for (final action in actions) {
        if (action is _SoundAction) {
          delay = _reserveBurstDelay(action.cue);
          break;
        }
      }
    }

    if (delay > Duration.zero) {
      late final Timer timer;
      timer = Timer(delay, () {
        _pendingTimers.remove(timer);
        if (_disposed) {
          return;
        }
        unawaited(
          _runActions(
            config: config,
            actions: actions,
            hapticBackend: hapticBackend,
          ),
        );
      });
      _pendingTimers.add(timer);
      return;
    }

    await _runActions(
      config: config,
      actions: actions,
      hapticBackend: hapticBackend,
    );
  }

  Future<void> _runActions({
    required LdFeedbackConfig config,
    required List<_Action> actions,
    required LdFeedbackBackend hapticBackend,
  }) async {
    if (_disposed) {
      return;
    }
    for (final action in actions) {
      if (_disposed) {
        return;
      }
      switch (action) {
        case _SoundAction(:final cue):
          if (!_canPlaySound) {
            continue;
          }
          await _playSound(cue);
        case _HapticAction(:final cue):
          if (!_canPlayHaptics(config)) {
            continue;
          }
          await _playHapticCue(cue, config, hapticBackend);
        case _UiEventAction(:final event):
          if (!_canPlayHaptics(config)) {
            continue;
          }
          await _playUiEvent(event, config, hapticBackend);
      }
    }
  }

  Future<void> _playSound(LdSoundCue cue) async {
    if (!_canPlaySound) {
      return;
    }
    final available = <int>[];
    for (var variant = 0; variant < ldSoundVariantCount; variant++) {
      if (_sources.containsKey(ldSoundAssetFileName(cue, variant))) {
        available.add(variant);
      }
    }
    if (available.isEmpty) {
      return;
    }

    final last = _lastVariant[cue];
    final alternatives = available.where((variant) => variant != last).toList();
    final pool = alternatives.isNotEmpty ? alternatives : available;
    final variant = pool[_random.nextInt(pool.length)];
    _lastVariant[cue] = variant;

    final source = _sources[ldSoundAssetFileName(cue, variant)];
    if (source == null) {
      return;
    }
    final currentVolume = _volume;
    try {
      await _backend.play(source, currentVolume);
    } catch (error, stackTrace) {
      _debugLog('failed to play sound ${cue.name}', error, stackTrace);
    }
  }

  Future<void> _playHapticCue(
    LdHapticCue cue,
    LdFeedbackConfig config,
    LdFeedbackBackend backend,
  ) async {
    try {
      await backend.playHaptic(_toHapticsType(cue), config);
    } catch (error, stackTrace) {
      _debugLog('failed to play haptic ${cue.name}', error, stackTrace);
    }
  }

  Future<void> _playUiEvent(
    LdFeedbackEvent event,
    LdFeedbackConfig config,
    LdFeedbackBackend backend,
  ) async {
    try {
      await backend.play(event, config);
    } catch (error, stackTrace) {
      _debugLog('failed to play UI feedback $event', error, stackTrace);
    }
  }

  Future<void> _playHapticPrimitive(
    HapticsType type,
    LdFeedbackConfig config,
    LdFeedbackBackend backend,
  ) async {
    if (!_canPlayHaptics(config)) {
      return;
    }
    try {
      await backend.playHaptic(type, config);
    } catch (error, stackTrace) {
      _debugLog('failed to play haptic $type', error, stackTrace);
    }
  }

  void _debugLog(String message, Object error, StackTrace stackTrace) {
    if (kDebugMode) {
      debugPrint('LdFeedback: $message: $error\n$stackTrace');
    }
  }
}

class _BurstState {
  int nextIndex = 0;
  Timer? resetTimer;
}

sealed class _Action {
  const _Action();
}

final class _SoundAction extends _Action {
  const _SoundAction(this.cue);

  final LdSoundCue cue;
}

final class _HapticAction extends _Action {
  const _HapticAction(this.cue);

  final LdHapticCue cue;
}

final class _UiEventAction extends _Action {
  const _UiEventAction(this.event);

  final LdFeedbackEvent event;
}

HapticsType _toHapticsType(LdHapticCue cue) {
  return switch (cue) {
    LdHapticCue.light => HapticsType.light,
    LdHapticCue.medium => HapticsType.medium,
    LdHapticCue.heavy => HapticsType.heavy,
    LdHapticCue.soft => HapticsType.soft,
    LdHapticCue.rigid => HapticsType.rigid,
    LdHapticCue.selection => HapticsType.selection,
    LdHapticCue.success => HapticsType.success,
    LdHapticCue.warning => HapticsType.warning,
    LdHapticCue.error => HapticsType.error,
  };
}

Future<Uint8List> _loadDefaultAsset(String assetKey) async {
  final primary = await _tryLoadBundle(assetKey);
  if (primary != null) {
    return primary;
  }
  final fallbackKey = assetKey.startsWith('packages/liquid_feedback/')
      ? assetKey.substring('packages/liquid_feedback/'.length)
      : assetKey;
  final fallback = await _tryLoadBundle(fallbackKey);
  if (fallback != null) {
    return fallback;
  }
  throw FlutterError('liquid_feedback: unable to load sound asset $assetKey');
}

Future<Uint8List?> _tryLoadBundle(String assetKey) async {
  try {
    final data = await rootBundle.load(assetKey);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}
