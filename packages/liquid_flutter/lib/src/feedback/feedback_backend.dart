import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:haptic_feedback/haptic_feedback.dart';

import '../theme/platform.dart';
import 'feedback_config.dart';
import 'feedback_event.dart';

/// Backend that delivers [LdFeedbackEvent]s.
abstract interface class LdFeedbackBackend {
  /// Plays a semantic [event] respecting [config].
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config);

  /// Plays a direct [HapticsType] primitive, bypassing any event-to-cue
  /// mapping.
  ///
  /// Used by notifications and by opt-in sound packages delegating haptic
  /// cues back to the core backend.
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config);
}

/// Default backend using the `haptic_feedback` plugin.
///
/// Platform gating uses [LdPlatform] from the theme (or the current target
/// platform when no explicit [platform] is supplied) instead of `dart:io`.
class HapticFeedbackBackend implements LdFeedbackBackend {
  static const Duration _buttonErrorPulseGap = Duration(milliseconds: 200);

  /// Platform used to gate haptic output. Defaults to the current target
  /// platform when omitted.
  final LdPlatform? platform;

  const HapticFeedbackBackend({this.platform});

  LdPlatform get _effectivePlatform => platform ?? _resolvePlatform();

  static LdPlatform _resolvePlatform() {
    return switch ((kIsWeb || kIsWasm, defaultTargetPlatform)) {
      (false, TargetPlatform.android) => LdPlatform.android,
      (false, TargetPlatform.iOS) => LdPlatform.ios,
      (false, TargetPlatform.macOS) => LdPlatform.macos,
      (false, TargetPlatform.linux) => LdPlatform.linux,
      (false, TargetPlatform.windows) => LdPlatform.windows,
      (true, TargetPlatform.android) => LdPlatform.webAndroid,
      (true, TargetPlatform.iOS) => LdPlatform.webIOS,
      (true, TargetPlatform.macOS) => LdPlatform.webMacOS,
      (true, TargetPlatform.windows) => LdPlatform.webWindows,
      (true, TargetPlatform.linux) => LdPlatform.webLinux,
      _ => LdPlatform.webUnknown,
    };
  }

  bool get _platformSupportsHaptics {
    return switch (_effectivePlatform) {
      LdPlatform.android || LdPlatform.ios => true,
      _ => false,
    };
  }

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    if (!config.hapticsEnabled || !_platformSupportsHaptics) {
      return;
    }

    if (event == LdFeedbackEvent.buttonError) {
      await playHaptic(HapticsType.heavy, config);
      await Future<void>.delayed(_buttonErrorPulseGap);
      await playHaptic(HapticsType.heavy, config);
      return;
    }

    await playHaptic(_hapticsTypeFor(event), config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    if (!config.hapticsEnabled || !_platformSupportsHaptics) {
      return;
    }

    await Haptics.vibrate(type);
  }

  HapticsType _hapticsTypeFor(LdFeedbackEvent event) {
    return switch (event) {
      LdFeedbackEvent.tap => HapticsType.light,
      LdFeedbackEvent.thump => HapticsType.medium,
      LdFeedbackEvent.cancel => HapticsType.soft,
      LdFeedbackEvent.success => HapticsType.success,
      LdFeedbackEvent.error => HapticsType.error,
      LdFeedbackEvent.attention => HapticsType.heavy,
      LdFeedbackEvent.buttonTap => HapticsType.heavy,
      LdFeedbackEvent.buttonError => HapticsType.heavy,
      LdFeedbackEvent.selection => HapticsType.selection,
      LdFeedbackEvent.indicatorDrag => HapticsType.selection,
      LdFeedbackEvent.sliderStart => HapticsType.medium,
      LdFeedbackEvent.sliderDrag => HapticsType.selection,
      LdFeedbackEvent.sliderThresholdReached => HapticsType.selection,
      LdFeedbackEvent.sliderComplete => HapticsType.heavy,
    };
  }
}

/// No-op backend for tests and explicit feedback opt-out.
class NullFeedbackBackend implements LdFeedbackBackend {
  const NullFeedbackBackend();

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {}

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {}
}
