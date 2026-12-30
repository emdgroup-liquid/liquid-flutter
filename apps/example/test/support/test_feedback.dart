import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class _NoopSoundSource implements LdFeedbackSoundSource {
  const _NoopSoundSource(this.key);

  final String key;
}

class FakeSoundBackend implements LdFeedbackSoundBackend {
  final List<String> loadedKeys = [];
  final List<String> playedKeys = [];

  @override
  Future<void> ensureInitialized() async {}

  @override
  Future<LdFeedbackSoundSource> load(String key, Uint8List bytes) async {
    loadedKeys.add(key);
    return _NoopSoundSource(key);
  }

  @override
  Future<void> play(LdFeedbackSoundSource source, double volume) async {
    playedKeys.add((source as _NoopSoundSource).key);
  }

  @override
  Future<void> dispose(LdFeedbackSoundSource source) async {}
}

Future<Uint8List> loadFakeFeedbackAsset(String assetKey) async => Uint8List.fromList(const [1, 2, 3, 4]);

LdFeedbackController createTestFeedbackController({FakeSoundBackend? soundBackend}) {
  return LdFeedbackController(
    soundBackend: soundBackend ?? FakeSoundBackend(),
    assetLoader: loadFakeFeedbackAsset,
  );
}

class RecordingFeedbackBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<HapticsType> haptics = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
  }
}

void setResumedLifecycle() {
  // ignore: invalid_use_of_protected_member
  TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}
