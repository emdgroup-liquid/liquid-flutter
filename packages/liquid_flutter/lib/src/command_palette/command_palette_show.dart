part of 'command_palette.dart';

/// The visual presentation used by [LdCommandPalette.show].
///
/// Spotlight and dock share the same panel and behaviour; only their geometry
/// differs. Console adds a group rail (or phone tab strip) and a detail strip
/// while reusing the same controller, keyboard handling and row renderer.
enum LdCommandPalettePresentation {
  /// A compact panel floating near the top of the window.
  spotlight,

  /// A taller panel docked to the trailing edge of the window.
  dock,

  /// A wide two-pane console with a group rail and detail strip.
  console;

  /// Alias for [dock], matching the prototype's "Command dock" name.
  static const LdCommandPalettePresentation commandDock = dock;
}

/// Short alias for [LdCommandPalettePresentation].
typedef LdPalettePresentation = LdCommandPalettePresentation;

/// Public entry point and configurable shortcut host for the command palette.
///
/// Use [LdCommandPalette.show] to present the palette on the root navigator.
/// Alternatively mount [LdCommandPalette] (or [LdCommandPaletteShortcut]) near
/// the top of a screen to open it with a configurable keyboard shortcut.
class LdCommandPalette extends StatelessWidget {
  const LdCommandPalette({
    super.key,
    required this.controller,
    required this.child,
    this.shortcut,
    this.shortcuts,
    this.presentation = LdCommandPalettePresentation.spotlight,
    this.mode,
    this.enabled = true,
    this.onResult,
  });

  /// The controller that owns scopes, query, tiers and activation.
  final LdCommandPaletteController controller;

  /// The screen content the shortcut is active for.
  final Widget child;

  /// A single shortcut that opens the palette. Defaults to ⌘K / Ctrl+K.
  final ShortcutActivator? shortcut;

  /// A set of shortcuts that open the palette. Takes precedence over
  /// [shortcut].
  final Set<ShortcutActivator>? shortcuts;

  /// Presentation used when the shortcut opens the palette.
  final LdCommandPalettePresentation presentation;

  /// Optional composition override for openings triggered by this shortcut.
  final LdScopeMode? mode;

  /// Whether the shortcut is active.
  final bool enabled;

  /// Called with the selection when a shortcut-opened palette closes.
  final ValueChanged<LdCommandSelection?>? onResult;

  /// Key used by the palette panel in widget tests.
  static const Key panelKey = ValueKey<String>('LdCommandPalette.panel');

  /// Key used by the search field in widget tests.
  static const Key searchFieldKey = ValueKey<String>('LdCommandPalette.searchField');

  /// Key used by the close button in widget tests.
  static const Key closeButtonKey = ValueKey<String>('LdCommandPalette.closeButton');

  /// Key used by the scrim in widget tests.
  static const Key scrimKey = ValueKey<String>('LdCommandPalette.scrim');

  /// Key used by the scope card stack in widget tests.
  static const Key scopeStackKey = ValueKey<String>('LdCommandPalette.scopeStack');

  /// Legacy alias for [scopeStackKey].
  static const Key scopeChipsKey = scopeStackKey;

  /// Key used by the expanded scope card stack in widget tests.
  static const Key scopeStackExpandedKey = ValueKey<String>('LdCommandPalette.scopeStack.expanded');

  /// Key used by the collapsed scope card stack in widget tests.
  static const Key scopeStackCollapsedKey = ValueKey<String>('LdCommandPalette.scopeStack.collapsed');

  /// Key used by the card for [scopeId] in widget tests.
  static Key scopeCardKey(String scopeId) => ValueKey<String>('LdCommandPalette.scopeCard.$scopeId');

  /// Legacy key for the removed scope-card dismiss button.
  @Deprecated('Scope cards now activate a scope instead of dismissing it.')
  static Key scopeCardDismissKey(String scopeId) => ValueKey<String>('LdCommandPalette.scopeCard.$scopeId.dismiss');

  /// Key used by the footer result count in widget tests.
  static const Key footerCountKey = ValueKey<String>('LdCommandPalette.footerCount');

  /// Key used by the console group rail in widget tests.
  static const Key consoleRailKey = ValueKey<String>('LdCommandPalette.consoleRail');

  /// Key used by the console phone tab strip in widget tests.
  static const Key consoleTabsKey = ValueKey<String>('LdCommandPalette.consoleTabs');

  /// Key used by the console detail strip in widget tests.
  static const Key consoleDetailKey = ValueKey<String>('LdCommandPalette.consoleDetail');

  /// Key used by the animated console rail focus divider in widget tests.
  static const Key consoleFocusDividerKey = ValueKey<String>('LdCommandPalette.consoleFocusDivider');

  /// Key used by the animated console command-pane opacity in widget tests.
  static const Key consoleFocusOpacityKey = ValueKey<String>('LdCommandPalette.consoleFocusOpacity');

  /// Key used by the panel lift animation in widget tests.
  static const Key panelLiftKey = ValueKey<String>('LdCommandPalette.panelLift');

  /// Key used by a console rail/tab entry for [groupId].
  ///
  /// Use `__all__` for the "All actions" entry.
  static Key consoleGroupKey(String groupId) => ValueKey<String>('LdCommandPalette.consoleGroup.$groupId');

  /// Presents the command palette on the root navigator.
  ///
  /// [presentation] selects the geometry; [mode] overrides scope composition
  /// for this opening only (for example [LdScopeMode.replace] to show just the
  /// deepest scope).
  ///
  /// Returns the command selection, or null when the palette is dismissed.
  static Future<LdCommandSelection?> show(
    BuildContext context,
    LdCommandPaletteController controller, [
    LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
    LdScopeMode? mode,
    Set<String>? selectedIds,
  ]) {
    return _show(
      context,
      controller: controller,
      presentation: presentation,
      mode: mode,
      selectedIds: selectedIds,
    );
  }

  static Future<LdCommandSelection?> _show(
    BuildContext context, {
    LdCommandPaletteController? controller,
    LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
    LdScopeMode? mode,
    Set<String>? selectedIds,
  }) async {
    if (controller == null) {
      throw ArgumentError('LdCommandPalette.show requires a controller.');
    }

    controller.open(
      mode: mode,
      context: context,
      selectedIds: selectedIds,
    );

    final route = LdModalRoute<LdCommandSelection?>(
      context: context,
      modalTypeMode: LdModalTypeMode.palette,
      barrierLabel: LiquidLocalizations.of(context).close,
      pageBuilder: (routeContext) => LdCommandPaletteShell(
        controller: controller,
        presentation: presentation,
      ),
    );

    final result = await route.show(context, useRootNavigator: true);
    if (result == null) {
      controller.close();
    }
    return result;
  }

  /// Convenience constructor for a shortcut-only wrapper.
  static Widget shortcutWidget({
    Key? key,
    required LdCommandPaletteController controller,
    required Widget child,
    ShortcutActivator? shortcut,
    Set<ShortcutActivator>? shortcuts,
    LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
    LdScopeMode? mode,
    bool enabled = true,
    ValueChanged<LdCommandSelection?>? onResult,
  }) {
    return LdCommandPaletteShortcut(
      key: key,
      controller: controller,
      shortcut: shortcut,
      shortcuts: shortcuts,
      presentation: presentation,
      mode: mode,
      enabled: enabled,
      onResult: onResult,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LdCommandPaletteShortcut(
      controller: controller,
      shortcut: shortcut,
      shortcuts: shortcuts,
      presentation: presentation,
      mode: mode,
      enabled: enabled,
      onResult: onResult,
      child: child,
    );
  }
}

/// Alias with an explicit name for the shortcut wrapper.
typedef LdCommandPaletteShortcutWidget = LdCommandPalette;

/// Listens for a configurable shortcut and opens [LdCommandPalette.show].
///
/// This widget uses [HardwareKeyboard], so the shortcut works regardless of
/// which control currently owns focus. It ignores shortcuts while another
/// route covers [context] or while its palette is already open.
class LdCommandPaletteShortcut extends StatefulWidget {
  const LdCommandPaletteShortcut({
    super.key,
    required this.controller,
    required this.child,
    this.shortcut,
    this.shortcuts,
    this.presentation = LdCommandPalettePresentation.spotlight,
    this.mode,
    this.enabled = true,
    this.onResult,
  });

  final LdCommandPaletteController controller;
  final Widget child;
  final ShortcutActivator? shortcut;
  final Set<ShortcutActivator>? shortcuts;
  final LdCommandPalettePresentation presentation;
  final LdScopeMode? mode;
  final bool enabled;
  final ValueChanged<LdCommandSelection?>? onResult;

  static const Set<ShortcutActivator> defaultShortcuts = <ShortcutActivator>{
    SingleActivator(LogicalKeyboardKey.keyK, meta: true),
    SingleActivator(LogicalKeyboardKey.keyK, control: true),
  };

  @override
  State<LdCommandPaletteShortcut> createState() => _LdCommandPaletteShortcutState();
}

class _LdCommandPaletteShortcutState extends State<LdCommandPaletteShortcut> {
  bool _open = false;

  Set<ShortcutActivator> get _activators {
    final configured = widget.shortcuts;
    if (configured != null && configured.isNotEmpty) return configured;
    final single = widget.shortcut;
    if (single != null) return {single};
    return LdCommandPaletteShortcut.defaultShortcuts;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  bool _handleKey(KeyEvent event) {
    if (!widget.enabled || _open || event is! KeyDownEvent) return false;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    for (final activator in _activators) {
      if (activator.accepts(event, HardwareKeyboard.instance)) {
        _openPalette();
        return true;
      }
    }
    return false;
  }

  Future<void> _openPalette() async {
    if (_open) return;
    _open = true;
    try {
      final result = await LdCommandPalette._show(
        context,
        controller: widget.controller,
        presentation: widget.presentation,
        mode: widget.mode,
      );
      widget.onResult?.call(result);
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
