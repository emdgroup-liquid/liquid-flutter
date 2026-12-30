# liquid_feedback

Opt-in synthesized sound cues and haptic delivery for
[Liquid Flutter](https://pub.dev/packages/liquid_flutter) on top of core's
`LdFeedback` contract.

Part of the [liquid-flutter](https://github.com/emdgroup-liquid/liquid-flutter)
monorepo.

## Features

- **`LdFeedbackProvider`** — installs a composite `LdFeedbackBackend` for its
  subtree, mapping semantic `LdFeedbackEvent`s to sounds and haptics while
  delegating UI haptic events (including `buttonError`'s double-heavy pulse and
  notification direct haptics) to the ancestor core backend.
- **`LdFeedbackController`** — plain host-owned controller (not a
  `ChangeNotifier`) with mutable `soundsEnabled`, `hapticsEnabled`, `volume`,
  and `burstSpacing`; eagerly preloads all 30 WAV assets and owns their
  disposal.
- **`defaultLdFeedbackMapper`** — generic cues play a paired sound + haptic;
  UI haptic events stay haptic-only; `buttonError` plays the error sound and
  delegates the button-error haptic.
- **`LdSoundCue` / `LdHapticCue` / `LdFeedbackHandles` / `LdFeedbackMapper`** —
  generic cue vocabulary and the mapper seam for wrapping or augmenting
  behavior.
- **Process-wide SoLoud engine** — lazy one-time initialization shared across
  controllers; stays initialized after a controller is disposed.
- **Foreground-only** — all output is dropped unless the app lifecycle state is
  `resumed`; background events are never queued.
- **Burst spacing** — repeated same-cue triggers in a synchronous batch are
  staggered (45 ms by default, configurable) with paired haptics delayed
  together with each sound.
- **Failure-swallowing** — init, preload, playback, and dispose failures are
  caught and only logged with `debugPrint` in debug builds.

## Installation

```bash
flutter pub add liquid_feedback
```

Requires [liquid_flutter](https://pub.dev/packages/liquid_flutter).

## Usage

Wrap your app's subtree in `LdThemeProvider` and `LdFeedbackProvider`, keep a
controller alive for that subtree, and dispose it with the host state:

```dart
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class MyAppState extends State<MyApp> {
  late final LdFeedbackController _feedback = LdFeedbackController();

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LdThemeProvider(
      child: LdFeedbackProvider(
        controller: _feedback,
        child: const MyHomePage(),
      ),
    );
  }
}
```

Components emit semantic events through `LdFeedback.emit(context, event)`.
The controller reads its fields live, so toggling `soundsEnabled`,
`hapticsEnabled`, or `volume` takes effect immediately without rebuilds.

### Custom mapper

Pass a `mapper` to wrap or augment the default mapping:

```dart
LdFeedbackProvider(
  controller: _feedback,
  mapper: (event, handles) {
    if (event == LdFeedbackEvent.attention) {
      handles.playSound(LdSoundCue.attention);
      handles.playHaptic(LdHapticCue.heavy);
      return;
    }
    defaultLdFeedbackMapper(event, handles);
  },
  child: const MyHomePage(),
);
```

`LdFeedbackProvider` also accepts `hapticBackend:` to override the ancestor core
backend, for example for tests or a future richer haptic engine. Without an
ancestor backend it falls back to `HapticFeedbackBackend`.

## Cue catalog

`defaultLdFeedbackMapper` maps core feedback events to `liquid_feedback` cues:

| `LdFeedbackEvent` | Sound cue | Haptic cue |
| --- | --- | --- |
| `tap` | `LdSoundCue.tap` | `LdHapticCue.light` |
| `thump` | `LdSoundCue.thump` | `LdHapticCue.medium` |
| `cancel` | `LdSoundCue.cancel` | `LdHapticCue.soft` |
| `success` | `LdSoundCue.success` | `LdHapticCue.success` |
| `error` | `LdSoundCue.error` | `LdHapticCue.error` |
| `attention` | `LdSoundCue.attention` | `LdHapticCue.heavy` |
| `buttonError` | `LdSoundCue.error` | Delegated UI haptic (double-heavy) |
| Other UI haptic events | — | Delegated to the core backend |

The six sound cues (`tap`, `thump`, `cancel`, `success`, `error`, `attention`)
each have five pre-generated humanized WAV variants. Every cue is available as
`LdSoundCue.*` and `LdHapticCue.*` for custom mappers.

## Web and platform notes

- **Web bootstrap**: `flutter_soloud` needs its initializer script in
  `web/index.html`, loaded before `flutter_bootstrap.js`:

  ```html
  <script src="assets/packages/flutter_soloud/web/init_soloud.js" defer></script>
  <script src="flutter_bootstrap.js" async></script>
  ```

  The script selects the appropriate WASM build automatically. Cross-origin
  isolated pages (COOP/COEP headers) get the AudioWorklet audio thread; other
  hosts use the single-threaded fallback and work without extra headers.
- **Native platforms**: no extra setup beyond normal Flutter plugin
  registration; `flutter_soloud` bundles the audio engine for each platform.
  Haptics are delegated to the core `haptic_feedback` backend configured by
  `LdThemeProvider`.
- **iOS audio session**: `flutter_soloud` does not configure `AVAudioSession`,
  so the host app is responsible for setting its category to mix cues with
  other audio (for example `.ambient`, which also respects the silent switch,
  or `.playback` with `.mixWithOthers`). Configure it at launch before Flutter
  audio starts; the example app sets `.ambient` with `.mixWithOthers` in its
  `AppDelegate`.
- **Foreground only**: the package never plays sounds or haptics while the app
  is backgrounded (`AppLifecycleState` other than `resumed`); dropped events are
  never queued for later.
- **Assets**: the WAV assets are declared by this package and included in host
  builds automatically; no manual asset registration is required.

## Runtime test probe

Host integration tests that need to verify real playback without depending on
`flutter_soloud` directly can import `package:liquid_feedback/testing.dart`:

- `LdFeedbackRuntimeProbe.isEngineInitialized` / `activeVoiceCount` /
  `isMixerCaptureRunning` inspect the process-wide engine and capture stream.
- `LdFeedbackMixerCapture` captures master mixer PCM chunks and reports
  `hasSignal` for asserting that cues render audio or stay silent.
- `LdFeedbackController.preloadComplete` completes once eager asset preload
  finishes (failures are swallowed), so runtime tests can wait for readiness.

## Sound assets

The package ships 30 pre-generated WAV assets in `assets/sounds/` — six cues
(`tap`, `thump`, `cancel`, `success`, `error`, `attention`) × five humanized
variants, named `<cue>_<0..4>.wav`. All are 44.1 kHz mono 16-bit PCM generated
from the six-voice synth with fixed seeds per variant and the humanize defaults
`tap 0.45`, `thump 0.20`, `cancel 0.30`, `success 0.20`, `error 0.20`,
`attention 0.25`.

The assets are declared in this package's `pubspec.yaml`, so hosts receive them
transitively under `packages/liquid_feedback/assets/sounds/...`.

Runtime `lib/` contains no synthesizer code. The generator lives in dev tooling
(`tool/tap_synth.dart`, `tool/generate_sounds.dart`). Regenerate assets from the
package root:

```bash
cd packages/liquid_feedback
dart run tool/generate_sounds.dart
```

Tests pin every checked-in WAV's length and CRC32 and verify regeneration
matches byte-for-byte.

## Runtime behavior

- **Eager preload**: constructing a controller starts asynchronously loading all
  30 WAV assets through `rootBundle` + SoLoud `loadMem(..., autoDispose: false)`
  into reusable `AudioSource`s. Playback waits for in-flight preload and then
  re-checks foreground, enabled state, and disposal before playing.
- **Random variants**: each trigger picks a variant, avoiding immediate repeat
  when possible, and plays at the controller's current `volume`.
- **Haptics** play when the core theme's `feedbackConfig.hapticsEnabled` and
  the per-emit haptics flag are true, `controller.hapticsEnabled` is true, and
  the app is in the foreground. Mapper invocation is skipped entirely only when
  both sound and haptic output are effectively disabled or the app is in the
  background.
- **Dispose** is idempotent: it cancels pending burst timers, disposes loaded
  sources, and marks the controller disposed. The SoLoud engine stays
  initialized for the process.

## License

Apache-2.0. See [LICENSE](LICENSE).
