/// Runtime test probes for hosts of `liquid_feedback`.
///
/// Exposes read-only inspection of the process-wide SoLoud engine and master
/// mixer capture for integration tests, so host apps do not need a direct
/// `flutter_soloud` dependency. Production code should not need this library.
library;

export 'src/runtime_probe.dart';
