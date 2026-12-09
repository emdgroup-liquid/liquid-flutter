import 'package:liquid_log/liquid_log.dart';

/// A structured, semantic interaction emitted by an instrumented Liquid widget.
///
/// [LdInteractionEvent] is the transport type between [LdEventScope] and a
/// logging implementation such as `liquid_flutter_log`'s controller. It never
/// retains raw widget values: [value] is the already-resolved string form.
class LdInteractionEvent {
  /// Creates an interaction event with an unmodifiable copy of [attributes].
  LdInteractionEvent({
    required this.action,
    required this.componentType,
    this.componentId,
    this.category = 'interaction',
    this.route,
    this.value,
    Map<String, Object?> attributes = const {},
    this.level = LiquidLogLevel.info,
    this.error,
    this.stackTrace,
  }) : attributes = Map.unmodifiable(attributes);

  /// The action that occurred, such as `pressed`, `changed`, or `selected`.
  final String action;

  /// The component type, such as `button` or `appBarAction`.
  final String componentType;

  /// The stable Component Identity, or `null` when the event was not emitted.
  final String? componentId;

  /// The event category. Interaction events default to `interaction`.
  final String category;

  /// The route associated with the interaction, if any.
  final String? route;

  /// The resolved string value associated with the interaction, if any.
  final String? value;

  /// Structured extras, exposed as an immutable map.
  final Map<String, Object?> attributes;

  /// The severity used when the event becomes a log entry.
  final LiquidLogLevel level;

  /// The failure that produced this event, if any.
  ///
  /// Retained for in-process use only; consumers should not serialize the
  /// object itself. Interaction events without a failure leave this `null`.
  final Object? error;

  /// The stack trace belonging to [error], when the source provides one.
  final StackTrace? stackTrace;
}
