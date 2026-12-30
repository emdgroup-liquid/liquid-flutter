import 'cues.dart';

/// Number of humanized WAV variants checked in per sound cue.
const int ldSoundVariantCount = 5;

/// Package-relative asset directory containing the WAV files.
const String ldSoundAssetDirectory = 'assets/sounds';

/// File name of a generated WAV asset, e.g. `tap_0.wav`.
String ldSoundAssetFileName(LdSoundCue cue, int variant) {
  return '${cue.name}_$variant.wav';
}

/// Asset bundle key used by hosts for assets declared in this package.
String ldSoundAssetPackageKey(LdSoundCue cue, int variant) {
  return 'packages/liquid_feedback/$ldSoundAssetDirectory/${ldSoundAssetFileName(cue, variant)}';
}
