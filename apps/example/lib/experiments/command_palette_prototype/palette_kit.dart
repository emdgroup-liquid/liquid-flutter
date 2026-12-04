// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Small shared kit for the three command palette variants: the keyboard/state
// machine, the blurred scrim, keycaps and a few layout helpers. Visual layout
// stays in each variant so they can disagree about structure.

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'palette_data.dart';

/// What the page shows after the palette closes. Null means it was dismissed.
class PaletteRunResult {
  final List<String> path;
  final bool danger;

  /// The command that was activated, if any. Bridges can use its [PaletteCommand.onRun].
  final PaletteCommand? command;

  const PaletteRunResult({required this.path, this.danger = false, this.command});

  /// e.g. `Workspace › Change theme › Dark`
  String get labelPath => path.join(" › ");
}

typedef PaletteCloseCallback = void Function(PaletteRunResult? result);

/// Shared state machine: query, tier stack, filtering, keyboard selection.
///
/// Variants are intentionally free to render completely different layouts,
/// but they all drive the same interaction model so they can be compared
/// fairly: ↑/↓ move, Tab/Shift+Tab jump between groups, ↵ run or descend,
/// Esc goes one tier back (or closes at the root).
abstract class PaletteVariantState<W extends StatefulWidget> extends State<W> {
  late final TextEditingController queryController = TextEditingController();
  late final FocusNode searchFocus = FocusNode(debugLabel: "prototype-palette-search");

  /// Tier stack. Empty at the root level.
  final List<PaletteCommand> tier = [];

  /// Index into [layers], starting at the deepest mounted scope.
  int layerIndex = 0;

  /// Index into [flatCommands]. Clamped when the filtered list shrinks.
  int selected = 0;

  /// Row keys, used to keep the keyboard selection scrolled into view.
  final Map<String, GlobalKey> rowKeys = {};

  Key rowKeyFor(String commandId) => rowKeys.putIfAbsent(commandId, GlobalKey.new);

  bool _closed = false;

  /// Guards against Enter being delivered twice (key shortcut + text field
  /// submit) on the same press.
  DateTime _lastActivation = DateTime.fromMillisecondsSinceEpoch(0);

  PaletteCloseCallback get onClose;

  /// Context layers supplied when the palette opened, broad → specific.
  List<PaletteLayer> get layers;

  /// The layer currently shown. Null only when the palette was opened without
  /// any scope contributions, in which case [paletteGroups] is used.
  PaletteLayer? get activeLayer {
    if (layers.isEmpty) return null;
    final index = layerIndex < 0 ? 0 : (layerIndex >= layers.length ? layers.length - 1 : layerIndex);
    return layers[index];
  }

  List<PaletteGroup> get rootGroups => activeLayer?.groups ?? paletteGroups;

  bool get canPopLayer => layerIndex > 0;

  String get searchHint {
    if (tier.isNotEmpty) return "Search ${tier.last.label.toLowerCase()}…";
    final layer = activeLayer;
    return layer == null ? "Search commands…" : "Search ${layer.searchHint}…";
  }

  String get layerLabel => activeLayer?.label ?? "All commands";

  String get escapeLabel {
    if (tier.isNotEmpty) return "Back";
    return "Close";
  }

  /// Whether an empty search can climb out of the current context. Used for the
  /// backspace hint and the inline layer chips.
  bool get canClimbContext => tier.isNotEmpty || canPopLayer;

  String get query => queryController.text;

  /// Groups after the tier + search filter, before any variant-specific
  /// narrowing (the console uses this for its rail).
  List<PaletteGroup> get searchGroups {
    if (tier.isEmpty) {
      return filterPaletteGroups(rootGroups, query);
    }
    final children = filterPaletteCommands(tier.last.children, query);
    if (children.isEmpty) return const [];
    return [PaletteGroup(id: "__tier", label: "Choose an option", icon: tier.last.icon, commands: children)];
  }

  /// What the command pane renders. Variants may narrow [searchGroups] further.
  List<PaletteGroup> get groups => searchGroups;

  List<PaletteCommand> get flatCommands => [for (final group in groups) ...group.commands];

  int get selectedIndex {
    final count = flatCommands.length;
    if (count == 0) return -1;
    return selected.clamp(0, count - 1);
  }

  PaletteCommand? get selectedCommand {
    final index = selectedIndex;
    if (index < 0) return null;
    return flatCommands[index];
  }

  List<String> get tierPath => [for (final command in tier) command.label];

  @override
  void initState() {
    super.initState();
    layerIndex = layers.isEmpty ? 0 : layers.length - 1;
    // Backspace only exists as a "climb out" gesture while the search is empty.
    // A raw hardware handler catches it even though EditableText would otherwise
    // consume the key as a character deletion.
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    queryController.addListener(_handleQueryChanged);
    // Explicitly grab focus after the overlay has been mounted. Relying on
    // TextField.autofocus alone is not enough for a bare OverlayEntry, whose
    // nearest FocusScope may already have a focused route.
    ensureSearchFocus();
  }

  /// Requests focus now and again after the next frame. The second request is
  /// needed because submitting the text field (Enter) unfocuses it as part of
  /// Flutter's text-input action handling, and that happens after our handler.
  void ensureSearchFocus() {
    void request() {
      if (mounted) searchFocus.requestFocus();
    }

    request();
    WidgetsBinding.instance.addPostFrameCallback((_) => request());
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    queryController.removeListener(_handleQueryChanged);
    queryController.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        queryController.text.isEmpty &&
        canClimbContext) {
      popContextLevel();
      return true;
    }
    return false;
  }

  void _handleQueryChanged() {
    if (!mounted) return;
    setState(() {
      selected = 0;
      onQueryChanged();
    });
    revealSelection(forward: true);
  }

  /// Hook for variants that keep extra state (e.g. the console's group filter).
  void onQueryChanged() {}

  /// Hook for variants that need to reset layout state when the layer changes.
  void onLayerChanged() {}

  /// Moves to a shallower (or explicitly picked) context layer without closing.
  void jumpLayer(int index) {
    if (index < 0 || index >= layers.length || index == layerIndex) return;
    setState(() {
      layerIndex = index;
      selected = 0;
      tier.clear();
      onLayerChanged();
    });
    queryController.clear();
    ensureSearchFocus();
    revealSelection(forward: false);
  }

  /// Keeps the highlighted row visible inside whatever scroll view hosts it.
  /// Uses the "keep visible" policies so a visible row does not jump around.
  void revealSelection({required bool forward}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final command = selectedCommand;
      if (command == null) return;
      final rowContext = rowKeys[command.id]?.currentContext;
      if (rowContext == null) return;
      Scrollable.ensureVisible(
        rowContext,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        alignmentPolicy: forward
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void moveSelection(int delta) {
    final commands = flatCommands;
    if (commands.isEmpty) return;
    final next = (selectedIndex + delta) % commands.length;
    setState(() => selected = next < 0 ? next + commands.length : next);
    revealSelection(forward: delta >= 0);
  }

  void jumpGroup(int delta) {
    final visibleGroups = groups;
    if (visibleGroups.isEmpty) return;

    var groupIndex = 0;
    var offset = 0;
    for (var i = 0; i < visibleGroups.length; i++) {
      offset += visibleGroups[i].commands.length;
      if (selectedIndex < offset) {
        groupIndex = i;
        break;
      }
    }

    final nextGroup = (groupIndex + delta).clamp(0, visibleGroups.length - 1);
    var firstIndex = 0;
    for (var i = 0; i < nextGroup; i++) {
      firstIndex += visibleGroups[i].commands.length;
    }
    setState(() => selected = firstIndex);
    revealSelection(forward: delta >= 0);
  }

  void activateCommand([PaletteCommand? command]) {
    final now = DateTime.now();
    if (now.difference(_lastActivation) < const Duration(milliseconds: 120)) return;
    _lastActivation = now;

    final target = command ?? selectedCommand;
    if (target == null) return;

    if (target.children.isNotEmpty) {
      setState(() {
        tier.add(target);
        selected = 0;
      });
      queryController.clear();
      ensureSearchFocus();
      revealSelection(forward: true);
      return;
    }

    closeWith(target);
  }

  /// Backspace on an empty search: leave a tier first, then climb one context
  /// layer. Closing the palette still belongs to Esc/the close button.
  void popContextLevel() {
    if (tier.isNotEmpty) {
      setState(() {
        tier.removeLast();
        selected = 0;
      });
      queryController.clear();
      ensureSearchFocus();
      revealSelection(forward: false);
      return;
    }
    if (canPopLayer) jumpLayer(layerIndex - 1);
  }

  void goBack() {
    if (tier.isNotEmpty) {
      setState(() {
        tier.removeLast();
        selected = 0;
      });
      queryController.clear();
      ensureSearchFocus();
      revealSelection(forward: false);
      return;
    }
    closeWith(null);
  }

  void closeWith(PaletteCommand? command) {
    if (_closed) return;
    _closed = true;
    onClose(
      command == null
          ? null
          : PaletteRunResult(path: [...tierPath, command.label], danger: command.danger, command: command),
    );
  }

  /// e.g. `3 commands` / `1 command`.
  static String commandCountLabel(int count) => count == 1 ? "1 command" : "$count commands";

  /// Wraps the palette in the shared shortcuts. Placed inside the overlay and
  /// above the search field so it wins over the text field's default bindings
  /// for Tab, Enter and the arrow keys.
  Widget buildKeyboardShortcuts({required Widget child}) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => moveSelection(-1),
        const SingleActivator(LogicalKeyboardKey.tab): () => jumpGroup(1),
        const SingleActivator(LogicalKeyboardKey.tab, shift: true): () => jumpGroup(-1),
        const SingleActivator(LogicalKeyboardKey.enter): activateCommand,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): activateCommand,
        const SingleActivator(LogicalKeyboardKey.escape): goBack,
      },
      child: Focus(autofocus: true, child: child),
    );
  }
}

/// Blurred, tinted backdrop. Tapping it dismisses the palette.
class PaletteScrim extends StatelessWidget {
  final double sigma;
  final double tint;
  final VoidCallback onTap;

  const PaletteScrim({super.key, required this.sigma, required this.tint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: ColoredBox(color: Colors.black.withValues(alpha: tint)),
        ),
      ),
    );
  }
}

/// Panel lift for the palette entrance. The route owns the fade
/// ([LdModalTypeMode.palette] fades the whole canvas in), so this only nudges
/// the panel up a few pixels, which keeps the "quick open" feel without
/// double-animating opacity.
class PaletteLift extends StatelessWidget {
  final Widget child;

  /// Pixels the panel travels in from.
  final Offset slideFrom;
  final Duration duration;

  const PaletteLift({
    super.key,
    required this.child,
    this.slideFrom = const Offset(0, 10),
    this.duration = const Duration(milliseconds: 120),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) {
        return Transform.translate(offset: slideFrom * (1 - value), child: child);
      },
    );
  }
}

/// Maps the display tokens used by the sample data (`⌘`, `⇧`, `⌥`, `⌃`, `↵`,
/// `Esc`, …) onto a [SingleActivator] so shortcuts can be rendered by the
/// design system's [LdShortcutIndicator].
///
/// Returns null for key sequences such as `G D`, which are not a single
/// keystroke; those fall back to plain keycaps.
SingleActivator? paletteActivatorFor(List<String> keys) {
  if (keys.isEmpty) return null;
  var meta = false;
  var shift = false;
  var alt = false;
  var control = false;
  final keyTokens = <String>[];
  for (final token in keys) {
    if (token == "⌘") {
      meta = true;
    } else if (token == "⇧") {
      shift = true;
    } else if (token == "⌥") {
      alt = true;
    } else if (token == "⌃") {
      control = true;
    } else {
      keyTokens.add(token);
    }
  }
  if (keyTokens.length != 1) return null;
  final key = _logicalKeyFor(keyTokens.single);
  if (key == null) return null;
  return SingleActivator(key, meta: meta, shift: shift, alt: alt, control: control);
}

const _symbolKeys = <String, LogicalKeyboardKey>{
  "↵": LogicalKeyboardKey.enter,
  "⏎": LogicalKeyboardKey.enter,
  "Esc": LogicalKeyboardKey.escape,
  "Escape": LogicalKeyboardKey.escape,
  "Tab": LogicalKeyboardKey.tab,
  "⌫": LogicalKeyboardKey.backspace,
  "Backspace": LogicalKeyboardKey.backspace,
  "↑": LogicalKeyboardKey.arrowUp,
  "↓": LogicalKeyboardKey.arrowDown,
  "←": LogicalKeyboardKey.arrowLeft,
  "→": LogicalKeyboardKey.arrowRight,
  "Space": LogicalKeyboardKey.space,
  ",": LogicalKeyboardKey.comma,
  ".": LogicalKeyboardKey.period,
  "/": LogicalKeyboardKey.slash,
  "-": LogicalKeyboardKey.minus,
  "=": LogicalKeyboardKey.equal,
  "[": LogicalKeyboardKey.bracketLeft,
  "]": LogicalKeyboardKey.bracketRight,
  ";": LogicalKeyboardKey.semicolon,
  "'": LogicalKeyboardKey.quoteSingle,
};

const _letterKeys = <String, LogicalKeyboardKey>{
  "A": LogicalKeyboardKey.keyA,
  "B": LogicalKeyboardKey.keyB,
  "C": LogicalKeyboardKey.keyC,
  "D": LogicalKeyboardKey.keyD,
  "E": LogicalKeyboardKey.keyE,
  "F": LogicalKeyboardKey.keyF,
  "G": LogicalKeyboardKey.keyG,
  "H": LogicalKeyboardKey.keyH,
  "I": LogicalKeyboardKey.keyI,
  "J": LogicalKeyboardKey.keyJ,
  "K": LogicalKeyboardKey.keyK,
  "L": LogicalKeyboardKey.keyL,
  "M": LogicalKeyboardKey.keyM,
  "N": LogicalKeyboardKey.keyN,
  "O": LogicalKeyboardKey.keyO,
  "P": LogicalKeyboardKey.keyP,
  "Q": LogicalKeyboardKey.keyQ,
  "R": LogicalKeyboardKey.keyR,
  "S": LogicalKeyboardKey.keyS,
  "T": LogicalKeyboardKey.keyT,
  "U": LogicalKeyboardKey.keyU,
  "V": LogicalKeyboardKey.keyV,
  "W": LogicalKeyboardKey.keyW,
  "X": LogicalKeyboardKey.keyX,
  "Y": LogicalKeyboardKey.keyY,
  "Z": LogicalKeyboardKey.keyZ,
};

const _digitKeys = <String, LogicalKeyboardKey>{
  "0": LogicalKeyboardKey.digit0,
  "1": LogicalKeyboardKey.digit1,
  "2": LogicalKeyboardKey.digit2,
  "3": LogicalKeyboardKey.digit3,
  "4": LogicalKeyboardKey.digit4,
  "5": LogicalKeyboardKey.digit5,
  "6": LogicalKeyboardKey.digit6,
  "7": LogicalKeyboardKey.digit7,
  "8": LogicalKeyboardKey.digit8,
  "9": LogicalKeyboardKey.digit9,
};

LogicalKeyboardKey? _logicalKeyFor(String token) {
  final direct = _symbolKeys[token];
  if (direct != null) return direct;
  final upper = token.toUpperCase();
  return _letterKeys[upper] ?? _digitKeys[upper];
}

/// A shortcut, e.g. `⌘ ⇧ P`, rendered with [LdShortcutIndicator] when it is a
/// single keystroke. Chords like `G D` fall back to small [LdTag] keycaps.
class PaletteShortcut extends StatelessWidget {
  final List<String> keys;

  const PaletteShortcut({super.key, required this.keys});

  @override
  Widget build(BuildContext context) {
    final activator = paletteActivatorFor(keys);
    if (activator != null) {
      return LdShortcutIndicator(shortcut: activator);
    }
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          LdTag(color: theme.palette.neutral, size: LdSize.xs, child: Text(keys[i])),
        ],
      ],
    );
  }
}

/// Header close/back affordance. A ghost icon button instead of a decorative
/// keycap, so it reads as a clickable action.
class PaletteCloseButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;

  const PaletteCloseButton({super.key, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: LdButton.ghost(size: LdSize.s, noFocusOnTap: true, onPressed: onTap, child: const Icon(LucideIcons.x)),
    );
  }
}

/// One keyboard hint in a palette footer: `↑↓ Navigate`.
class PaletteHint extends StatelessWidget {
  final List<String> keys;
  final String label;

  const PaletteHint({super.key, required this.keys, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PaletteShortcut(keys: keys),
        SizedBox(width: theme.paddingSize(size: LdSize.xs)),
        Text(
          label,
          style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
        ),
      ],
    );
  }
}

/// Shared footer. On narrow windows the hints reflow into a wrapped line and
/// the status/count moves to its own centered line.
class PaletteFooter extends StatelessWidget {
  final List<Widget> hints;
  final String status;
  final bool compact;
  final EdgeInsets padding;

  const PaletteFooter({
    super.key,
    required this.hints,
    required this.status,
    this.compact = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final statusText = Text(
      status,
      textAlign: TextAlign.center,
      style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // The owner may force the stacked layout, but the footer also protects
        // itself: hints grow with the number of available gestures, so a width
        // that fit yesterday's four hints can overflow today's five.
        final stacked = compact || constraints.maxWidth < 640;

        if (stacked) {
          return Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: hints),
                const SizedBox(height: 6),
                Center(child: statusText),
              ],
            ),
          );
        }

        return Padding(
          padding: padding,
          child: Row(
            children: [
              for (final hint in hints) ...[hint, const SizedBox(width: 14)],
              const Spacer(),
              statusText,
            ],
          ),
        );
      },
    );
  }
}

/// Quiet inline group label, shared by all variants. Built on [LdListItem] so
/// categories use the same list primitive as commands; the title row carries
/// the hairline that runs to the edge. [isFirst] keeps the first group from
/// adding extra space above the list.
class PaletteGroupHeader extends StatelessWidget {
  final PaletteGroup group;
  final bool isFirst;

  const PaletteGroupHeader({super.key, required this.group, this.isFirst = false});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdListItem(
      padding: EdgeInsets.fromLTRB(8, isFirst ? 2 : 12, 8, 4),
      leading: Icon(group.icon, size: 12, color: theme.textMuted),
      title: Row(
        children: [
          Text(
            group.label.toUpperCase(),
            style: TextStyle(
              color: theme.textMuted,
              fontSize: theme.labelSize(LdSize.xs),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Container(height: 1, color: theme.border)),
        ],
      ),
    );
  }
}

/// One command row, shared by all three variants, built on [LdListItem] so
/// icon, label, subtitle, shortcut and tier affordance use the design system.
class PaletteCommandRow extends StatelessWidget {
  final PaletteCommand command;
  final bool selected;
  final bool showSubtitle;
  final bool dense;
  final bool showShortcut;
  final VoidCallback onTap;
  final VoidCallback onHover;

  const PaletteCommandRow({
    super.key,
    required this.command,
    required this.selected,
    this.showSubtitle = true,
    this.dense = false,
    this.showShortcut = true,
    required this.onTap,
    required this.onHover,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final accent = command.danger ? theme.errorColor : theme.primaryColor;
    final iconSize = dense ? LdSize.s : LdSize.m;
    final titleSize = dense ? LdSize.s : LdSize.m;

    return MouseRegion(
      onEnter: (_) => onHover(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: LdListItem(
          active: selected,
          onPressed: onTap,
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: dense ? 6 : 7),
          borderRadius: theme.radius(LdSize.s),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                width: 2,
                height: selected ? 22 : 0,
                decoration: BoxDecoration(color: accent, borderRadius: theme.radius(LdSize.xs)),
              ),
              const SizedBox(width: 9),
              PaletteIconTile(icon: command.icon, danger: command.danger, size: iconSize),
            ],
          ),
          title: Text(
            command.label,
            style: TextStyle(
              color: command.danger ? theme.errorColor : theme.text,
              fontSize: theme.labelSize(titleSize),
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: showSubtitle
              ? Text(
                  command.subtitle,
                  style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs), height: 1.3),
                )
              : null,
          trailing: command.children.isNotEmpty
              ? Icon(LucideIcons.chevronRight, size: 14, color: selected ? accent : theme.textMuted)
              : showShortcut && command.shortcut.isNotEmpty
              ? PaletteShortcut(keys: command.shortcut)
              : null,
        ),
      ),
    );
  }
}

/// Shared search field so cursor, hint and submit behaviour match everywhere.
class PaletteSearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final VoidCallback onSubmit;
  final Widget? leading;
  final Widget? trailing;

  const PaletteSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onSubmit,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: true,
            cursorColor: theme.primaryColor,
            cursorWidth: 1.5,
            onSubmitted: (_) => onSubmit(),
            style: TextStyle(color: theme.text, fontSize: theme.paragraphSize(LdSize.m)),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              hintText: hintText,
              hintStyle: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.m)),
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Shared tier breadcrumb used by the Spotlight and Console variants.
class PaletteBreadcrumb extends StatelessWidget {
  final List<String> path;
  final VoidCallback onBack;
  final EdgeInsets padding;

  const PaletteBreadcrumb({
    super.key,
    required this.path,
    required this.onBack,
    this.padding = const EdgeInsets.fromLTRB(12, 0, 12, 10),
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      width: double.infinity,
      padding: padding,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            GestureDetector(
              onTap: onBack,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Row(
                  children: [
                    Icon(LucideIcons.arrowLeft, size: 12, color: theme.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      "Back",
                      style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            for (var i = 0; i < path.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Icon(LucideIcons.chevronRight, size: 11, color: theme.textMuted),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: i == path.length - 1 ? theme.primaryColor.withValues(alpha: 0.12) : theme.neutralShade(2),
                  borderRadius: theme.radius(LdSize.xs),
                ),
                child: Text(
                  path[i],
                  style: TextStyle(
                    color: i == path.length - 1 ? theme.primaryColor : theme.textMuted,
                    fontSize: theme.labelSize(LdSize.xs),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
} // PaletteBreadcrumb

/// Inline, dismissible chips for the layers above the root.
///
/// The outermost layer is the base and is not shown: the chips are the layers
/// that can be climbed out of. The last chip is the current layer. Dismissing a
/// chip removes it and every deeper layer, landing on the layer before it.
class PaletteLayerChips extends StatelessWidget {
  final List<PaletteLayer> layers;
  final int activeIndex;
  final ValueChanged<int> onDismiss;

  const PaletteLayerChips({super.key, required this.layers, required this.activeIndex, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final active = activeIndex < 0 ? 0 : (activeIndex >= layers.length ? layers.length - 1 : activeIndex);

    final chips = <Widget>[
      for (var i = 1; i <= active; i++)
        _PaletteLayerChip(layer: layers[i], active: i == active, onDismiss: () => onDismiss(i)),
    ];

    if (chips.isEmpty) return const SizedBox.shrink();

    return LdHorizontalScroll(
      layout: LdHorizontalScrollLayout.scroll,
      hint: LdHorizontalScrollHint.edgeFade,
      fadeColor: theme.surface,
      initialPeek: false,
      // Keep the current (deepest) chip visible when the stack is wider than
      // the 30 % budget; older layers scroll off to the left.
      reverse: true,
      spacing: LdSize.xs,
      children: chips,
    );
  }
}

class _PaletteLayerChip extends StatelessWidget {
  final PaletteLayer layer;
  final bool active;
  final VoidCallback onDismiss;

  const _PaletteLayerChip({required this.layer, required this.active, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdTag(
      color: active ? theme.primary : theme.palette.neutral,
      size: LdSize.xs,
      onDismiss: onDismiss,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // No explicit icon size: LdTag's IconTheme sizes icons to the tag's
        // label, so the layer glyph stays in proportion with the chip text.
        children: [Icon(layer.icon), const SizedBox(width: 4), Text(layer.label)],
      ),
    );
  }
}

/// Search-icon leading for the palette input, preceded by the dismissible
/// context-layer chips. [maxChipsWidth] keeps the chips to a share of the input
/// width; [PaletteLayerChips] scrolls with an edge fade when they do not fit.
class PaletteSearchLeading extends StatelessWidget {
  final List<PaletteLayer> layers;
  final int activeIndex;
  final ValueChanged<int> onDismiss;
  final double maxChipsWidth;
  final double iconSize;
  final Color iconColor;

  const PaletteSearchLeading({
    super.key,
    required this.layers,
    required this.activeIndex,
    required this.onDismiss,
    required this.maxChipsWidth,
    required this.iconSize,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final hasLayers = layers.length > 1 && activeIndex > 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasLayers) ...[
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxChipsWidth),
            child: PaletteLayerChips(layers: layers, activeIndex: activeIndex, onDismiss: onDismiss),
          ),
          const SizedBox(width: 8),
        ],
        Icon(LucideIcons.search, size: iconSize, color: iconColor),
      ],
    );
  }
}

/// Empty search result state, kept deliberately plain.
class PaletteEmptyState extends StatelessWidget {
  final String query;

  const PaletteEmptyState({super.key, required this.query});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Center(
      child: Padding(
        padding: theme.pad(size: LdSize.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.search, color: theme.textMuted, size: 20),
            SizedBox(height: theme.paddingSize(size: LdSize.s)),
            Text(
              query.isEmpty ? "No commands here" : "No commands match “$query”",
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.s)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tinted rounded square behind a command icon, built on [LdAvatar].
class PaletteIconTile extends StatelessWidget {
  final IconData icon;
  final bool danger;
  final LdSize size;

  const PaletteIconTile({super.key, required this.icon, this.danger = false, this.size = LdSize.s});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdAvatar(color: danger ? theme.error : theme.primary, size: size, child: Icon(icon));
  }
}
