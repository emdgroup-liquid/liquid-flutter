import 'dart:async';

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Builds an action context for one visible monkey action.
///
/// Groups the selection/layout/app-context dependencies shared by the
/// command builders and the snapshot logic.
class _LdMonkeyPaletteContext<T extends Identifiable<IdType>, IdType> {
  const _LdMonkeyPaletteContext({
    required this.context,
    required this.appContext,
    required this.groupLocation,
    required this.selection,
    required this.layoutMode,
    required this.listController,
    required this.scope,
  });

  final BuildContext context;
  final BuildContext appContext;
  final LdMonkeyActionLocation groupLocation;
  final LdMonkeySelection<T, IdType> selection;
  final LdMonkeyEffectiveLayoutMode layoutMode;
  final LdListController<T, IdType> listController;
  final LdMonkeyActionScope<T, IdType> scope;

  LdMonkeyActionLocationGroup get groupKind => groupLocation.group;
}

final Map<LdSubmitController<dynamic, dynamic>, void Function()> _pendingSnapshots = {};
bool _snapshotFlushScheduled = false;

/// Writes submit-controller arguments outside the build phase.
///
/// The bridge snapshots selection/layout when it builds palette items. Doing
/// that in build would mutate a [ChangeNotifier] during notification; a
/// coalesced post-frame write keeps the snapshot semantics without the side
/// effect.
void _queueSnapshot(
  LdSubmitController<dynamic, dynamic> controller,
  LdMonkeyActionContext<dynamic, dynamic> snapshot,
) {
  _pendingSnapshots[controller] = () {
    if (!controller.disposed) {
      controller.arg?.value = snapshot;
    }
  };
  if (_snapshotFlushScheduled) return;
  _snapshotFlushScheduled = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _snapshotFlushScheduled = false;
    if (_pendingSnapshots.isEmpty) return;
    final pending = Map<LdSubmitController<dynamic, dynamic>, void Function()>.of(
      _pendingSnapshots,
    );
    _pendingSnapshots.clear();
    for (final entry in pending.entries) {
      if (!entry.key.disposed) {
        entry.value();
      }
    }
  });
}

/// Maps the currently visible `LdMonkey` actions into a command palette scope.
///
/// Place this inside the monkey page subtree, below the action, selection,
/// layout and [LdMonkeyActionScope] providers. It evaluates every action's
/// [LdMonkeyAction.isVisible] with [LdMonkeyActionLocation.palette], then
/// reuses the action's own label, icon, shortcuts and trigger. Submit actions
/// reuse the [LdSubmitController] registered in [LdMonkeyActionScope]; the
/// bridge only observes and triggers it.
///
/// The scope is rebuilt when the action list, selection, layout or submit
/// controller registry changes, so the palette mirrors what the app bars
/// currently offer.
class LdMonkeyActionPaletteScope<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  const LdMonkeyActionPaletteScope({
    super.key,
    required this.id,
    this.title,
    this.label,
    this.leading,
    this.icon,
    this.searchHint,
    this.locations = defaultLocations,
    this.actions,
    this.mode = LdScopeMode.inherit,
    required this.child,
  });

  /// App-bar locations mirrored by default, ordered by their palette group.
  static const List<LdMonkeyActionLocation> defaultLocations = [
    LdMonkeyActionLocation.masterAppBar,
    LdMonkeyActionLocation.detailAppBar,
    LdMonkeyActionLocation.masterSecondary,
    LdMonkeyActionLocation.detailSecondary,
    LdMonkeyActionLocation.context,
  ];

  /// Stable identity for this scope.
  final String id;

  /// Scope title used by the palette, for example on a scope card.
  ///
  /// [label] is accepted as an alias for parity with the prototype bridge.
  final String? title;

  /// Alias for [title].
  final String? label;

  /// Optional widget shown next to [title].
  final Widget? leading;

  /// Convenience icon used as [leading] when [leading] is null.
  final IconData? icon;

  /// Placeholder hint for the search field while this scope is active.
  final String? searchHint;

  /// App-bar locations to mirror, in group order.
  ///
  /// Locations are only used to group actions; visibility is always evaluated
  /// with [LdMonkeyActionLocation.palette].
  final List<LdMonkeyActionLocation> locations;

  /// Actions to expose. When null, the [LdMonkeyActions] provider is used.
  final List<LdMonkeyAction<T, IdType>>? actions;

  /// How this scope composes with inherited scopes.
  final LdScopeMode mode;

  final Widget child;

  String get _title => title ?? label ?? id;

  @override
  Widget build(BuildContext context) {
    final actions = this.actions ?? context.watch<LdMonkeyActions<T, IdType>?>();
    if (actions == null) {
      return child;
    }
    final selection = context.watch<LdMonkeySelection<T, IdType>>();
    final layoutMode = context.watch<LdMonkeyEffectiveLayoutMode>();
    final scope = LdMonkeyActionScope.of<T, IdType>(context, listen: true);
    final listController = LdListController.of<T, IdType>(context);
    final appContext = scope.appContext ?? context;

    final groupOrder = <LdMonkeyActionLocationGroup>[];
    for (final location in locations) {
      final kind = location.group;
      if (!groupOrder.contains(kind)) groupOrder.add(kind);
    }

    final groups = _buildGroups(
      context: context,
      appContext: appContext,
      actions: actions,
      selection: selection,
      layoutMode: layoutMode,
      listController: listController,
      scope: scope,
      groupOrder: groupOrder,
    );

    if (groups.isEmpty) {
      return child;
    }

    return LdCommandScopeProvider(
      scope: LdCommandScope(
        id: id,
        title: _title,
        leading: leading ?? (icon == null ? null : Icon(icon)),
        searchHint: searchHint,
        mode: mode,
        groups: groups,
      ),
      child: child,
    );
  }

  List<LdCommandGroup> _buildGroups({
    required BuildContext context,
    required BuildContext appContext,
    required List<LdMonkeyAction<T, IdType>> actions,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
    required LdMonkeyActionScope<T, IdType> scope,
    required List<LdMonkeyActionLocationGroup> groupOrder,
  }) {
    final flattened = ldFlattenMonkeyActions<T, IdType>(actions).toList();
    final grouped = <LdMonkeyActionLocationGroup, List<LdCommandItem>>{};
    final seen = <LdMonkeyAction<T, IdType>>{};

    for (var i = 0; i < flattened.length; i++) {
      final action = flattened[i];
      if (seen.contains(action)) continue;
      if (!action.isVisible(context, location: LdMonkeyActionLocation.palette)) {
        continue;
      }

      final groupLocation = _groupLocationFor(action);
      final actionContext = _LdMonkeyPaletteContext<T, IdType>(
        context: context,
        appContext: appContext,
        groupLocation: groupLocation,
        selection: selection,
        layoutMode: layoutMode,
        listController: listController,
        scope: scope,
      );
      final command = _commandFor(actionContext, action, index: i);
      if (command == null) continue;

      seen.add(action);
      grouped.putIfAbsent(actionContext.groupKind, () => <LdCommandItem>[]).add(command);
    }

    return [
      for (final kind in groupOrder)
        if (grouped[kind]?.isNotEmpty ?? false)
          LdCommandGroup(
            id: '$id-${kind.name}',
            title: _groupTitle(kind),
            icon: _groupIcon(kind),
            items: grouped[kind]!,
          ),
    ];
  }

  LdMonkeyActionLocation _groupLocationFor(LdMonkeyAction<T, IdType> action) {
    for (final location in locations) {
      if (action.visibility.any((entry) => entry.location == location)) {
        return location;
      }
    }
    return locations.isNotEmpty ? locations.first : LdMonkeyActionLocation.masterAppBar;
  }

  LdCommandItem? _commandFor(
    _LdMonkeyPaletteContext<T, IdType> context,
    LdMonkeyAction<T, IdType> action, {
    required int index,
  }) {
    if (action is LdMonkeySubmitAction<T, IdType, dynamic>) {
      return action.ldMonkeyActionDispatch<LdCommandItem?>(
        <Result>(submitAction) => _buildSubmitCommand(context, submitAction),
      );
    }

    if (action is LdMonkeyBareChildAction<T, IdType>) {
      return _buildBareCommand(context, action, index: index);
    }

    return null;
  }

  LdCommandItem? _buildSubmitCommand<Result>(
    _LdMonkeyPaletteContext<T, IdType> context,
    LdMonkeySubmitAction<T, IdType, Result> action,
  ) {
    final controller = context.scope.submitController<Result>(action.id);
    if (controller == null) {
      // The offstage host registers its controller after mounting. The scope
      // notifies listeners then, so this action appears on the next build.
      return null;
    }

    final label = _submitLabel(context.context, action);
    if (label == null) return null;

    _queueSnapshot(controller, _snapshot(context));

    return LdSubmitCommand<Result>(
      id: '$id/submit/${action.id}',
      title: Text(label),
      subtitle: _subtitle(action.tooltip(context.context), label),
      leading: action.icon,
      color: action.color?.call(context.context),
      shortcuts: action.shortcutActivators,
      keywords: [_groupTitle(context.groupKind), action.id.toString()],
      controller: controller,
    );
  }

  LdCommandItem? _buildBareCommand(
    _LdMonkeyPaletteContext<T, IdType> context,
    LdMonkeyBareChildAction<T, IdType> action, {
    required int index,
  }) {
    final snapshot = _snapshot(context);

    final Widget trigger;
    try {
      trigger = action.builder(
        snapshot,
        () => _triggerBareAction(action, context.scope),
      );
    } catch (error, stackTrace) {
      if (ldPrintDebugMessages) {
        debugPrint(
          'LdMonkeyActionPaletteScope: failed to build action at index '
          '$index: $error\n$stackTrace',
        );
      }
      return null;
    }

    String? label;
    String? tooltip;
    Widget? leading;
    LdColor? color;

    if (trigger is LdAppBarAction) {
      label = _textOf(trigger.child);
      tooltip = _nonEmpty(trigger.tooltip);
      label ??= tooltip;
      leading = trigger.leading;
      color = trigger.color;
    } else if (trigger is LdButton) {
      label = _textOf(trigger.child);
      leading = trigger.leading;
      color = trigger.color;
    } else if (trigger is LdListItem) {
      label = _textOf(trigger.title);
      leading = trigger.leading;
      color = trigger.color;
    } else {
      label = _textOf(trigger);
    }

    if (label == null) return null;

    return LdCommand(
      id: '$id/action/$index',
      title: Text(label),
      subtitle: _subtitle(tooltip, label),
      leading: leading,
      color: color,
      shortcuts: action.shortcutActivators,
      keywords: [_groupTitle(context.groupKind)],
      invoke: (invocation) async {
        await _triggerBareAction(action, context.scope);
        return LdCommandDisposition.dismiss;
      },
    );
  }

  Future<void> _triggerBareAction(
    LdMonkeyBareChildAction<T, IdType> action,
    LdMonkeyActionScope<T, IdType> scope,
  ) async {
    final appContext = scope.appContext;
    if (appContext == null || !appContext.mounted) return;
    await action.onShortcutPressed(
      appContext,
      scope,
      location: LdMonkeyActionLocation.palette,
    );
  }

  LdMonkeyActionContext<T, IdType> _snapshot(
    _LdMonkeyPaletteContext<T, IdType> context,
  ) {
    final snapshotSelection = LdMonkeySelection<T, IdType>(
      selection: Set.of(context.selection.selection),
      viewing: Set.of(context.selection.viewing),
      showSelectionControls: context.selection.showSelectionControls,
    );
    final selectedIds = context.groupLocation.isDetail
        ? Set<IdType>.of(snapshotSelection.viewing)
        : Set<IdType>.of(snapshotSelection.selection);

    return LdMonkeyActionContext<T, IdType>(
      appContext: context.appContext,
      selectedIds: selectedIds,
      selection: snapshotSelection,
      location: LdMonkeyActionLocation.palette,
      layoutMode: context.layoutMode,
      listController: context.listController,
      contextItem: context.context.read<LdPaginatorItem<T>?>(),
    );
  }

  String? _submitLabel<Result>(
    BuildContext context,
    LdMonkeySubmitAction<T, IdType, Result> action,
  ) {
    Widget? labelWidget;
    try {
      labelWidget = action.childBuilder?.call(context) ?? action.child;
    } catch (error, stackTrace) {
      if (ldPrintDebugMessages) {
        debugPrint(
          'LdMonkeyActionPaletteScope: failed to build submit label for '
          '${action.id}: $error\n$stackTrace',
        );
      }
      labelWidget = action.child;
    }
    return _textOf(labelWidget) ?? _nonEmpty(action.tooltip(context));
  }

  static Widget? _subtitle(String? tooltip, String label) {
    final text = _nonEmpty(tooltip);
    if (text == null || text == label) return null;
    return Text(text);
  }

  static String? _textOf(Widget? widget) {
    return _nonEmpty(ldCommandTextOf(widget));
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  static String _groupTitle(LdMonkeyActionLocationGroup kind) {
    return switch (kind) {
      LdMonkeyActionLocationGroup.actions => 'Actions',
      LdMonkeyActionLocationGroup.selection => 'Selection',
      LdMonkeyActionLocationGroup.item => 'Item',
    };
  }

  static IconData _groupIcon(LdMonkeyActionLocationGroup kind) {
    return switch (kind) {
      LdMonkeyActionLocationGroup.actions => LucideIcons.zap,
      LdMonkeyActionLocationGroup.selection => LucideIcons.listChecks,
      LdMonkeyActionLocationGroup.item => LucideIcons.mousePointerClick,
    };
  }
}
