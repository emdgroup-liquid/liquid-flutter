import 'package:flutter/widgets.dart';
import 'package:liquid_log/liquid_log.dart';

import 'ld_event_identity_scope.dart';
import 'ld_event_scope.dart';
import 'ld_interaction_event.dart';
import 'ld_log_config.dart';
import 'ld_redaction_scope.dart';

/// Resolves Component Identity, values, redaction, and interaction emission.
///
/// All helpers are no-ops outside an [LdEventScope] where logging is not
/// installed, so adopting Liquid components does not require logging setup.
abstract final class LdLog {
  /// The single redaction sentinel used by the Liquid Log core.
  static const String redactedValue = LiquidLogEntry.redactedValue;

  /// The configuration of the nearest event scope.
  ///
  /// Returns a default [LdLogConfig] when no [LdEventScope] is present.
  static LdLogConfig configOf(BuildContext context) {
    return LdEventScope.maybeOf(context)?.config ?? const LdLogConfig();
  }

  /// Resolves the Component Identity for a component.
  ///
  /// Precedence is explicit [eventKey], a public `ValueKey<String>` in
  /// [widgetKey], then the nearest [LdEventIdentityScope]. Empty strings are
  /// treated as absent. Returns `null` when the component has no stable
  /// identity and should be skipped.
  static String? resolveIdentity(
    BuildContext context, {
    String? eventKey,
    Key? widgetKey,
  }) {
    if (_isIdentity(eventKey)) {
      return eventKey;
    }
    if (widgetKey is ValueKey<String> && _isIdentity(widgetKey.value)) {
      return widgetKey.value;
    }
    return LdEventIdentityScope.maybeIdOf(context);
  }

  /// The key of the nearest ancestor widget of type [T], if any.
  ///
  /// Generated public wrappers do not always forward their key to the private
  /// widget that resolves Component Identity. Reading the public wrapper's key
  /// from the ancestor tree keeps identity resolution working without using
  /// tree paths, labels, or private keys.
  static Key? ancestorWidgetKey<T extends Widget>(BuildContext context) {
    return context.findAncestorWidgetOfExactType<T>()?.key;
  }

  /// Resolves the string value for an interaction.
  ///
  /// Returns `null` when value capture is disabled. Sensitive values and values
  /// inside an [LdRedactionScope] resolve to [redactedValue]. Otherwise
  /// [rawValue] is converted with `toString()` and passed through the configured
  /// redactor. The raw object is never retained.
  static String? resolveValue(
    BuildContext context,
    Object? rawValue, {
    bool? captureValue,
    bool sensitive = false,
  }) {
    if (rawValue == null) {
      return null;
    }

    final config = configOf(context);
    final capture = captureValue;
    if (capture == false || !config.captureValues) {
      return null;
    }

    if (sensitive || LdRedactionScope.isRedacted(context)) {
      return redactedValue;
    }

    final text = rawValue.toString();
    if (text == redactedValue) {
      return text;
    }

    final redactor = config.redactor;
    return redactor == null ? text : redactor.redact(text);
  }

  /// Emits a semantic interaction through the nearest [LdEventScope].
  ///
  /// The method returns without touching the widget tree when no event scope is
  /// installed. It also returns without emitting when logging is disabled or
  /// when the event has no stable identity. Configuration and redaction are
  /// resolved before the event is constructed. [route] defaults to the
  /// enclosing modal route name. [category] defaults to `interaction`; use
  /// `navigation` for semantic navigation events such as modal or master-detail
  /// transitions. [error] and [stackTrace] carry failure context
  /// for events that represent an outcome, such as a failed submit action.
  static void interaction(
    BuildContext context, {
    required String action,
    required String componentType,
    String? eventKey,
    Key? widgetKey,
    String? value,
    Map<String, Object?>? attributes,
    bool? logEvents,
    bool? captureValue,
    bool sensitive = false,
    LiquidLogLevel? level,
    String? route,
    String? category,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final scope = LdEventScope.maybeOf(context);
    final emitter = scope?.emitter;
    if (scope == null || emitter == null) {
      return;
    }

    final config = scope.config;
    if (!(logEvents ?? config.logEvents)) {
      return;
    }

    final identity = resolveIdentity(
      context,
      eventKey: eventKey,
      widgetKey: widgetKey,
    );
    if (identity == null) {
      return;
    }

    emitter.emit(
      LdInteractionEvent(
        action: action,
        componentType: componentType,
        componentId: identity,
        category: category ?? 'interaction',
        route: route ?? ModalRoute.of(context)?.settings.name,
        value: resolveValue(
          context,
          value,
          captureValue: captureValue,
          sensitive: sensitive,
        ),
        attributes: _resolveAttributes(config, attributes),
        level: level ?? LiquidLogLevel.info,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }

  static bool _isIdentity(String? identity) => identity != null && identity.isNotEmpty;

  static Map<String, Object?> _resolveAttributes(
    LdLogConfig config,
    Map<String, Object?>? attributes,
  ) {
    if (attributes == null || attributes.isEmpty) {
      return const {};
    }

    final redactor = config.redactor;
    if (redactor == null) {
      return attributes;
    }

    return {
      for (final attribute in attributes.entries) attribute.key: _redactAttribute(redactor, attribute.value),
    };
  }

  static Object? _redactAttribute(LiquidLogRedactor redactor, Object? value) {
    if (value is String) {
      return _redact(redactor, value);
    }
    if (value == null) {
      return null;
    }
    final text = value.toString();
    final redacted = _redact(redactor, text);
    return redacted == text ? value : redacted;
  }

  static String _redact(LiquidLogRedactor redactor, String value) {
    return value == redactedValue ? value : redactor.redact(value);
  }
}
