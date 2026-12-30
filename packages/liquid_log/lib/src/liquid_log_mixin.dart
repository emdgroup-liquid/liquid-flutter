import 'liquid_log_core.dart';
import 'liquid_log_interaction.dart';

/// Adds Liquid Log helpers to plain Dart classes.
///
/// Implementers supply a [liquidLog] instance. The default [logSource] is the
/// runtime type name, and [logger] creates a named logger on first use.
///
/// ```dart
/// class ImportJob with LiquidLogMixin {
///   ImportJob(this.liquidLog);
///
///   @override
///   final LiquidLog liquidLog;
/// }
/// ```
mixin LiquidLogMixin {
  /// The log that receives entries from this object.
  LiquidLog get liquidLog;

  /// The source attached to entries from this object.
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
