/// Semantic feedback events emitted by Liquid components.
///
/// The first six values are generic cues that a feedback backend may map to
/// both sound and haptics. The remaining values are UI-specific haptic events
/// preserved from the original haptics layer.
enum LdFeedbackEvent {
  /// Generic light tap cue.
  tap,

  /// Generic medium thump cue.
  thump,

  /// Generic cancellation cue.
  cancel,

  /// Generic success cue.
  success,

  /// Generic error cue.
  error,

  /// Generic attention-grabbing cue.
  attention,

  /// Primary button tap; preserves the heavier long-press context menu feel.
  buttonTap,

  /// Button error cue; backends expand this to a double-heavy pulse.
  buttonError,

  /// Selection change in toggles, lists, or pickers.
  selection,

  /// Tab indicator dragged across a tab boundary.
  indicatorDrag,

  /// Slider drag started.
  sliderStart,

  /// Slider value changed during a drag.
  sliderDrag,

  /// Slider crossed a threshold during a drag.
  sliderThresholdReached,

  /// Slider drag completed.
  sliderComplete,
}
