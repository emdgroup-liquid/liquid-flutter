import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:provider/provider.dart';

/// A callback that triggers the action
typedef LdSubmitCallback<T, Arg> = Future<T> Function(Arg? arg);

typedef LdSubmitResultBuilder<T, Arg> = Widget Function(
  BuildContext context,
  T result,
  LdSubmitController<T, Arg> controller,
);

typedef LdSubmitButtonBuilder<T, Arg> = Widget Function(
  BuildContext submitButtonBuilder,
  LdSubmitController<T, Arg> controller,
);

typedef LdSubmitLoadingBuilder<T, Arg> = Widget Function(
  BuildContext submitLoadingBuilder,
  LdSubmitController<T, Arg> controller,
);

typedef LdSubmitErrorBuilder<T, Arg> = Widget Function(
  BuildContext context,
  LdException exception,
  LdSubmitController<T, Arg> controller,
);

enum LdSubmitStateType { idle, loading, error, result }

// Builder for the submitting widget
abstract class LdSubmitBuilder<T, Arg> extends StatelessWidget {
  final LdSubmitResultBuilder<T, Arg>? resultBuilder;
  final LdSubmitButtonBuilder<T, Arg>? submitButtonBuilder;
  final LdSubmitLoadingBuilder<T, Arg>? loadingBuilder;
  final LdSubmitErrorBuilder<T, Arg>? errorBuilder;

  const LdSubmitBuilder({
    super.key,
    this.resultBuilder,
    this.submitButtonBuilder,
    this.loadingBuilder,
    this.errorBuilder,
  });
}

/// A component that handles making requests and displaying errors.
/// You can use this component to wrap around a button that makes a request.
/// It will handle the loading state and display errors.
/// It also has a default exception mapper that will handle common exceptions.
/// You can also provide your own exception mapper.
/// The default builder is a button that will display a loading spinner when loading.
class LdSubmit<T, Arg> extends StatefulWidget {
  final LdSubmitConfig<T, Arg>? config;
  final LdSubmitController<T, Arg>? controller;
  final Widget? child;
  final bool? disabled;
  final Arg? arg;
  final bool Function(Arg? oldArg, Arg? newArg)? argEquals;

  /// By default will wait for the controller to be initialized before mounting the child.
  /// This prevents a loader being visible for a split frame.
  final bool mountChildImmediately;

  /// An optional exception mapper scoped to this [LdSubmit] instance.
  ///
  /// This lets you localize exceptions that only occur in this specific
  /// submit action without mounting a separate [LdExceptionLocalizer]
  /// widget above it. Because it is applied inside this widget's own
  /// subtree, it will never be visible to sibling widgets or unrelated
  /// descendants elsewhere on the page.
  ///
  /// If this returns `null` (or is not provided), lookup falls back to any
  /// ancestor [LdExceptionLocalizer] and finally to the built-in default
  /// mapper, same as [LdExceptionLocalizer]'s own chaining behavior.
  final LdExceptionLocalizeFunction? onException;

  /// An explicit Component Identity for the submit lifecycle events.
  ///
  /// Precedence is [eventKey], then a public `ValueKey<String>` on this widget,
  /// then the nearest [LdEventIdentityScope]. Submits without a stable identity
  /// emit no lifecycle events.
  final String? eventKey;

  /// Whether this submit emits lifecycle events.
  ///
  /// `null` inherits the global [LdLogConfig.logEvents] switch. The default
  /// builder's submit button is a normal [LdButton] and logs its own pressed
  /// event when it has an identity, which stays distinct from these lifecycle
  /// events.
  final bool? logEvents;

  const LdSubmit({
    super.key,
    this.arg,
    this.config,
    this.controller,
    this.disabled,
    this.mountChildImmediately = false,

    /// Will default to [LdSubmitInlineBuilder] if not provided
    this.child,
    this.argEquals,
    this.onException,
    this.eventKey,
    this.logEvents,
  });

  @override
  State<LdSubmit<T, Arg>> createState() => _LdSubmitState<T, Arg>();
}

class _LdSubmitState<T, Arg> extends State<LdSubmit<T, Arg>> {
  Widget get submitBuilder => widget.child ?? LdSubmitInlineBuilder<T, Arg>();

  late final _argNotifier = ValueNotifier<Arg?>(widget.arg);

  LdSubmitController<T, Arg>? _controller;
  bool _createdController = false;

  StreamSubscription<LdSubmitState<T>>? _stateSubscription;
  LdSubmitStateType? _lastStateType;

  bool _isInitialRender = true;
  Timer? _initialRenderTimer;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller;
    } else {
      _controller = LdSubmitController<T, Arg>(config: widget.config!, arg: _argNotifier);
      _createdController = true;
    }
    if (widget.disabled != null) {
      _controller?.disabled = widget.disabled!;
    }
    _subscribeToController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller?.init();
    });

    // Only delay the first render for auto-trigger submits so the loader does
    // not flash in. A plain submit button mounts immediately.
    final isAutoTrigger = _controller?.config.autoTrigger ?? false;
    if (isAutoTrigger && !widget.mountChildImmediately) {
      _initialRenderTimer = Timer(Durations.medium1, () {
        if (mounted) {
          setState(() {
            _isInitialRender = false;
          });
        }
      });
    } else {
      _isInitialRender = false;
    }
  }

  @override
  void didUpdateWidget(covariant LdSubmit<T, Arg> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.argEquals != null) {
      if (!widget.argEquals!(oldWidget.arg, widget.arg)) {
        _argNotifier.value = widget.arg;
      }
    } else {
      if (_argNotifier.value != widget.arg || oldWidget.arg != widget.arg) {
        _argNotifier.value = widget.arg;
      }
    }

    if (widget.config != oldWidget.config) {
      _detachController();
      if (_createdController) {
        _controller?.dispose();
        _createdController = false;
      }
      _controller = LdSubmitController<T, Arg>(
        config: widget.config!,
        arg: _argNotifier,
      );
      _createdController = true;
      _subscribeToController();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller?.init();
      });
    } else if (!identical(widget.controller, oldWidget.controller)) {
      // Follow a replaced externally supplied controller instead of keeping a
      // subscription (and a provider) pointed at the previous instance.
      _detachController();
      if (_createdController) {
        _controller?.dispose();
        _createdController = false;
      }
      final external = widget.controller;
      if (external != null) {
        _controller = external;
        if (widget.disabled != null) {
          _controller?.disabled = widget.disabled!;
        }
      } else {
        _controller = LdSubmitController<T, Arg>(
          config: widget.config!,
          arg: _argNotifier,
        );
        _createdController = true;
      }
      _subscribeToController();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller?.init();
      });
    }

    if (widget.disabled != oldWidget.disabled && widget.disabled != null) {
      _controller?.disabled = widget.disabled!;
    }
  }

  /// Listens to the active controller's state stream.
  ///
  /// The current state is used as the baseline so mounting (or swapping a
  /// controller) never replays a lifecycle event for work that already
  /// happened.
  void _subscribeToController() {
    _stateSubscription?.cancel();
    _stateSubscription = null;
    final controller = _controller;
    _lastStateType = controller?.state.type;
    _stateSubscription = controller?.stateStream.listen(_onSubmitState);
  }

  void _detachController() {
    _stateSubscription?.cancel();
    _stateSubscription = null;
    _lastStateType = null;
  }

  void _onSubmitState(LdSubmitState<T> state) {
    if (!mounted) {
      return;
    }

    final previous = _lastStateType;
    _lastStateType = state.type;
    if (previous == state.type) {
      return;
    }

    final hapticsEnabled = _controller?.config.hapticsEnabled ?? true;

    switch (state.type) {
      case LdSubmitStateType.idle:
        if (state.cancelled) {
          _logLifecycle('cancelled', LiquidLogLevel.info);
          unawaited(
            LdFeedback.emit(
              context,
              LdFeedbackEvent.cancel,
              hapticsEnabled: hapticsEnabled,
            ),
          );
        }
        break;
      case LdSubmitStateType.loading:
        _logLifecycle('started', LiquidLogLevel.debug);
        unawaited(
          LdFeedback.emit(
            context,
            LdFeedbackEvent.tap,
            hapticsEnabled: hapticsEnabled,
          ),
        );
        break;
      case LdSubmitStateType.result:
        if (previous == LdSubmitStateType.loading) {
          _logLifecycle('succeeded', LiquidLogLevel.info);
          unawaited(
            LdFeedback.emit(
              context,
              LdFeedbackEvent.success,
              hapticsEnabled: hapticsEnabled,
            ),
          );
        }
        break;
      case LdSubmitStateType.error:
        if (previous == LdSubmitStateType.loading) {
          final error = state.error;
          _logLifecycle(
            'failed',
            LiquidLogLevel.error,
            error: error,
            stackTrace: error?.stackTrace,
          );
          unawaited(
            LdFeedback.emit(
              context,
              LdFeedbackEvent.error,
              hapticsEnabled: hapticsEnabled,
            ),
          );
        }
        break;
    }
  }

  /// Emits one submit lifecycle event through the nearest event scope.
  ///
  /// Only identity, failure context, and the stable action vocabulary are
  /// passed on. The submitted argument and the result are deliberately never
  /// captured.
  void _logLifecycle(
    String action,
    LiquidLogLevel level, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    LdLog.interaction(
      context,
      action: action,
      componentType: 'submit',
      eventKey: widget.eventKey,
      widgetKey: widget.key,
      logEvents: widget.logEvents,
      level: level,
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  void dispose() {
    _initialRenderTimer?.cancel();
    _detachController();
    _argNotifier.dispose();
    if (_createdController) {
      _controller?.dispose();
    }
    super.dispose();
  }

  Widget _buildProvider(BuildContext context) {
    final provider = ListenableProvider.value(
      value: _controller,
      child: submitBuilder,
    );

    final onException = widget.onException;
    if (onException == null) {
      return provider;
    }

    return LdExceptionLocalizer(
      onException: onException,
      child: provider,
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.config != null || widget.controller != null,
      "You must provide either a config or a controller",
    );

    if (_isInitialRender && !widget.mountChildImmediately) {
      return SizedBox.shrink();
    }

    return _buildProvider(context);
  }
}
