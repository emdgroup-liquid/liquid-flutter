import 'package:flutter/widgets.dart';

import 'ld_interaction_event.dart';
import 'ld_log_config.dart';

/// Receives [LdInteractionEvent]s from instrumented Liquid widgets.
///
/// Implement this to forward events to a logging backend. The transport is
/// provided through [LdEventScope]; there is no global mutable event channel.
abstract interface class LdEventEmitter {
  /// Emits [event] to the backing log.
  void emit(LdInteractionEvent event);
}

/// Provides interaction event transport and configuration to a widget subtree.
///
/// Instrumented Liquid components look up the nearest scope when the user
/// activates them. Without a scope they do nothing. Install the scope through
/// `liquid_flutter_log`'s `LiquidLogScope`, or directly in tests.
class LdEventScope extends InheritedWidget {
  /// Creates an event scope.
  ///
  /// When [emitter] is `null`, emission is disabled for the subtree.
  const LdEventScope({
    super.key,
    this.emitter,
    this.config = const LdLogConfig(),
    required super.child,
  });

  /// The emitter that receives interaction events, or `null` to disable them.
  final LdEventEmitter? emitter;

  /// The configuration applied to events in this subtree.
  final LdLogConfig config;

  /// The nearest event scope, or `null` when logging is not installed.
  static LdEventScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<LdEventScope>();

  /// Emits [event] through the nearest scope.
  ///
  /// Returns [event] when it was emitted, or `null` when no scope or emitter is
  /// present. This is the low-level transport; use `LdLog.interaction` when
  /// identity, configuration, and redaction should be resolved automatically.
  static LdInteractionEvent? emit(
    BuildContext context,
    LdInteractionEvent event,
  ) {
    final emitter = maybeOf(context)?.emitter;
    if (emitter == null) {
      return null;
    }
    emitter.emit(event);
    return event;
  }

  @override
  bool updateShouldNotify(LdEventScope oldWidget) {
    return emitter != oldWidget.emitter || config != oldWidget.config;
  }
}
