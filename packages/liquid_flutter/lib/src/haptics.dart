/// Backward-compatible re-export shim for the legacy haptics module.
///
/// New code should import `feedback/index.dart` and use `LdFeedback.emit`.
library;

export 'feedback/index.dart' show HapticsType, LdHaptics;
