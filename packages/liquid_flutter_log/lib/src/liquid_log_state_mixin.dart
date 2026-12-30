import 'package:flutter/widgets.dart';
import 'package:liquid_log/liquid_log.dart';

import 'liquid_log_controller.dart';
import 'liquid_log_scope.dart';

/// Adds Liquid Log helpers to a Flutter [State].
///
/// Resolve the controller through the nearest `LiquidLogScope`. [logSource]
/// defaults to the runtime type name, and every helper delegates to [logger].
///
/// ```dart
/// class CheckoutState extends State<Checkout> with LiquidLogStateMixin {
///   void pay() {
///     logInfo('Checkout started', category: 'checkout');
///   }
/// }
/// ```
mixin LiquidLogStateMixin<T extends StatefulWidget> on State<T> {
  /// The controller of the nearest `LiquidLogScope`.
  ///
  /// Throws a [FlutterError] when no scope is installed.
  LiquidLogController get liquidLog {
    final controller = LiquidLogScope.maybeOf(context);
    if (controller == null) {
      throw FlutterError(
        'LiquidLogStateMixin requires a LiquidLogScope ancestor.\n'
        'Install a LiquidLogScope above this widget before logging.',
      );
    }
    return controller;
  }

  /// The source attached to entries from this state object.
  String get logSource => runtimeType.toString();

  /// A logger for [logSource].
  LiquidLogger get logger => liquidLog.logger(logSource);

  /// Records a [LiquidLogLevel.trace] entry.
  void logTrace(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.trace(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.debug] entry.
  void logDebug(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.debug(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records an [LiquidLogLevel.info] entry.
  void logInfo(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.info(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.warning] entry.
  void logWarning(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.warning(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records an [LiquidLogLevel.error] entry.
  void logError(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.error(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records a [LiquidLogLevel.fatal] entry.
  void logFatal(
    String message, {
    String? category,
    String? action,
    String? componentType,
    String? componentId,
    String? route,
    String? value,
    Map<String, Object?>? attributes,
    Object? error,
    StackTrace? stackTrace,
  }) {
    logger.fatal(
      message,
      category: category,
      action: action,
      componentType: componentType,
      componentId: componentId,
      route: route,
      value: value,
      attributes: attributes,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Records [interaction] with a generated stable English message.
  void logInteraction(LiquidLogInteraction interaction) {
    logger.interaction(interaction);
  }
}
