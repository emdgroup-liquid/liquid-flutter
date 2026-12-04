import 'dart:async';

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The app-bar groups the palette bridge can mirror.
enum _LdMonkeyPaletteGroupKind { actions, selection, item }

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

  /// Scope title used by the palette, for example in a scope chip.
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

    final flattened = ldFlattenMonkeyActions<T, IdType>(actions).toList();
    final groupOrder = <_LdMonkeyPaletteGroupKind>[];
    for (final location in locations) {
      final kind = _groupKindFor(location);
      if (!groupOrder.contains(kind)) groupOrder.add(kind);
    }

    final grouped = <_LdMonkeyPaletteGroupKind, List<LdCommandItem>>{};
    final seen = <LdMonkeyAction<T, IdType>>{};

    for (var i = 0; i < flattened.length; i++) {
      final action = flattened[i];
      if (seen.contains(action)) continue;
      if (!action.isVisible(context, location: LdMonkeyActionLocation.palette)) {
        continue;
      }

      final groupLocation = _groupLocationFor(action);
      final kind = _groupKindFor(groupLocation);
      final command = _commandFor(
        context: context,
        appContext: appContext,
        action: action,
        groupLocation: groupLocation,
        groupKind: kind,
        selection: selection,
        layoutMode: layoutMode,
        listController: listController,
        scope: scope,
        index: i,
      );
      if (command == null) continue;

      seen.add(action);
      grouped.putIfAbsent(kind, () => <LdCommandItem>[]).add(command);
    }

    final groups = [
      for (final kind in groupOrder)
        if (grouped[kind]?.isNotEmpty ?? false)
          LdCommandGroup(
            id: '$id-${kind.name}',
            title: _groupTitle(kind),
            icon: _groupIcon(kind),
            items: grouped[kind]!,
          ),
    ];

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

  LdMonkeyActionLocation _groupLocationFor(LdMonkeyAction<T, IdType> action) {
    for (final location in locations) {
      if (action.visibility.any((entry) => entry.location == location)) {
        return location;
      }
    }
    return locations.isNotEmpty ? locations.first : LdMonkeyActionLocation.masterAppBar;
  }

  LdCommandItem? _commandFor({
    required BuildContext context,
    required BuildContext appContext,
    required LdMonkeyAction<T, IdType> action,
    required LdMonkeyActionLocation groupLocation,
    required _LdMonkeyPaletteGroupKind groupKind,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
    required LdMonkeyActionScope<T, IdType> scope,
    required int index,
  }) {
    if (action is LdMonkeySubmitAction<T, IdType, dynamic>) {
      return action.ldMonkeyActionDispatch<LdCommandItem?>(
        <Result>(submitAction) => _buildSubmitCommand<Result>(
          context: context,
          appContext: appContext,
          action: submitAction,
          groupLocation: groupLocation,
          groupKind: groupKind,
          selection: selection,
          layoutMode: layoutMode,
          listController: listController,
          scope: scope,
        ),
      );
    }

    if (action is LdMonkeyBareChildAction<T, IdType>) {
      return _buildBareCommand(
        context: context,
        appContext: appContext,
        action: action,
        groupLocation: groupLocation,
        groupKind: groupKind,
        selection: selection,
        layoutMode: layoutMode,
        listController: listController,
        scope: scope,
        index: index,
      );
    }

    return null;
  }

  LdCommandItem? _buildSubmitCommand<Result>({
    required BuildContext context,
    required BuildContext appContext,
    required LdMonkeySubmitAction<T, IdType, Result> action,
    required LdMonkeyActionLocation groupLocation,
    required _LdMonkeyPaletteGroupKind groupKind,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
    required LdMonkeyActionScope<T, IdType> scope,
  }) {
    final controller = scope.submitController<Result>(action.id);
    if (controller == null) {
      // The offstage host registers its controller after mounting. The scope
      // notifies listeners then, so this action appears on the next build.
      return null;
    }

    final label = _submitLabel(context, action);
    if (label == null) return null;

    final snapshot = _snapshot(
      context: context,
      appContext: appContext,
      groupLocation: groupLocation,
      selection: selection,
      layoutMode: layoutMode,
      listController: listController,
    );
    controller.arg?.value = snapshot;

    return LdSubmitCommand<Result>(
      id: '$id/submit/${action.id}',
      title: Text(label),
      subtitle: _subtitle(action.tooltip(context), label),
      leading: action.icon,
      color: action.color?.call(context),
      shortcuts: action.shortcutActivators,
      keywords: [_groupTitle(groupKind), action.id.toString()],
      controller: controller,
    );
  }

  LdCommandItem? _buildBareCommand({
    required BuildContext context,
    required BuildContext appContext,
    required LdMonkeyBareChildAction<T, IdType> action,
    required LdMonkeyActionLocation groupLocation,
    required _LdMonkeyPaletteGroupKind groupKind,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
    required LdMonkeyActionScope<T, IdType> scope,
    required int index,
  }) {
    final snapshot = _snapshot(
      context: context,
      appContext: appContext,
      groupLocation: groupLocation,
      selection: selection,
      layoutMode: layoutMode,
      listController: listController,
    );

    final Widget trigger;
    try {
      trigger = action.builder(
        snapshot,
        () => _triggerBareAction(action, scope),
      );
    } catch (_) {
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
      keywords: [_groupTitle(groupKind)],
      invoke: (invocation) async {
        await _triggerBareAction(action, scope);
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

  LdMonkeyActionContext<T, IdType> _snapshot({
    required BuildContext context,
    required BuildContext appContext,
    required LdMonkeyActionLocation groupLocation,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
  }) {
    final snapshotSelection = LdMonkeySelection<T, IdType>(
      selection: Set.of(selection.selection),
      viewing: Set.of(selection.viewing),
      showSelectionControls: selection.showSelectionControls,
    );
    final selectedIds = switch (groupLocation) {
      LdMonkeyActionLocation.detailAppBar ||
      LdMonkeyActionLocation.detailSecondary =>
        Set<IdType>.of(snapshotSelection.viewing),
      _ => Set<IdType>.of(snapshotSelection.selection),
    };

    return LdMonkeyActionContext<T, IdType>(
      appContext: appContext,
      selectedIds: selectedIds,
      selection: snapshotSelection,
      location: LdMonkeyActionLocation.palette,
      layoutMode: layoutMode,
      listController: listController,
      contextItem: context.read<LdPaginatorItem<T>?>(),
    );
  }

  String? _submitLabel<Result>(
    BuildContext context,
    LdMonkeySubmitAction<T, IdType, Result> action,
  ) {
    final tooltip = _nonEmpty(action.tooltip(context));
    if (tooltip != null) return tooltip;

    Widget? labelWidget;
    try {
      labelWidget = action.childBuilder?.call(context) ?? action.child;
    } catch (_) {
      labelWidget = action.child;
    }
    return _textOf(labelWidget);
  }

  static Widget? _subtitle(String? tooltip, String label) {
    final text = _nonEmpty(tooltip);
    if (text == null || text == label) return null;
    return Text(text);
  }

  static String? _textOf(Widget? widget) {
    if (widget == null) return null;
    if (widget is Text) {
      return _nonEmpty(widget.data ?? widget.textSpan?.toPlainText());
    }
    if (widget is RichText) {
      return _nonEmpty(widget.text.toPlainText());
    }
    return null;
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  static _LdMonkeyPaletteGroupKind _groupKindFor(LdMonkeyActionLocation location) {
    return switch (location) {
      LdMonkeyActionLocation.masterAppBar ||
      LdMonkeyActionLocation.detailAppBar ||
      LdMonkeyActionLocation.palette =>
        _LdMonkeyPaletteGroupKind.actions,
      LdMonkeyActionLocation.masterSecondary ||
      LdMonkeyActionLocation.detailSecondary =>
        _LdMonkeyPaletteGroupKind.selection,
      LdMonkeyActionLocation.context => _LdMonkeyPaletteGroupKind.item,
    };
  }

  static String _groupTitle(_LdMonkeyPaletteGroupKind kind) {
    return switch (kind) {
      _LdMonkeyPaletteGroupKind.actions => 'Actions',
      _LdMonkeyPaletteGroupKind.selection => 'Selection',
      _LdMonkeyPaletteGroupKind.item => 'Item',
    };
  }

  static IconData _groupIcon(_LdMonkeyPaletteGroupKind kind) {
    return switch (kind) {
      _LdMonkeyPaletteGroupKind.actions => LucideIcons.zap,
      _LdMonkeyPaletteGroupKind.selection => LucideIcons.listChecks,
      _LdMonkeyPaletteGroupKind.item => LucideIcons.mousePointerClick,
    };
  }
}
