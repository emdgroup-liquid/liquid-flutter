// PROTOTYPE — throwaway code.
//
// Prototype page for a command palette component. Three structurally different
// variants (A: Spotlight, B: Command dock, C: Console) share one route, one
// data set and one keyboard model; switch between them with the floating pill
// at the bottom or with ← / → while the palette is closed.
//
// Open the palette with ⌘K (Ctrl+K also works), the button on the page, or by
// pressing Enter on the trigger card. This is not production code.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'palette_data.dart';
import 'palette_kit.dart';
import 'palette_scope.dart';
import 'variants/command_palette_variant_a.dart';
import 'variants/command_palette_variant_b.dart';
import 'variants/command_palette_variant_c.dart';

class CommandPalettePrototypePage extends StatefulWidget {
  const CommandPalettePrototypePage({super.key});

  @override
  State<CommandPalettePrototypePage> createState() => _CommandPalettePrototypePageState();
}

class _VariantInfo {
  final String key;
  final String name;
  final String blurb;
  final IconData icon;

  const _VariantInfo(this.key, this.name, this.blurb, this.icon);
}

const _variants = [
  _VariantInfo(
    "A",
    "Spotlight",
    "Compact panel near the top. One list, quiet group labels, tier content swaps in place.",
    LucideIcons.search,
  ),
  _VariantInfo(
    "B",
    "Command dock",
    "The same Spotlight panel, docked to the right and stretched to the window height.",
    LucideIcons.panelLeft,
  ),
  _VariantInfo(
    "C",
    "Console",
    "Wide two-pane console. The rail filters “All actions” by group; Esc hands focus to the rail, then closes.",
    LucideIcons.terminal,
  ),
];

const _scopeOptions = [
  (label: "Workspace", icon: LucideIcons.layers),
  (label: "All files", icon: LucideIcons.files),
  (label: "Design system notes", icon: LucideIcons.fileText),
  (label: "Comment by Ana", icon: LucideIcons.messageSquare),
];

class _CommandPalettePrototypePageState extends State<CommandPalettePrototypePage> {
  String _variantKey = "A";
  PaletteRunResult? _lastResult;
  bool _lastWasDismissed = false;
  bool _paletteOpen = false;

  /// Collects the layers contributed by the mounted scope providers below.
  final PaletteScopeController _scope = PaletteScopeController();

  /// 0 = workspace, 1 = all files, 2 = one file, 3 = one comment.
  int _scopeDepth = 3;

  _VariantInfo get _variant => _variants.firstWhere((variant) => variant.key == _variantKey);

  @override
  void initState() {
    super.initState();
    // Global shortcut handler: ⌘K must work regardless of which control has
    // focus on this page. A shipped component would expose a shortcut scope /
    // controller instead.
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    super.dispose();
  }

  Future<void> _openPalette() async {
    if (_paletteOpen) return;
    setState(() => _paletteOpen = true);
    final variantKey = _variantKey;
    // Snapshot the layers at open time. The palette is a root route, so it is
    // not a descendant of the providers; the controller is what carries the
    // context from the page into the route.
    final layers = _scope.layers;

    // The palette is a real route, so it gets the modal machinery for free:
    // barrier + dismissal, focus scope, system back, and route transitions.
    // LdModalTypeMode.palette skips the sheet/dialog chrome and supplies a bare
    // full-screen canvas; the variant draws its own scrim and panel.
    PaletteRunResult? result;
    try {
      result = await LdModalRoute<PaletteRunResult>(
        context: context,
        modalTypeMode: LdModalTypeMode.palette,
        barrierLabel: "Close the command palette",
        pageBuilder: (paletteContext) =>
            _buildVariant(variantKey, (result) => Navigator.of(paletteContext).pop(result), layers),
      ).show(context, useRootNavigator: true);
    } finally {
      if (mounted) {
        setState(() {
          _paletteOpen = false;
          _lastWasDismissed = result == null;
          if (result != null) _lastResult = result;
        });
      }
    }
  }

  Widget _buildVariant(String key, PaletteCloseCallback onClose, List<PaletteLayer> layers) {
    return switch (key) {
      "B" => CommandPaletteVariantB(onClose: onClose, layers: layers),
      "C" => CommandPaletteVariantC(onClose: onClose, layers: layers),
      _ => CommandPaletteVariantA(onClose: onClose, layers: layers),
    };
  }

  void _selectVariant(int delta) {
    final index = _variants.indexWhere((variant) => variant.key == _variantKey);
    final next = (index + delta) % _variants.length;
    setState(() => _variantKey = _variants[next < 0 ? next + _variants.length : next].key);
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted) return false;
    if (ModalRoute.of(context)?.isCurrent != true) return false;

    final keyboard = HardwareKeyboard.instance;
    final commandModifier = keyboard.isMetaPressed || keyboard.isControlPressed;

    if (commandModifier && event.logicalKey == LogicalKeyboardKey.keyK) {
      _openPalette();
      return true;
    }

    if (!_paletteOpen && !commandModifier && !keyboard.isAltPressed) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _selectVariant(-1);
        return true;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
        _selectVariant(1);
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return _withScopes(
      Stack(
        children: [
          LdScaffold(
            body: LdAppBar(
              title: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Command palette"),
                  LdBreadcrumb.fromStrings(["Experiments", "Prototype"]),
                ],
              ),
              scrollBehavior: LdAppBarScrollBehavior.mobileOnly,
              borderMode: LdAppBarBorderMode.visible,
              addContainer: true,
              actions: [
                LdAppBarAction(
                  tooltip: "Open the palette",
                  leading: const Icon(LucideIcons.command),
                  onPressed: _openPalette,
                  child: const Text("Open palette"),
                ),
              ],
              child: LdScaffoldBody(
                addContainer: true,
                children: [
                  _buildIntro(theme),
                  _buildTriggerCard(theme),
                  _buildVariantPicker(theme),
                  _buildScopeCard(theme),
                  _buildBehaviorCard(theme),
                  _buildResultCard(theme),
                  _buildBackgroundContent(theme),
                  const SizedBox(height: 96),
                ],
              ),
            ),
          ),
          if (!_paletteOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Center(
                child: _PrototypeSwitcher(
                  current: _variant,
                  onPrevious: () => _selectVariant(-1),
                  onNext: () => _selectVariant(1),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Nests the scope contributions that simulate walking from the workspace into
  /// a file and one of its comments. Only mounted scopes take part, so changing
  /// [_scopeDepth] changes what ⌘K opens with.
  Widget _withScopes(Widget child) {
    return PaletteScopeHost(
      controller: _scope,
      child: PaletteScopeProvider(
        layer: paletteWorkspaceLayer,
        child: _scopeDepth == 0
            ? child
            : PaletteScopeProvider(
                layer: paletteFilesLayer,
                child: _scopeDepth == 1
                    ? child
                    : PaletteScopeProvider(
                        layer: paletteFileLayer,
                        child: _scopeDepth == 2
                            ? child
                            : PaletteScopeProvider(layer: paletteCommentLayer, child: child),
                      ),
              ),
      ),
    );
  }

  Widget _buildIntro(LdTheme theme) {
    return LdAutoSpace(
      children: [
        Row(
          children: [
            Expanded(child: LdText.h("Command palette")),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.12),
                borderRadius: theme.radius(LdSize.xs),
                border: Border.all(color: theme.primaryColor.withValues(alpha: 0.35)),
              ),
              child: Text(
                "PROTOTYPE",
                style: TextStyle(
                  color: theme.primaryColor,
                  fontSize: theme.labelSize(LdSize.xs),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ],
        ),
        LdText.p(
          "Three takes on a keyboard-first command palette: one data set, one keyboard model, "
          "different structures. Open it, type to filter, walk into a tier, then switch variants "
          "with the floating pill at the bottom. Scoped layers change which actions the palette "
          "offers as you move from the workspace into a file and a comment.",
        ),
      ],
    );
  }

  Widget _buildTriggerCard(LdTheme theme) {
    return LdCard(
      padding: EdgeInsets.zero,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [theme.primaryColor.withValues(alpha: 0.10), theme.primaryColor.withValues(alpha: 0.02)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.14),
                borderRadius: theme.radius(LdSize.m),
              ),
              child: Icon(LucideIcons.command, size: 24, color: theme.primaryColor),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Open with ⌘K",
                    style: TextStyle(
                      color: theme.text,
                      fontSize: theme.labelSize(LdSize.l),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "The search field is focused automatically. Everything below is keyboard-driven.",
                    style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.s)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            LdButton(
              size: LdSize.l,
              leading: const Icon(LucideIcons.command),
              onPressed: _openPalette,
              child: Text("Open ${_variant.name}"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariantPicker(LdTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            LdText.l("Variant"),
            const Spacer(),
            Text(
              "← / → to switch",
              style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _variants.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _buildVariantCard(theme, _variants[i])),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVariantCard(LdTheme theme, _VariantInfo info) {
    final selected = info.key == _variantKey;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _variantKey = info.key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? theme.primaryColor.withValues(alpha: 0.07) : theme.surface,
            borderRadius: theme.radius(LdSize.m),
            border: Border.all(
              color: selected ? theme.primaryColor : theme.border,
              width: selected ? 1.5 : theme.borderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? theme.primaryColor : theme.neutralShade(2),
                      borderRadius: theme.radius(LdSize.xs),
                    ),
                    child: Text(
                      info.key,
                      style: TextStyle(
                        color: selected ? theme.primaryColorText : theme.textMuted,
                        fontSize: theme.labelSize(LdSize.xs),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(info.icon, size: 16, color: selected ? theme.primaryColor : theme.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.text,
                        fontSize: theme.labelSize(LdSize.m),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                info.blurb,
                style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs), height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScopeCard(LdTheme theme) {
    final current = _scopeOptions[_scopeDepth];
    return LdCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                LdText.l("Scoped layers"),
                const Spacer(),
                Text(
                  "deepest opens first",
                  style: TextStyle(color: theme.textMuted, fontSize: theme.labelSize(LdSize.xs)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "Any subtree can contribute actions. The palette opens at the deepest mounted scope and Backspace "
              "on an empty search climbs one layer at a time — from a comment to its file, to all files, to the workspace.",
              style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.s), height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (var i = 0; i < _scopeOptions.length; i++) _buildScopeOption(theme, i, _scopeOptions[i])],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(LucideIcons.cornerUpLeft, size: 13, color: theme.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "⌘K opens “${current.label}”. Backspace on an empty search leaves one scope at a time.",
                    style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopeOption(LdTheme theme, int index, ({String label, IconData icon}) option) {
    final selected = index == _scopeDepth;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _scopeDepth = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? theme.primaryColor.withValues(alpha: 0.08) : theme.surface,
            borderRadius: theme.radius(LdSize.s),
            border: Border.all(
              color: selected ? theme.primaryColor : theme.border,
              width: selected ? 1.5 : theme.borderWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(option.icon, size: 14, color: selected ? theme.primaryColor : theme.textMuted),
              const SizedBox(width: 6),
              Text(
                option.label,
                style: TextStyle(
                  color: selected ? theme.primaryColor : theme.text,
                  fontSize: theme.labelSize(LdSize.s),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBehaviorCard(LdTheme theme) {
    return LdCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LdText.l("Interaction model"),
            const SizedBox(height: 10),
            Wrap(
              spacing: 18,
              runSpacing: 10,
              children: [
                _BehaviorLine(keys: ["⌘", "K"], text: "Open, search focused"),
                _BehaviorLine(keys: ["↑", "↓"], text: "Move between actions"),
                _BehaviorLine(keys: ["Tab"], text: "Filter to the next group"),
                _BehaviorLine(keys: ["↵"], text: "Run or open a tier"),
                _BehaviorLine(keys: ["⌫"], text: "Up a scope when the search is empty"),
                _BehaviorLine(keys: ["Esc"], text: "Close or back a tier"),
                _BehaviorLine(keys: ["Esc", "Esc"], text: "Focus groups, then close"),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              "Actions show icon, label, subtitle and shortcut. Groups filter the console list — "
              "“All actions” is the default. Tiers are entered without leaving the palette. Scopes are "
              "contributed by nested widgets: the deepest mounted scope opens first, and Backspace on an "
              "empty search walks outward one layer. The background blurs and dims while it is open.",
              style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.s), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(LdTheme theme) {
    final result = _lastResult;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.neutralShade(1),
        borderRadius: theme.radius(LdSize.m),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      ),
      child: Row(
        children: [
          Icon(
            result == null ? LucideIcons.clock : LucideIcons.check,
            size: 14,
            color: result?.danger == true ? theme.errorColor : theme.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              result != null
                  ? "Last action: ${result.labelPath}"
                  : _lastWasDismissed
                  ? "Last palette was dismissed without running a command."
                  : "Nothing run yet. Open the palette and pick a command.",
              style: TextStyle(
                color: result?.danger == true ? theme.errorColor : theme.textMuted,
                fontSize: theme.paragraphSize(LdSize.s),
              ),
            ),
          ),
          if (result != null && result.path.length > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.10),
                borderRadius: theme.radius(LdSize.xs),
              ),
              child: Text(
                "tier depth ${result.path.length - 1}",
                style: TextStyle(
                  color: theme.primaryColor,
                  fontSize: theme.labelSize(LdSize.xs),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Filler content so the blurred background has something to distort.
  Widget _buildBackgroundContent(LdTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LdText.l("Behind the palette"),
        const SizedBox(height: 8),
        LdCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final project in _recentProjects) ...[
                LdListItem(
                  leading: Icon(project.$1, color: theme.textMuted),
                  title: Text(project.$2),
                  subtitle: Text(project.$3),
                  trailing: Icon(LucideIcons.chevronRight, size: 14, color: theme.textMuted),
                  onPressed: () {},
                ),
                if (project != _recentProjects.last)
                  Padding(
                    padding: const EdgeInsets.only(left: 54),
                    child: Container(height: theme.borderWidth, color: theme.border),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _MiniPanel(
                title: "Why a palette",
                body:
                    "Keyboard-first navigation scales with the app. The palette is the one place that "
                    "knows every action, without adding chrome to the rest of the UI.",
                theme: theme,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniPanel(
                title: "What the prototype is testing",
                body:
                    "Where the panel lives, how much room groups deserve, how a tier feels, and how "
                    "much detail (subtitle, shortcut, description) a row can carry before it gets noisy.",
                theme: theme,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BehaviorLine extends StatelessWidget {
  final List<String> keys;
  final String text;

  const _BehaviorLine({required this.keys, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PaletteShortcut(keys: keys),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs)),
        ),
      ],
    );
  }
}

class _MiniPanel extends StatelessWidget {
  final String title;
  final String body;
  final LdTheme theme;

  const _MiniPanel({required this.title, required this.body, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.neutralShade(1),
        borderRadius: theme.radius(LdSize.m),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: theme.text, fontSize: theme.labelSize(LdSize.s), fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            body,
            style: TextStyle(color: theme.textMuted, fontSize: theme.paragraphSize(LdSize.xs), height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Floating prototype switcher. Deliberately high-contrast so it cannot be
/// mistaken for part of the component being evaluated.
class _PrototypeSwitcher extends StatelessWidget {
  final _VariantInfo current;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _PrototypeSwitcher({required this.current, required this.onPrevious, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Material(
      color: theme.text,
      borderRadius: theme.radius(LdSize.l),
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: theme.radius(LdSize.l),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.32), blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SwitcherArrow(icon: LucideIcons.chevronLeft, onTap: onPrevious, theme: theme),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.background.withValues(alpha: 0.16),
                      borderRadius: theme.radius(LdSize.xs),
                    ),
                    child: Text(
                      current.key,
                      style: TextStyle(
                        color: theme.background,
                        fontSize: theme.labelSize(LdSize.xs),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    current.name,
                    style: TextStyle(
                      color: theme.background,
                      fontSize: theme.labelSize(LdSize.s),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "prototype",
                    style: TextStyle(
                      color: theme.background.withValues(alpha: 0.55),
                      fontSize: theme.labelSize(LdSize.xs) * 0.9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
            _SwitcherArrow(icon: LucideIcons.chevronRight, onTap: onNext, theme: theme),
          ],
        ),
      ),
    );
  }
}

class _SwitcherArrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final LdTheme theme;

  const _SwitcherArrow({required this.icon, required this.onTap, required this.theme});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          width: 34,
          height: 38,
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: theme.background.withValues(alpha: 0.75)),
        ),
      ),
    );
  }
}

const _recentProjects = [
  (LucideIcons.layers, "Northstar", "Updated 2 minutes ago · 12 documents"),
  (LucideIcons.fileText, "Design system notes", "Updated yesterday · 48 documents"),
  (LucideIcons.terminal, "API migration", "Updated 3 days ago · 7 documents"),
  (LucideIcons.users, "Customer interviews", "Updated last week · 23 documents"),
];
