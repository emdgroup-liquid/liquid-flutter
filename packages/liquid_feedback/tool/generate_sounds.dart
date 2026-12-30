import 'dart:io';
import 'dart:typed_data';

import 'package:liquid_feedback/src/cues.dart';
import 'package:liquid_feedback/src/sound_assets.dart';

import 'tap_synth.dart';

/// Humanize amount used for each cue's generated variants.
const Map<LdSoundCue, double> ldSoundHumanizeDefaults = {
  LdSoundCue.tap: 0.45,
  LdSoundCue.thump: 0.20,
  LdSoundCue.cancel: 0.30,
  LdSoundCue.success: 0.20,
  LdSoundCue.error: 0.20,
  LdSoundCue.attention: 0.25,
};

/// Fixed seed for a cue/variant pair.
///
/// Seeds are deterministic across Dart SDKs that keep `dart:math`'s
/// `Random(seed)` algorithm stable; the checked-in WAVs and the pinned CRC/length
/// manifest in the test suite guard against accidental changes.
int ldSoundSeedFor(LdSoundCue cue, int variant) {
  return 1000 + cue.index * 100 + variant;
}

/// Generates the 16-bit mono 44.1 kHz PCM WAV bytes for [cue]/[variant].
Uint8List generateSoundWav(LdSoundCue cue, int variant) {
  final humanize = ldSoundHumanizeDefaults[cue]!;
  final seed = ldSoundSeedFor(cue, variant);
  final Float32List samples = switch (cue) {
    LdSoundCue.tap => TapSynth.synthTap(humanize: humanize, seed: seed),
    LdSoundCue.thump => TapSynth.synthThump(humanize: humanize, seed: seed),
    LdSoundCue.cancel => TapSynth.synthCancel(humanize: humanize, seed: seed),
    LdSoundCue.success => TapSynth.synthSuccess(humanize: humanize, seed: seed),
    LdSoundCue.error => TapSynth.synthError(humanize: humanize, seed: seed),
    LdSoundCue.attention => TapSynth.synthAttention(
      humanize: humanize,
      seed: seed,
    ),
  };
  return TapSynth.encodeWav(samples);
}

void main() {
  final outputDirectory = Directory(ldSoundAssetDirectory)
    ..createSync(recursive: true);
  for (final cue in LdSoundCue.values) {
    for (var variant = 0; variant < ldSoundVariantCount; variant++) {
      final fileName = ldSoundAssetFileName(cue, variant);
      final bytes = generateSoundWav(cue, variant);
      File('${outputDirectory.path}/$fileName').writeAsBytesSync(bytes);
      stdout.writeln(
        'Wrote ${outputDirectory.path}/$fileName (${bytes.length} bytes)',
      );
    }
  }
}
