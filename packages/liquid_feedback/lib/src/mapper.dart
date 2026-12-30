import 'package:liquid_flutter/liquid_flutter.dart';

import 'cues.dart';

/// Maps a semantic feedback [event] to sound and haptic cue actions.
typedef LdFeedbackMapper =
    void Function(LdFeedbackEvent event, LdFeedbackHandles handles);

/// Actions available to an [LdFeedbackMapper] for one emitted event.
class LdFeedbackHandles {
  /// Creates handles around the supplied action callbacks.
  const LdFeedbackHandles({
    required void Function(LdSoundCue cue) onSound,
    required void Function(LdHapticCue cue) onHaptic,
    required void Function(LdFeedbackEvent event) onUiEvent,
  }) : _onSound = onSound,
       _onHaptic = onHaptic,
       _onUiEvent = onUiEvent;

  final void Function(LdSoundCue cue) _onSound;
  final void Function(LdHapticCue cue) _onHaptic;
  final void Function(LdFeedbackEvent event) _onUiEvent;

  /// Plays a synthesized sound cue through the controller's sound engine.
  ///
  /// Respects `soundsEnabled`, volume, foreground gating, and burst spacing.
  void playSound(LdSoundCue cue) => _onSound(cue);

  /// Plays a haptic cue by mapping it to `HapticsType` and delegating to the
  /// core feedback backend.
  ///
  /// Respects the core [LdFeedbackConfig], the per-emit haptics flag, the
  /// controller's `hapticsEnabled`, and foreground gating.
  void playHaptic(LdHapticCue cue) => _onHaptic(cue);

  /// Delegates the UI haptic [event] to the core feedback backend so its
  /// built-in mappings (for example `buttonError`'s double-heavy pulse) are
  /// preserved.
  void playUiEvent(LdFeedbackEvent event) => _onUiEvent(event);
}

/// Default sound + haptic mapping for `liquid_feedback`.
///
/// Generic cues play a paired sound and haptic. UI haptic events are
/// haptic-only and delegated to the core backend. `buttonError` plays the
/// error sound and delegates the UI event so the core double-heavy haptic is
/// preserved.
void defaultLdFeedbackMapper(LdFeedbackEvent event, LdFeedbackHandles handles) {
  switch (event) {
    case LdFeedbackEvent.tap:
      handles.playSound(LdSoundCue.tap);
      handles.playHaptic(LdHapticCue.light);
    case LdFeedbackEvent.thump:
      handles.playSound(LdSoundCue.thump);
      handles.playHaptic(LdHapticCue.medium);
    case LdFeedbackEvent.cancel:
      handles.playSound(LdSoundCue.cancel);
      handles.playHaptic(LdHapticCue.soft);
    case LdFeedbackEvent.success:
      handles.playSound(LdSoundCue.success);
      handles.playHaptic(LdHapticCue.success);
    case LdFeedbackEvent.error:
      handles.playSound(LdSoundCue.error);
      handles.playHaptic(LdHapticCue.error);
    case LdFeedbackEvent.attention:
      handles.playSound(LdSoundCue.attention);
      handles.playHaptic(LdHapticCue.heavy);
    case LdFeedbackEvent.buttonTap:
    case LdFeedbackEvent.selection:
    case LdFeedbackEvent.indicatorDrag:
    case LdFeedbackEvent.sliderStart:
    case LdFeedbackEvent.sliderDrag:
    case LdFeedbackEvent.sliderThresholdReached:
    case LdFeedbackEvent.sliderComplete:
      handles.playUiEvent(event);
    case LdFeedbackEvent.buttonError:
      handles.playSound(LdSoundCue.error);
      handles.playUiEvent(LdFeedbackEvent.buttonError);
  }
}
