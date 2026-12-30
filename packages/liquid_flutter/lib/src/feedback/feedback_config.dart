/// Configuration for feedback delivery.
class LdFeedbackConfig {
  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  const LdFeedbackConfig({this.hapticsEnabled = true});

  LdFeedbackConfig copyWith({bool? hapticsEnabled}) {
    return LdFeedbackConfig(
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is LdFeedbackConfig && other.hapticsEnabled == hapticsEnabled;
  }

  @override
  int get hashCode => hapticsEnabled.hashCode;

  @override
  String toString() => 'LdFeedbackConfig(hapticsEnabled: $hapticsEnabled)';
}
