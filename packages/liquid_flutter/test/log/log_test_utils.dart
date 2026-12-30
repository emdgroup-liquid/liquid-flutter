import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';

/// An [LdEventEmitter] that records every emitted event in order.
class RecordingEmitter implements LdEventEmitter {
  final List<LdInteractionEvent> events = <LdInteractionEvent>[];

  @override
  void emit(LdInteractionEvent event) {
    events.add(event);
  }
}

/// Redacts occurrences of `secret` with `***`.
class MaskingRedactor implements LiquidLogRedactor {
  const MaskingRedactor();

  @override
  String redact(String value) => value.replaceAll('secret', '***');
}

/// Prefixes every value with [marker], except the canonical redaction sentinel.
class MarkerRedactor implements LiquidLogRedactor {
  const MarkerRedactor(this.marker);

  final String marker;

  @override
  String redact(String value) => value == LiquidLogEntry.redactedValue ? value : '$marker$value';
}
