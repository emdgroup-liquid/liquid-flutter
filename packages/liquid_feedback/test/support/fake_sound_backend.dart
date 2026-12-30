import 'dart:async';
import 'dart:typed_data';

import 'package:liquid_feedback/liquid_feedback.dart';

class FakeSoundSource implements LdFeedbackSoundSource {
  FakeSoundSource(this.key);

  final String key;
}

class FakeSoundBackend implements LdFeedbackSoundBackend {
  int initCalls = 0;
  final List<String> loadCalls = [];
  final List<String> loadedKeys = [];
  final Map<String, int> loadedByteLengths = {};
  final List<String> playedKeys = [];
  final List<double> playedVolumes = [];
  final List<String> disposedKeys = [];

  bool failInit = false;
  bool failLoad = false;
  bool failPlay = false;
  bool failDispose = false;

  Completer<void>? initGate;
  Completer<void>? loadStarted;
  Completer<void>? loadGate;
  String? loadGateKey;

  @override
  Future<void> ensureInitialized() async {
    initCalls++;
    final gate = initGate;
    if (gate != null) {
      await gate.future;
    }
    if (failInit) {
      throw StateError('fake init failure');
    }
  }

  @override
  Future<LdFeedbackSoundSource> load(String key, Uint8List bytes) async {
    loadCalls.add(key);
    final gate = loadGate;
    if (gate != null && (loadGateKey == null || loadGateKey == key)) {
      loadStarted?.complete();
      await gate.future;
    }
    if (failLoad) {
      throw StateError('fake load failure');
    }
    loadedKeys.add(key);
    loadedByteLengths[key] = bytes.length;
    return FakeSoundSource(key);
  }

  @override
  Future<void> play(LdFeedbackSoundSource source, double volume) async {
    final key = (source as FakeSoundSource).key;
    playedKeys.add(key);
    playedVolumes.add(volume);
    if (failPlay) {
      throw StateError('fake play failure');
    }
  }

  @override
  Future<void> dispose(LdFeedbackSoundSource source) async {
    disposedKeys.add((source as FakeSoundSource).key);
    if (failDispose) {
      throw StateError('fake dispose failure');
    }
  }
}

class FakeAssetLoader {
  final List<String> loadedAssetKeys = [];
  final Set<String> failingFileNames = {};
  bool failAll = false;

  Future<Uint8List> call(String assetKey) async {
    loadedAssetKeys.add(assetKey);
    final fileName = assetKey.split('/').last;
    if (failAll || failingFileNames.contains(fileName)) {
      throw StateError('fake asset failure for $assetKey');
    }
    return Uint8List.fromList([1, 2, 3, 4]);
  }
}
