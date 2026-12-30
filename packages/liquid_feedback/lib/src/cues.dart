/// Generic sound cues played by `liquid_feedback`.
enum LdSoundCue {
  /// Light tap/click cue.
  tap,

  /// Medium thump/impact cue.
  thump,

  /// Soft cancellation/dismissal cue.
  cancel,

  /// Warm success bloom cue.
  success,

  /// Error/failure cue.
  error,

  /// Attention-grabbing knock cue.
  attention,
}

/// Haptic cues delivered by `liquid_feedback`.
///
/// Maps 1:1 to [HapticsType] from `haptic_feedback` (re-exported by
/// `liquid_flutter`).
enum LdHapticCue {
  /// Light impact.
  light,

  /// Medium impact.
  medium,

  /// Heavy impact.
  heavy,

  /// Soft impact.
  soft,

  /// Rigid impact.
  rigid,

  /// Selection change.
  selection,

  /// Success notification.
  success,

  /// Warning notification.
  warning,

  /// Error notification.
  error,
}
