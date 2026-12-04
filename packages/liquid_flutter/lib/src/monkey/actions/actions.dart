import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

enum LdMonkeyActionLocation {
  masterAppBar,
  masterSecondary,
  detailAppBar,
  detailSecondary,
  context,

  /// The command palette.
  ///
  /// Actions that should be available from the palette declare a visibility
  /// entry for this location. The palette bridge evaluates [isVisible] with
  /// this location and snapshots the action context with it.
  palette,
}

/// Shared classification of monkey action locations.
///
/// Keeps app-bar placement, selection behavior and palette grouping from
/// re-declaring the same location switches.
enum LdMonkeyActionLocationGroup {
  /// Primary app-bar actions and the palette itself.
  actions,

  /// Secondary app-bar / selection actions.
  selection,

  /// Context-menu actions.
  item,
}

extension LdMonkeyActionLocationClassification on LdMonkeyActionLocation {
  bool get isMaster => this == LdMonkeyActionLocation.masterAppBar || this == LdMonkeyActionLocation.masterSecondary;

  bool get isDetail => this == LdMonkeyActionLocation.detailAppBar || this == LdMonkeyActionLocation.detailSecondary;

  bool get isSecondary =>
      this == LdMonkeyActionLocation.masterSecondary || this == LdMonkeyActionLocation.detailSecondary;

  LdMonkeyActionLocationGroup get group {
    return switch (this) {
      LdMonkeyActionLocation.masterAppBar ||
      LdMonkeyActionLocation.detailAppBar ||
      LdMonkeyActionLocation.palette =>
        LdMonkeyActionLocationGroup.actions,
      LdMonkeyActionLocation.masterSecondary ||
      LdMonkeyActionLocation.detailSecondary =>
        LdMonkeyActionLocationGroup.selection,
      LdMonkeyActionLocation.context => LdMonkeyActionLocationGroup.item,
    };
  }
}

abstract class LdMonkeyAction<T extends Identifiable<IdType>, IdType> {
  final Set<LdMonkeyActionVisibility<T, IdType>> visibility;

  final bool multiSelect;

  final Set<ShortcutActivator> shortcutActivators;

  /// Whether this action's app bar trigger may move into the overflow menu.
  ///
  /// See [LdAppBarActionOverflowMode].
  final LdAppBarActionOverflowMode appBarOverflowMode;

  LdMonkeyAction({
    Set<LdMonkeyActionVisibility<T, IdType>>? visibility,
    this.multiSelect = true,
    this.shortcutActivators = const {},
    this.appBarOverflowMode = LdAppBarActionOverflowMode.overflowable,
  }) : visibility = visibility ?? <LdMonkeyActionVisibility<T, IdType>>{};

  bool isVisible(BuildContext context, {LdMonkeyActionLocation? location}) {
    location ??= context.read<LdMonkeyActionLocation>();

    if (!visibility.any((e) => e.location == location)) {
      return false;
    }

    return visibility.any((e) => e.isVisibleInContext(context, location: location));
  }

  Future<void> onShortcutPressed(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  });

  Widget buildTrigger(BuildContext triggerContext, LdMonkeyActionScope<T, IdType> scope);
}

/// Walks [actions], yielding grouped members in place of each [LdMonkeyActionGroup].
Iterable<LdMonkeyAction<T, IdType>> ldFlattenMonkeyActions<T extends Identifiable<IdType>, IdType>(
  Iterable<LdMonkeyAction<T, IdType>> actions,
) sync* {
  for (final action in actions) {
    if (action is LdMonkeyActionGroup<T, IdType>) {
      yield* action.actions;
    } else {
      yield action;
    }
  }
}

/// A named group of [LdMonkeyAction]s that render and overflow as one app bar item.
///
/// Mix with standalone actions in the same list. Child visibility still applies;
/// an empty visible group is omitted. [appBarOverflowMode] applies to the group
/// as a whole — children's overflow modes are ignored.
class LdMonkeyActionGroup<T extends Identifiable<IdType>, IdType> extends LdMonkeyAction<T, IdType> {
  final List<LdMonkeyAction<T, IdType>> actions;

  LdMonkeyActionGroup({
    required this.actions,
    super.appBarOverflowMode,
  }) : assert(
          actions.isNotEmpty,
          'LdMonkeyActionGroup.actions must not be empty',
        ) {
    assert(
      actions.every((action) => action is! LdMonkeyActionGroup),
      'LdMonkeyActionGroup cannot contain nested groups',
    );
  }

  List<LdMonkeyAction<T, IdType>> visibleActions(
    BuildContext context, {
    LdMonkeyActionLocation? location,
  }) {
    return actions.where((action) => action.isVisible(context, location: location)).toList();
  }

  @override
  bool isVisible(BuildContext context, {LdMonkeyActionLocation? location}) {
    return actions.any((action) => action.isVisible(context, location: location));
  }

  @override
  Future<void> onShortcutPressed(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) async {}

  Widget buildGroupedTrigger(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    bool leadingDivider = false,
    bool trailingDivider = false,
  }) {
    final children =
        visibleActions(triggerContext).map((action) => action.buildTrigger(triggerContext, scope)).toList();
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    return LdAppBarActionGroup(
      leadingDivider: leadingDivider,
      trailingDivider: trailingDivider,
      children: children,
    );
  }

  @override
  Widget buildTrigger(BuildContext triggerContext, LdMonkeyActionScope<T, IdType> scope) {
    return buildGroupedTrigger(triggerContext, scope);
  }
}

class LdMonkeyBareChildAction<T extends Identifiable<IdType>, IdType> extends LdMonkeyAction<T, IdType> {
  final Widget Function(LdMonkeyActionContext<T, IdType> ctx, Future<void> Function() trigger) builder;
  final FutureOr<void> Function(LdMonkeyActionContext<T, IdType> ctx) onTrigger;

  LdMonkeyBareChildAction({
    required this.builder,
    super.visibility,
    super.multiSelect = true,
    super.shortcutActivators = const {},
    super.appBarOverflowMode = LdAppBarActionOverflowMode.overflowable,
    required this.onTrigger,
  });

  LdMonkeyActionContext<T, IdType>? _actionContext(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) {
    final appContext = scope.appContext;
    if (appContext == null) {
      return null;
    }
    return LdMonkeyActionContext.of<T, IdType>(triggerContext, appContext: appContext, location: location);
  }

  Future<void> _invokeTrigger(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) async {
    final appContext = scope.appContext;
    if (appContext == null) {
      return;
    }
    await maybePopContextMenu(triggerContext);
    if (!triggerContext.mounted) {
      return;
    }
    final ctx = LdMonkeyActionContext.of<T, IdType>(triggerContext, appContext: appContext, location: location);
    await onTrigger(ctx);
  }

  @override
  Future<void> onShortcutPressed(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) async {
    await _invokeTrigger(triggerContext, scope, location: location);
  }

  @override
  Widget buildTrigger(BuildContext triggerContext, LdMonkeyActionScope<T, IdType> scope) {
    final ctx = _actionContext(triggerContext, scope);
    if (ctx == null) {
      return const SizedBox.shrink();
    }
    return builder(ctx, () => _invokeTrigger(triggerContext, scope));
  }
}

class LdMonkeySubmitAction<T extends Identifiable<IdType>, IdType, Result> extends LdMonkeyAction<T, IdType> {
  final Object id;
  final LdMonkeySubmitConfig Function(BuildContext appContext) submitConfig;
  final Future<Result> Function(LdMonkeyActionContext<T, IdType> ctx) onSubmit;
  final Widget? child;
  final Widget Function(BuildContext triggerContext)? childBuilder;
  final Widget? icon;
  final LdColor Function(BuildContext context)? color;
  final String? Function(BuildContext context) tooltip;
  final LdSubmitBuilder<Result, LdMonkeyActionContext<T, IdType>>? builder;

  LdMonkeySubmitAction({
    required this.id,
    required this.submitConfig,
    required this.onSubmit,
    this.child,
    this.childBuilder,
    this.icon,
    super.visibility,
    super.multiSelect = true,
    super.shortcutActivators = const {},
    super.appBarOverflowMode = LdAppBarActionOverflowMode.overflowable,
    this.builder,
    required this.tooltip,
    this.color,
  });

  Future<void> _invokeSubmit(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) async {
    final controller = scope.submitController<Result>(id);
    final appContext = scope.appContext;
    if (controller == null || appContext == null) {
      return;
    }
    await maybePopContextMenu(triggerContext);
    if (!triggerContext.mounted) {
      return;
    }
    final ctx = LdMonkeyActionContext.of<T, IdType>(triggerContext, appContext: appContext, location: location);
    controller.arg!.value = ctx;
    await controller.trigger();
  }

  @override
  Future<void> onShortcutPressed(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) async {
    await _invokeSubmit(triggerContext, scope, location: location);
  }

  Widget buildHost(BuildContext appContext, LdMonkeyActionScope<T, IdType> scope) {
    return _LdMonkeySubmitActionHost<T, IdType, Result>(
      action: this,
      appContext: appContext,
      scope: scope,
    );
  }

  /// Internal dispatch hook for integrations that only know this action as
  /// `LdMonkeySubmitAction<T, IdType, dynamic>` but need [Result] preserved.
  R ldMonkeyActionDispatch<R>(
    R Function<TResult>(LdMonkeySubmitAction<T, IdType, TResult> action) callback,
  ) {
    return callback<Result>(this);
  }

  @override
  Widget buildTrigger(BuildContext triggerContext, LdMonkeyActionScope<T, IdType> scope) {
    assert(builder != null || (child != null || childBuilder != null),
        "You must provide a builder, child, or childBuilder");
    return ListenableBuilder(
      listenable: scope,
      builder: (context, _) {
        final controller = scope.submitController<Result>(id);
        if (controller == null) {
          return const SizedBox.shrink();
        }

        return ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            return LdAppBarAction(
              color: color?.call(triggerContext),
              loading: controller.state.type == LdSubmitStateType.loading,
              loadingText: controller.config.loadingText,
              tooltip: tooltip(triggerContext),
              disabled: !controller.canTrigger,
              onPressed: () => _invokeSubmit(triggerContext, scope),
              leading: icon,
              child: childBuilder?.call(triggerContext) ?? child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}

class _LdMonkeySubmitActionHost<T extends Identifiable<IdType>, IdType, Result> extends StatefulWidget {
  const _LdMonkeySubmitActionHost({
    required this.action,
    required this.appContext,
    required this.scope,
  });

  final LdMonkeySubmitAction<T, IdType, Result> action;
  final BuildContext appContext;
  final LdMonkeyActionScope<T, IdType> scope;

  @override
  State<_LdMonkeySubmitActionHost<T, IdType, Result>> createState() =>
      _LdMonkeySubmitActionHostState<T, IdType, Result>();
}

class _LdMonkeySubmitActionHostState<T extends Identifiable<IdType>, IdType, Result>
    extends State<_LdMonkeySubmitActionHost<T, IdType, Result>> {
  LdSubmitController<Result, LdMonkeyActionContext<T, IdType>>? _controller;

  @override
  void dispose() {
    if (_controller != null) {
      widget.scope.unregisterSubmit(widget.action.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.action.submitConfig(widget.appContext).toSubmitConfig<T, IdType, Result>(
          onSubmit: widget.action.onSubmit,
        );

    return LdSubmit<Result, LdMonkeyActionContext<T, IdType>>(
      config: config,
      child: widget.action.builder ??
          LdSubmitNotificationBuilder<Result, LdMonkeyActionContext<T, IdType>>(
            submitButtonBuilder: (_, controller) {
              _registerController(controller);
              return const SizedBox.shrink();
            },
          ),
    );
  }

  void _registerController(LdSubmitController<Result, LdMonkeyActionContext<T, IdType>> controller) {
    if (!identical(_controller, controller)) {
      if (_controller != null) {
        widget.scope.unregisterSubmit(widget.action.id);
      }
      _controller = controller;
      widget.scope.registerSubmit(widget.action.id, controller);
    }
  }
}
