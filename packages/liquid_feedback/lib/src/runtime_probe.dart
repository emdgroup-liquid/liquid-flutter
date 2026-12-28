import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// Read-only probes for the process-wide SoLoud engine used by
/// `liquid_feedback`.
abstract final class LdFeedbackRuntimeProbe {
  /// Whether the shared SoLoud engine has been initialized.
  static bool get isEngineInitialized => SoLoud.instance.isInitialized;

  /// Number of active voices, or `0` when the engine is not initialized.
  static int get activeVoiceCount =>
      SoLoud.instance.isInitialized ? SoLoud.instance.getActiveVoiceCount() : 0;

  /// Whether the SoLoud master mixer output capture stream is running.
  static bool get isMixerCaptureRunning =>
      SoLoud.instance.isInitialized && SoLoud.instance.isMixerOutputStreamRunning;
}

/// Captures the real SoLoud master mixer output and reports whether any
/// non-silent PCM sample was rendered.
///
/// Intended for runtime/integration tests; call [start] before an action, then
/// [stop] and check [hasSignal].
class LdFeedbackMixerCapture {
  /// Raw PCM chunks captured since [start].
  final List<Uint8List> chunks = [];

  StreamSubscription<Uint8List>? _subscription;

  /// Starts accumulating mixer output chunks.
  void start() {
    chunks.clear();
    _subscription = SoLoud.instance
        .startMixerOutputStream(chunkPCMFrames: 2048)
        .listen(chunks.add);
  }

  /// Stops capture and stops the mixer output stream if it is running.
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    if (SoLoud.instance.isMixerOutputStreamRunning) {
      SoLoud.instance.stopMixerOutputStream();
    }
  }

  /// Whether any captured chunk contains a sample above the silence threshold.
  bool get hasSignal {
    for (final chunk in chunks) {
      if (chunk.length < 4) {
        continue;
      }
      final data = ByteData.sublistView(chunk);
      for (var offset = 0; offset + 3 < chunk.length; offset += 4) {
        final sample = data.getFloat32(offset, Endian.little);
        if (sample.abs() > 1e-4) {
          return true;
        }
      }
    }
    return false;
  }
}
