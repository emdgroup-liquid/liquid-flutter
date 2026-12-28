import 'package:liquid_flutter/liquid_flutter.dart';

class RecordingFeedbackBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<LdFeedbackConfig> eventConfigs = [];
  final List<HapticsType> haptics = [];
  final List<LdFeedbackConfig> hapticConfigs = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
    eventConfigs.add(config);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
    hapticConfigs.add(config);
  }

  void clear() {
    events.clear();
    eventConfigs.clear();
    haptics.clear();
    hapticConfigs.clear();
  }
}
