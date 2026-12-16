import 'package:liquid_log/liquid_log.dart';

/// When an instrumented text input emits interaction events.
enum LdTextInputCapture {
  /// Capture the value when it is committed by submit or blur. The default.
  committed,

  /// Capture the value on every change.
  onChange,

  /// Never capture text input values.
  off,
}

/// Controls how Liquid widgets emit interaction events.
///
/// Install it through [LdEventScope.config]. Per-component parameters such as
/// `logEvents` and `captureValue` override the corresponding global setting
/// when non-null.
class LdLogConfig {
  /// Creates a logging configuration.
  ///
  /// [logEvents] and [captureValues] default to `true`, text inputs capture
  /// committed values, and no redactor is applied beyond the scopes in the
  /// widget tree.
  const LdLogConfig({
    this.logEvents = true,
    this.captureValues = true,
    this.textInputCapture = LdTextInputCapture.committed,
    this.redactor,
  });

  /// Whether instrumented components emit interaction events.
  final bool logEvents;

  /// Whether interaction values are captured.
  final bool captureValues;

  /// The text input capture policy.
  final LdTextInputCapture textInputCapture;

  /// An optional redactor applied to resolved values and string attributes.
  final LiquidLogRedactor? redactor;

  /// Returns a copy with the given fields replaced.
  LdLogConfig copyWith({
    bool? logEvents,
    bool? captureValues,
    LdTextInputCapture? textInputCapture,
    LiquidLogRedactor? redactor,
  }) {
    return LdLogConfig(
      logEvents: logEvents ?? this.logEvents,
      captureValues: captureValues ?? this.captureValues,
      textInputCapture: textInputCapture ?? this.textInputCapture,
      redactor: redactor ?? this.redactor,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LdLogConfig &&
        other.logEvents == logEvents &&
        other.captureValues == captureValues &&
        other.textInputCapture == textInputCapture &&
        other.redactor == redactor;
  }

  @override
  int get hashCode => Object.hash(logEvents, captureValues, textInputCapture, redactor);
}
