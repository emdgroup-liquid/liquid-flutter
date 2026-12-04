// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Bridge from LdMonkey actions to the command palette.
//
// Monkey actions already carry the pieces a command palette needs: a label
// (tooltip / button child), an icon, optional keyboard shortcuts and a trigger.
// This file maps the actions that are currently visible for a page into a
// PaletteLayer, so the palette stays a thin surface over the same actions the
// app bars and context menus use. No action is duplicated or reimplemented.
//
// Layers follow the page tree: the master page contributes a "Tasks" layer and
// the detail page contributes a "Task detail" layer. With both mounted in a
// side-by-side layout, ⌘K opens the detail layer and Backspace climbs to the
// master layer.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'palette_data.dart';
import 'palette_kit.dart';
import 'palette_scope.dart';
import 'variants/command_palette_variant_a.dart';

/// Owns the palette scope for one monkey route and opens the palette on ⌘K /
/// Ctrl+K. Also exposes [MonkeyPaletteOpenScope] so app bars can add a button.
class MonkeyPaletteHost extends StatefulWidget {
  final Widget child;

  const MonkeyPaletteHost({super.key, required this.child});

  @override
  State<MonkeyPaletteHost> createState() => _MonkeyPaletteHostState();
}

class _MonkeyPaletteHostState extends State<MonkeyPaletteHost> {
  final PaletteScopeController _scope = PaletteScopeController();
  bool _paletteOpen = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    super.dispose();
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted || _paletteOpen) return false;
    if (ModalRoute.of(context)?.isCurrent != true) return false;

    final keyboard = HardwareKeyboard.instance;
    final commandModifier = keyboard.isMetaPressed || keyboard.isControlPressed;
    if (commandModifier && event.logicalKey == LogicalKeyboardKey.keyK) {
      openPalette();
      return true;
    }
    return false;
  }

  Future<void> openPalette() async {
    if (_paletteOpen || !mounted) return;

    final layers = _scope.layers;
    if (layers.isEmpty) return;

    setState(() => _paletteOpen = true);
    PaletteRunResult? result;
    try {
      result = await LdModalRoute<PaletteRunResult>(
        context: context,
        modalTypeMode: LdModalTypeMode.palette,
        barrierLabel: "Close the action palette",
        pageBuilder: (paletteContext) =>
            CommandPaletteVariantA(layers: layers, onClose: (result) => Navigator.of(paletteContext).pop(result)),
      ).show(context, useRootNavigator: true);
    } finally {
      if (mounted) setState(() => _paletteOpen = false);
    }

    // Run after the palette route is gone so actions can open their own modals
    // (delete confirmation, create route, filter modal, ...) on a clean stack.
    final run = result?.command?.onRun;
    if (run == null) return;
    try {
      await run();
    } catch (error, stack) {
      debugPrint("Monkey palette action failed: $error\n$stack");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MonkeyPaletteOpenScope(
      open: openPalette,
      child: PaletteScopeHost(controller: _scope, child: widget.child),
    );
  }
}

/// Lets descendants (for example an app bar action) open the monkey palette.
class MonkeyPaletteOpenScope extends InheritedWidget {
  final Future<void> Function() open;

  const MonkeyPaletteOpenScope({super.key, required this.open, required super.child});

  static Future<void>? openPaletteOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MonkeyPaletteOpenScope>()?.open();
  }

  @override
  bool updateShouldNotify(MonkeyPaletteOpenScope oldWidget) => open != oldWidget.open;
}

/// Contributes the monkey actions visible for [locations] as one palette layer.
///
/// Place this inside the page subtree, below the monkey shell's selection,
/// layout and action providers. It intentionally watches selection so actions
/// that depend on the selection appear/disappear with it — the palette layer
/// mirrors what the app bars currently offer.
class MonkeyActionPaletteScope<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final String id;
  final String label;
  final String searchHint;
  final IconData icon;
  final List<LdMonkeyActionLocation> locations;
  final Widget child;

  const MonkeyActionPaletteScope({
    super.key,
    required this.id,
    required this.label,
    required this.icon,
    required this.locations,
    required this.child,
    this.searchHint = "actions",
  });

  @override
  Widget build(BuildContext context) {
    final layer = _buildLayer(context);
    if (layer.groups.isEmpty) return child;
    return PaletteScopeProvider(layer: layer, child: child);
  }

  PaletteLayer _buildLayer(BuildContext context) {
    final actions = context.watch<LdMonkeyActions<T, IdType>>();
    final selection = context.watch<LdMonkeySelection<T, IdType>>();
    final layoutMode = context.watch<LdMonkeyEffectiveLayoutMode>();
    final listController = LdListController.of<T, IdType>(context);
    final scope = context.read<LdMonkeyActionScope<T, IdType>>();
    final appContext = scope.appContext ?? context;

    final groups = <PaletteGroup>[];
    final seen = <LdMonkeyAction<T, IdType>>{};

    for (final location in locations) {
      final commands = <PaletteCommand>[];
      for (final action in ldFlattenMonkeyActions<T, IdType>(actions)) {
        if (seen.contains(action)) continue;
        if (!action.isVisible(context, location: location)) continue;

        final command = _commandFor(
          context: context,
          appContext: appContext,
          action: action,
          location: location,
          selection: selection,
          layoutMode: layoutMode,
          listController: listController,
          scope: scope,
        );
        if (command == null) continue;

        seen.add(action);
        commands.add(command);
      }

      if (commands.isEmpty) continue;
      groups.add(
        PaletteGroup(
          id: "$id-${location.name}",
          label: _groupLabel(location),
          icon: _groupIcon(location),
          commands: commands,
        ),
      );
    }

    return PaletteLayer(id: id, label: label, searchHint: searchHint, icon: icon, groups: groups);
  }

  PaletteCommand? _commandFor({
    required BuildContext context,
    required BuildContext appContext,
    required LdMonkeyAction<T, IdType> action,
    required LdMonkeyActionLocation location,
    required LdMonkeySelection<T, IdType> selection,
    required LdMonkeyEffectiveLayoutMode layoutMode,
    required LdListController<T, IdType> listController,
    required LdMonkeyActionScope<T, IdType> scope,
  }) {
    final detailLocation =
        location == LdMonkeyActionLocation.detailAppBar || location == LdMonkeyActionLocation.detailSecondary;
    final selectedIds = detailLocation ? selection.viewing : selection.selection;

    // Built manually so the bridge does not need a LdMonkeyActionLocation
    // provider in the page tree; the location is already known here.
    final actionContext = LdMonkeyActionContext<T, IdType>(
      appContext: appContext,
      selectedIds: selectedIds,
      selection: selection,
      location: location,
      layoutMode: layoutMode,
      listController: listController,
    );

    String label;
    IconData icon;
    String? description;
    FutureOr<void> Function()? onRun;

    if (action is LdMonkeySubmitAction<T, IdType, dynamic>) {
      label = action.tooltip(context) ?? _textOf(action.child) ?? "Action";
      icon = _iconOf(action.icon);
      onRun = () => action.onShortcutPressed(context, scope, location: location);
    } else if (action is LdMonkeyBareChildAction<T, IdType>) {
      final Widget trigger;
      try {
        trigger = action.builder(actionContext, () => action.onShortcutPressed(context, scope, location: location));
      } catch (error) {
        return null;
      }

      if (trigger is LdAppBarAction) {
        label = _textOf(trigger.child) ?? trigger.tooltip ?? "Action";
        icon = _iconOf(trigger.leading);
        description = trigger.tooltip;
        onRun = trigger.onPressed;
      } else {
        // Filter context menus and other custom widgets own their own trigger
        // and do not expose a label. Leave them out rather than add a dead row.
        return null;
      }
    } else {
      return null;
    }

    return PaletteCommand(
      id: "$id-${identityHashCode(action)}-${location.name}",
      label: label,
      subtitle: _subtitleFor(location, selection),
      description: description ?? "$label (${_groupLabel(location).toLowerCase()})",
      icon: icon,
      shortcut: _shortcutKeys(action.shortcutActivators),
      keywords: [location.name, if (action is LdMonkeySubmitAction<T, IdType, dynamic>) action.id.toString()],
      danger: icon == LucideIcons.trash2,
      onRun: onRun,
    );
  }
}

String _groupLabel(LdMonkeyActionLocation location) => switch (location) {
  LdMonkeyActionLocation.masterAppBar || LdMonkeyActionLocation.detailAppBar => "Actions",
  LdMonkeyActionLocation.masterSecondary || LdMonkeyActionLocation.detailSecondary => "Selection",
  LdMonkeyActionLocation.context => "Item",
};

IconData _groupIcon(LdMonkeyActionLocation location) => switch (location) {
  LdMonkeyActionLocation.masterAppBar || LdMonkeyActionLocation.detailAppBar => LucideIcons.zap,
  LdMonkeyActionLocation.masterSecondary || LdMonkeyActionLocation.detailSecondary => LucideIcons.listChecks,
  LdMonkeyActionLocation.context => LucideIcons.mousePointerClick,
};

String _subtitleFor(LdMonkeyActionLocation location, LdMonkeySelection selection) {
  final detail = location == LdMonkeyActionLocation.detailAppBar || location == LdMonkeyActionLocation.detailSecondary;
  final count = detail ? selection.viewing.length : selection.selection.length;
  if (count > 0) return count == 1 ? "1 selected" : "$count selected";
  return switch (location) {
    LdMonkeyActionLocation.masterAppBar => "Available now",
    LdMonkeyActionLocation.masterSecondary => "Selection",
    LdMonkeyActionLocation.detailAppBar => "Open task",
    LdMonkeyActionLocation.detailSecondary => "Open task",
    LdMonkeyActionLocation.context => "Item actions",
  };
}

IconData _iconOf(Widget? widget) {
  if (widget is Icon) return widget.icon ?? LucideIcons.zap;
  return LucideIcons.zap;
}

String? _textOf(Widget? widget) {
  if (widget is Text) return widget.data ?? widget.textSpan?.toPlainText();
  return null;
}

List<String> _shortcutKeys(Set<ShortcutActivator> activators) {
  for (final activator in activators) {
    if (activator is! SingleActivator) continue;
    return [
      if (activator.meta) "⌘",
      if (activator.control) "⌃",
      if (activator.alt) "⌥",
      if (activator.shift) "⇧",
      _keyLabel(activator.trigger),
    ];
  }
  return const [];
}

String _keyLabel(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter => "↵",
  LogicalKeyboardKey.escape => "Esc",
  LogicalKeyboardKey.backspace => "⌫",
  LogicalKeyboardKey.delete => "⌦",
  LogicalKeyboardKey.tab => "⇥",
  LogicalKeyboardKey.space => "Space",
  LogicalKeyboardKey.arrowUp => "↑",
  LogicalKeyboardKey.arrowDown => "↓",
  LogicalKeyboardKey.arrowLeft => "←",
  LogicalKeyboardKey.arrowRight => "→",
  _ => key.keyLabel,
};
