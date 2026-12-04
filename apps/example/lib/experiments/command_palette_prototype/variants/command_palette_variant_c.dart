// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Variant C — "Console": a wide two-pane panel. Groups live in a persistent
// left rail and act as a filter ("All actions" by default), commands in the
// right pane, and the selected command gets a detail strip at the bottom.
// Esc hands keyboard focus to the rail; a second Esc closes the panel.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../palette_data.dart';
import '../palette_kit.dart';

class CommandPaletteVariantC extends StatefulWidget {
  final PaletteCloseCallback onClose;
  final List<PaletteLayer> layers;

  const CommandPaletteVariantC({super.key, required this.onClose, this.layers = const []});

  @override
  State<CommandPaletteVariantC> createState() => _CommandPaletteVariantCState();
}

class _CommandPaletteVariantCState extends PaletteVariantState<CommandPaletteVariantC> {
  static const _allActionsId = "__all__";

  @override
  PaletteCloseCallback get onClose => widget.onClose;

  @override
  List<PaletteLayer> get layers => widget.layers;

  /// Selected rail filter. Defaults to "All actions".
  String _railGroupId = _allActionsId;

  /// Whether keyboard selection is currently in the group rail. The text field
  /// keeps focus for typing; this only changes where ↑/↓ and ↵ apply.
  bool _railFocused = false;

  /// Rail categories and counts come from the active context layer, so
  /// climbing out of a layer updates the rail as well as the list.
  List<PaletteGroup> get _rootGroups => filterPaletteGroups(rootGroups, query);

  String get _activeRailId {
    if (_railGroupId == _allActionsId) return _allActionsId;
    return _rootGroups.any((group) => group.id == _railGroupId) ? _railGroupId : _allActionsId;
  }

  List<PaletteGroup> get _railGroups {
    final filtered = _rootGroups;
    final all = <PaletteCommand>[for (final group in filtered) ...group.commands];
    return [
      PaletteGroup(id: _allActionsId, label: "All actions", icon: LucideIcons.layoutGrid, commands: all),
      ...filtered,
    ];
  }

  @override
  List<PaletteGroup> get groups {
    final filtered = searchGroups;
    if (tier.isNotEmpty || _activeRailId == _allActionsId) return filtered;
    return [
      for (final group in filtered)
        if (group.id == _activeRailId) group,
    ];
  }

  PaletteGroup? get _activeGroup {
    final command = selectedCommand;
    if (command == null) return null;
    for (final group in groups) {
      if (group.commands.contains(command)) return group;
    }
    return null;
  }

  final Map<String, GlobalKey> _tabKeys = {};
  final ScrollController _tabScrollController = ScrollController();

  Key _tabKeyFor(String groupId) => _tabKeys.putIfAbsent(groupId, GlobalKey.new);

  @override
  void onQueryChanged() {
    _railGroupId = _allActionsId;
    _railFocused = false;
  }

  @override
  void onLayerChanged() {
    _railGroupId = _allActionsId;
    _railFocused = false;
  }

  void _setRailGroup(PaletteGroup group, {required bool focusList}) {
    setState(() {
      _railGroupId = group.id;
      if (tier.isNotEmpty) tier.clear();
      selected = 0;
      if (focusList) _railFocused = false;
    });
    if (focusList) ensureSearchFocus();
    revealSelection(forward: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tabContext = _tabKeys[group.id]?.currentContext;
      if (tabContext == null) return;
      Scrollable.ensureVisible(
        tabContext,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        alignment: 0.5,
      );
    });
  }

  void _moveRail(int delta) {
    final rail = _railGroups;
    if (rail.isEmpty) return;
    final current = rail.indexWhere((group) => group.id == _activeRailId);
    final next = (current + delta) % rail.length;
    _setRailGroup(rail[next < 0 ? next + rail.length : next], focusList: false);
  }

  @override
  void moveSelection(int delta) {
    if (_railFocused) {
      _moveRail(delta);
      return;
    }
    super.moveSelection(delta);
  }

  @override
  void jumpGroup(int delta) {
    if (tier.isNotEmpty) {
      super.jumpGroup(delta);
      return;
    }
    final rail = _railGroups;
    if (rail.isEmpty) return;
    final current = rail.indexWhere((group) => group.id == _activeRailId);
    final next = (current + delta) % rail.length;
    _setRailGroup(rail[next < 0 ? next + rail.length : next], focusList: true);
  }

  @override
  void activateCommand([PaletteCommand? command]) {
    if (_railFocused && command == null) {
      setState(() => _railFocused = false);
      ensureSearchFocus();
      return;
    }
    super.activateCommand(command);
  }

  @override
  void goBack() {
    if (tier.isNotEmpty) {
      super.goBack();
      return;
    }
    if (_railFocused) {
      closeWith(null);
      return;
    }
    setState(() => _railFocused = true);
    ensureSearchFocus();
  }

  @override
  void dispose() {
    _tabScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 760;
    final inSheet = context.isInSheet;

    final panel = TextFieldTapRegion(
      child: Container(
        width: inSheet ? null : (compact ? double.infinity : null),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: inSheet ? null : theme.radius(LdSize.l),
          border: inSheet ? null : Border.all(color: theme.floatingBorder, width: theme.borderWidth),
          boxShadow: inSheet
              ? null
              : [BoxShadow(color: Colors.black.withValues(alpha: 0.30), blurRadius: 56, offset: const Offset(0, 24))],
        ),
        clipBehavior: inSheet ? Clip.none : Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              _buildHeader(theme, compact: compact),
              const LdDivider(),
              if (compact) ...[_buildGroupTabs(theme), const LdDivider()],
              Expanded(
                child: compact
                    ? _buildCommandPane(theme, compact: true)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildGroupRail(theme),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 90),
                            width: _railFocused ? 2 : theme.borderWidth,
                            color: _railFocused ? theme.primaryColor : theme.border,
                          ),
                          Expanded(
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 90),
                              opacity: _railFocused ? 0.62 : 1,
                              child: _buildCommandPane(theme),
                            ),
                          ),
                        ],
                      ),
              ),
              const LdDivider(),
              _buildDetailStrip(theme, compact: compact),
              _buildFooter(compact: compact),
            ],
          ),
        ),
      ),
    );

    // On phones the route presents a sheet: the compact console (tab strip, no
    // rail) simply fills it, and the sheet supplies the scrim and rounded top.
    if (inSheet) {
      return buildKeyboardShortcuts(
        child: SizedBox(height: size.height * 0.82, child: panel),
      );
    }

    return buildKeyboardShortcuts(
      child: Stack(
        children: [
          PaletteScrim(sigma: 6, tint: 0.18, onTap: () => closeWith(null)),
          Center(
            child: Padding(
              padding: EdgeInsets.all(compact ? 8 : 32),
              child: PaletteLift(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 900, maxHeight: math.min(600, size.height * 0.82)),
                  child: panel,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(LdTheme theme, {required bool compact}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 18, compact ? 8 : 14, compact ? 8 : 14, compact ? 10 : 14),
      child: Row(
        children: [
          if (!compact) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.12),
                borderRadius: theme.radius(LdSize.s),
              ),
              child: Icon(LucideIcons.terminal, size: 16, color: theme.primaryColor),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return PaletteSearchField(
                  controller: queryController,
                  focusNode: searchFocus,
                  hintText: compact ? searchHint : "Search ${activeLayer?.searchHint ?? "actions"}…",
                  onSubmit: () => activateCommand(),
                  leading: PaletteSearchLeading(
                    layers: layers,
                    activeIndex: layerIndex,
                    onDismiss: (index) => jumpLayer(index - 1),
                    maxChipsWidth: constraints.maxWidth * 0.3,
                    iconSize: compact ? 17 : 18,
                    iconColor: theme.textMuted,
                  ),
                  trailing: compact ? null : const PaletteShortcut(keys: ["⌘", "K"]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTabs(LdTheme theme) {
    final activeId = _activeRailId;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(
            color: _railFocused ? theme.primaryColor : theme.border,
            width: _railFocused ? 2 : theme.borderWidth,
          ),
        ),
      ),
      child: LdScrollEdgeFade(
        axis: Axis.horizontal,
        controller: _tabScrollController,
        fadeColor: theme.surface,
        child: SingleChildScrollView(
          controller: _tabScrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              for (var i = 0; i < _railGroups.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: _tabKeyFor(_railGroups[i].id),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setRailGroup(_railGroups[i], focusList: true),
                    child: LdTag(
                      color: activeId == _railGroups[i].id ? theme.primary : theme.palette.neutral,
                      size: LdSize.xs,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_railGroups[i].icon, size: 11),
                          const SizedBox(width: 4),
                          Text(_railGroups[i].label),
                          const SizedBox(width: 5),
                          Text(
                            "${_railGroups[i].commands.length}",
                            style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupRail(LdTheme theme) {
    final activeId = _activeRailId;
    return Container(
      width: 218,
      color: theme.neutralShade(1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Text(
                  "GROUPS",
                  style: TextStyle(
                    color: _railFocused ? theme.primaryColor : theme.textMuted,
                    fontSize: theme.labelSize(LdSize.xs),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                if (_railFocused) ...[
                  const SizedBox(width: 6),
                  Text(
                    "↑↓",
                    style: TextStyle(
                      color: theme.primaryColor,
                      fontSize: theme.labelSize(LdSize.xs),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: LdScrollEdgeFade(
              fadeColor: theme.neutralShade(1),
              topScrimExtent: 0,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                children: [
                  for (final group in _railGroups)
                    LdListItem(
                      active: activeId == group.id,
                      onPressed: () => _setRailGroup(group, focusList: true),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      borderRadius: theme.radius(LdSize.s),
                      leading: Icon(
                        group.icon,
                        size: 14,
                        color: activeId == group.id ? theme.primaryColor : theme.textMuted,
                      ),
                      title: Text(
                        group.label,
                        style: TextStyle(
                          color: activeId == group.id ? theme.text : theme.textMuted,
                          fontSize: theme.labelSize(LdSize.s),
                          fontWeight: activeId == group.id ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      trailing: Text(
                        "${group.commands.length}",
                        style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const LdDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 12),
            child: Text(
              tier.isNotEmpty
                  ? "Esc goes back one tier"
                  : _railFocused
                  ? "↵ opens the list · Esc closes"
                  : "Tab filters to the next group",
              style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommandPane(LdTheme theme, {bool compact = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tierPath.isNotEmpty) _buildBreadcrumb(),
        Expanded(
          child: groups.isEmpty
              ? PaletteEmptyState(query: query)
              : LdScrollEdgeFade(
                  fadeColor: theme.surface,
                  topScrimExtent: 0,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(compact ? 8 : 10, compact ? 8 : 10, compact ? 8 : 10, 10),
                    children: [
                      for (var groupIndex = 0; groupIndex < groups.length; groupIndex++) ...[
                        if (_activeRailId == _allActionsId && tier.isEmpty && groups.length > 1)
                          PaletteGroupHeader(group: groups[groupIndex], isFirst: groupIndex == 0),
                        for (final command in groups[groupIndex].commands)
                          PaletteCommandRow(
                            key: rowKeyFor(command.id),
                            command: command,
                            selected: command == selectedCommand,
                            dense: true,
                            showSubtitle: tier.isEmpty,
                            onTap: () => activateCommand(command),
                            onHover: () => setState(() => selected = flatCommands.indexOf(command)),
                          ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildBreadcrumb() {
    return PaletteBreadcrumb(path: tierPath, onBack: goBack, padding: const EdgeInsets.fromLTRB(14, 10, 14, 8));
  }

  Widget _buildDetailStrip(LdTheme theme, {bool compact = false}) {
    final command = selectedCommand;
    final accent = command?.danger == true ? theme.errorColor : theme.primaryColor;
    return Container(
      key: const ValueKey("prototype-console-detail"),
      color: theme.neutralShade(1),
      padding: EdgeInsets.fromLTRB(compact ? 10 : 18, compact ? 10 : 11, compact ? 10 : 18, compact ? 10 : 11),
      child: Row(
        children: [
          if (command == null)
            Text(
              "No command selected",
              style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.s)),
            )
          else if (compact) ...[
            PaletteIconTile(icon: command.icon, danger: command.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    command.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: command.danger ? theme.errorColor : theme.text,
                      fontSize: theme.labelSize(LdSize.s),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    command.children.isNotEmpty
                        ? "Opens ${command.children.length} options — ↵ to continue"
                        : command.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (command.shortcut.isNotEmpty) PaletteShortcut(keys: command.shortcut),
          ] else ...[
            PaletteIconTile(icon: command.icon, danger: command.danger),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    command.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: command.danger ? theme.errorColor : theme.text,
                      fontSize: theme.labelSize(LdSize.s),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    command.children.isNotEmpty
                        ? "Opens ${command.children.length} options — press ↵ to continue"
                        : command.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            if (command.shortcut.isNotEmpty) ...[PaletteShortcut(keys: command.shortcut), const SizedBox(width: 10)],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: accent, borderRadius: theme.radius(LdSize.xs)),
              child: Row(
                children: [
                  Text(
                    command.children.isNotEmpty ? "Open" : "Run",
                    style: TextStyle(
                      color: command.danger ? theme.errorColorText : theme.primaryColorText,
                      fontSize: theme.labelSize(LdSize.xs),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(
                    LucideIcons.cornerDownLeft,
                    size: 12,
                    color: command.danger ? theme.errorColorText : theme.primaryColorText,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter({bool compact = false}) {
    final rootStatus = _activeRailId == _allActionsId ? "All actions" : _activeGroup?.label ?? "All actions";
    final statusLabel = tier.isNotEmpty
        ? tier.last.label
        : layers.length > 1
        ? "$layerLabel · $rootStatus"
        : rootStatus;
    final escape = tier.isNotEmpty
        ? "Back"
        : _railFocused
        ? "Close"
        : "Groups";
    final hints = <Widget>[
      if (_railFocused) ...[
        const PaletteHint(keys: ["↑", "↓"], label: "Groups"),
        const PaletteHint(keys: ["↵"], label: "List"),
        PaletteHint(keys: ["Esc"], label: escape),
      ] else ...[
        const PaletteHint(keys: ["↑", "↓"], label: "Move"),
        const PaletteHint(keys: ["Tab"], label: "Filter group"),
        if (canClimbContext) const PaletteHint(keys: ["⌫"], label: "Up"),
        PaletteHint(keys: ["Esc"], label: escape),
      ],
    ];
    return PaletteFooter(
      compact: compact,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18, vertical: 8),
      hints: hints,
      status: "$statusLabel · ${PaletteVariantState.commandCountLabel(flatCommands.length)}",
    );
  }
}
