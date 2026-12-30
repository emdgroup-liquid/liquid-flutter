import 'package:liquid_flutter/liquid_flutter.dart';

/// Feedback backend that records every emitted event for assertions.
class RecordingFeedbackBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<LdFeedbackConfig> configs = [];
  final List<HapticsType> haptics = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
    configs.add(config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
  }

  void clear() {
    events.clear();
    configs.clear();
    haptics.clear();
  }
}
