import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';

import 'liquid_log_controller.dart';

/// Installs Liquid Log for a widget subtree.
///
/// The scope adapts a [LiquidLogController] to the lightweight `LdEventScope`
/// used by instrumented Liquid components. It adds inherited widgets only: there
/// is no visual change, no global mutable event transport, and no automatic
/// overlay. Components do nothing when no scope is installed.
///
/// Nested scopes are allowed and isolated; the nearest scope wins.
class LiquidLogScope extends StatefulWidget {
  /// Creates a logging scope.
  ///
  /// When [controller] is `null`, the scope creates and owns a controller from
  /// [capacity], [minLevel], [sinks], [redactor], [config], and
  /// [captureErrors]. When [captureErrors] is `true`, uncaught Flutter and Dart
  /// errors are recorded as error entries while existing handlers keep
  /// running; `false` leaves the global handlers untouched.
  const LiquidLogScope({
    super.key,
    this.controller,
    this.captureErrors = true,
    this.capacity = 1000,
    this.minLevel = LiquidLogLevel.debug,
    this.sinks = const [],
    this.redactor,
    this.config,
    required this.child,
  });

  /// An external controller, or `null` when the scope owns one.
  final LiquidLogController? controller;

  /// Whether the scope installs uncaught error handlers.
  ///
  /// When `true`, handlers are installed while the scope is mounted and
  /// restored when it is disposed (only if they are still ours). `false` leaves
  /// `FlutterError.onError` and `PlatformDispatcher.onError` untouched.
  final bool captureErrors;

  /// The in-memory capacity of an owned controller.
  final int capacity;

  /// The minimum level of an owned controller.
  final LiquidLogLevel minLevel;

  /// The sinks of an owned controller.
  final Iterable<LiquidLogSink> sinks;

  /// The redactor of an owned controller.
  final LiquidLogRedactor? redactor;

  /// The instrumentation configuration of an owned controller.
  ///
  /// When supplied, it also overrides the current config of an external
  /// [controller].
  final LdLogConfig? config;

  /// The subtree that receives the controller and event scope.
  final Widget child;

  /// The controller of the nearest [LiquidLogScope].
  ///
  /// Throws a [FlutterError] when no scope is installed. Use [maybeOf] when the
  /// scope is optional.
  static LiquidLogController of(BuildContext context) {
    final controller = maybeOf(context);
    if (controller == null) {
      throw FlutterError(
        'LiquidLogScope.of() called with a context that does not contain a '
        'LiquidLogScope.\n'
        'Install a LiquidLogScope above the widgets that log.',
      );
    }
    return controller;
  }

  /// The controller of the nearest [LiquidLogScope], or `null` when absent.
  static LiquidLogController? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<_LiquidLogControllerScope>()
        ?.controller;
  }

  /// The controller of the nearest [LiquidLogScope], registering this context
  /// as a dependent.
  ///
  /// Unlike [of] and [maybeOf], this lookup rebuilds (and re-runs
  /// `didChangeDependencies` in) the calling widget when the scope swaps its
  /// controller. Use it for long-lived consumers such as the Log Console that
  /// must keep following the active controller.
  static LiquidLogController dependOn(BuildContext context) {
    final controller = context
        .dependOnInheritedWidgetOfExactType<_LiquidLogControllerScope>()
        ?.controller;
    if (controller == null) {
      throw FlutterError(
        'LiquidLogScope.dependOn() called with a context that does not contain '
        'a LiquidLogScope.\n'
        'Install a LiquidLogScope above the widgets that log.',
      );
    }
    return controller;
  }

  @override
  State<LiquidLogScope> createState() => _LiquidLogScopeState();
}

class _LiquidLogScopeState extends State<LiquidLogScope> {
  LiquidLogController? _owned;
  LiquidLogController? _attached;
  bool _errorsInstalled = false;
  LiquidLogController? _emitterController;
  _LiquidLogEmitter? _emitter;

  LiquidLogController get _controller {
    final external = widget.controller;
    if (external != null) {
      return external;
    }
    return _owned ??= LiquidLogController(
      capacity: widget.capacity,
      minLevel: widget.minLevel,
      sinks: widget.sinks,
      redactor: widget.redactor,
      config: widget.config,
    );
  }

  @override
  void initState() {
    super.initState();
    _attach(_controller);
  }

  @override
  void didUpdateWidget(LiquidLogScope oldWidget) {
    super.didUpdateWidget(oldWidget);

    final controller = _controller;
    if (oldWidget.config != widget.config && widget.config != null) {
      controller.config = widget.config!;
    }
    if (!identical(_attached, controller)) {
      _detach();
      _attach(controller);
    } else if (oldWidget.captureErrors != widget.captureErrors) {
      _detach();
      _attach(controller);
    }

    if (oldWidget.controller == null && widget.controller != null) {
      final owned = _owned;
      _owned = null;
      if (owned != null) {
        unawaited(owned.dispose());
      }
    }
  }

  void _attach(LiquidLogController controller) {
    _attached = controller;
    final config = widget.config;
    if (config != null) {
      controller.config = config;
    }
    if (widget.captureErrors) {
      controller.installErrorHandlers();
      _errorsInstalled = true;
    }
  }

  void _detach() {
    final attached = _attached;
    _attached = null;
    if (attached != null && _errorsInstalled) {
      _errorsInstalled = false;
      attached.restoreErrorHandlers();
    }
  }

  _LiquidLogEmitter _emitterFor(LiquidLogController controller) {
    if (!identical(_emitterController, controller)) {
      _emitterController = controller;
      _emitter = _LiquidLogEmitter(controller);
    }
    return _emitter!;
  }

  @override
  void dispose() {
    _detach();
    final owned = _owned;
    _owned = null;
    if (owned != null) {
      unawaited(owned.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return ValueListenableBuilder<LdLogConfig>(
      valueListenable: controller.configListenable,
      builder: (context, config, child) {
        return _LiquidLogControllerScope(
          controller: controller,
          child: LdEventScope(
            emitter: _emitterFor(controller),
            config: config,
            child: child!,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _LiquidLogEmitter implements LdEventEmitter {
  const _LiquidLogEmitter(this._controller);

  final LiquidLogController _controller;

  @override
  void emit(LdInteractionEvent event) {
    _controller.recordInteraction(event);
  }
}

class _LiquidLogControllerScope extends InheritedWidget {
  const _LiquidLogControllerScope({
    required this.controller,
    required super.child,
  });

  final LiquidLogController controller;

  @override
  bool updateShouldNotify(_LiquidLogControllerScope oldWidget) {
    return controller != oldWidget.controller;
  }
}
