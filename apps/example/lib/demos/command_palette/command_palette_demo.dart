import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'command_palette_demo_data.dart';

/// Production command palette demo.
///
/// The page mounts four nested [LdCommandScope]s, opens all three
/// [LdCommandPalettePresentation]s through [LdCommandPalette.show], and shows
/// the typed [LdCommandSelection] returned by the palette.
class CommandPaletteDemoPage extends StatefulWidget {
  const CommandPaletteDemoPage({super.key});

  @override
  State<CommandPaletteDemoPage> createState() => _CommandPaletteDemoPageState();
}

class _ScopeOption {
  const _ScopeOption(this.label, this.icon);

  final String label;
  final IconData icon;
}

const _scopeOptions = [
  _ScopeOption('Workspace', LucideIcons.layers),
  _ScopeOption('All files', LucideIcons.files),
  _ScopeOption('Design system notes', LucideIcons.fileText),
  _ScopeOption('Comment by Ana', LucideIcons.messageSquare),
];

const _presentationOptions = [
  (
    presentation: LdCommandPalettePresentation.spotlight,
    key: 'spotlight',
    label: 'Spotlight',
    description: 'Compact panel near the top of the window.',
    icon: LucideIcons.search,
  ),
  (
    presentation: LdCommandPalettePresentation.dock,
    key: 'dock',
    label: 'Command dock',
    description: 'The same panel, docked to the trailing edge.',
    icon: LucideIcons.panelLeft,
  ),
  (
    presentation: LdCommandPalettePresentation.console,
    key: 'console',
    label: 'Console',
    description: 'A wide console with a group rail and detail strip.',
    icon: LucideIcons.terminal,
  ),
];

class _CommandPaletteDemoPageState extends State<CommandPaletteDemoPage> {
  final _controller = LdCommandPaletteController();
  LdCommandPaletteController? _inheritedController;
  LdCommandPaletteController? _observedController;
  bool _wasPaletteOpen = false;

  /// 0 = workspace, 1 = all files, 2 = one file, 3 = one comment.
  int _scopeDepth = 3;
  LdCommandPalettePresentation _presentation = LdCommandPalettePresentation.spotlight;
  LdCommandSelection? _lastSelection;
  bool _lastWasDismissed = false;
  bool _paletteOpen = false;

  LdCommandPaletteController get _activeController => _inheritedController ?? _controller;

  @override
  void initState() {
    super.initState();
    _observedController = _controller;
    _controller.addListener(_handleControllerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncInheritedController(context.read<LdCommandPaletteController?>());
  }

  @override
  void dispose() {
    _observedController?.removeListener(_handleControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _syncInheritedController(LdCommandPaletteController? controller) {
    _inheritedController = controller;
    final active = _activeController;
    if (identical(active, _observedController)) return;

    _observedController?.removeListener(_handleControllerChanged);
    _observedController = active;
    _observedController?.addListener(_handleControllerChanged);
  }

  void _handleControllerChanged() {
    final controller = _observedController;
    if (!mounted || controller == null) return;

    if (controller.isOpen) {
      _wasPaletteOpen = true;
      if (!_paletteOpen) {
        setState(() => _paletteOpen = true);
      }
      return;
    }

    if (!_wasPaletteOpen) return;
    _wasPaletteOpen = false;
    final selection = controller.selection;
    setState(() {
      _paletteOpen = false;
      _lastSelection = selection;
      _lastWasDismissed = selection == null;
    });
  }

  Future<void> _open(LdCommandPalettePresentation presentation) async {
    if (_paletteOpen) return;

    setState(() {
      _presentation = presentation;
      _paletteOpen = true;
    });

    LdCommandSelection? result;
    try {
      result = await LdCommandPalette.show(context, _activeController, presentation);
    } finally {
      if (mounted) {
        setState(() => _paletteOpen = false);
      }
    }

    if (!mounted) return;
    setState(() {
      _lastSelection = result;
      _lastWasDismissed = result == null;
    });
  }

  void _handleShortcutResult(LdCommandSelection? result) {
    if (!mounted) return;
    setState(() {
      _lastSelection = result;
      _lastWasDismissed = result == null;
    });
  }

  Widget _withScopes(List<LdCommandScope> scopes, Widget child) {
    Widget mountScope(int index, Widget child) {
      if (index > _scopeDepth) return child;
      return LdCommandScopeProvider(scope: scopes[index], child: mountScope(index + 1, child));
    }

    return mountScope(0, child);
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final scopes = buildCommandPaletteDemoScopes(dangerColor: theme.error);
    final controller = _activeController;
    final usesInheritedController = _inheritedController != null;

    final content = _withScopes(
      scopes,
      LdCommandPalette(
        controller: controller,
        presentation: _presentation,
        enabled: !usesInheritedController && !_paletteOpen,
        onResult: _handleShortcutResult,
        child: LdScaffold(
          body: LdAppBar.top(
            title: const Text('Command palette'),
            actions: [
              LdAppBarAction(
                tooltip: 'Open the command palette (⌘K)',
                leading: const Icon(LucideIcons.command),
                onPressed: () => _open(_presentation),
                child: const Text('Open'),
              ),
            ],
            child: LdScaffoldBody(
              addContainer: true,
              children: [
                _buildIntro(theme),
                _buildPresentationCard(theme),
                _buildScopeCard(theme),
                _buildBehaviorCard(theme),
                _buildResultCard(theme),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );

    if (usesInheritedController) return content;
    return LdCommandScopeHost(controller: controller, child: content);
  }

  Widget _buildIntro(LdTheme theme) {
    return LdAutoSpace(
      children: [
        LdText.h('One palette, three presentations'),
        LdText.p(
          'Scopes contribute commands from nested widgets. The deepest scope’s commands appear '
          'first, tiers group related commands, and submit commands keep loading, errors and '
          'results inside the palette. Pick a presentation below or press ⌘K / Ctrl+K.',
        ),
      ],
    );
  }

  Widget _buildPresentationCard(LdTheme theme) {
    return LdCard(
      child: LdAutoSpace(
        defaultSpacing: LdSize.s,
        children: [
          LdText.l('Presentations'),
          LdText.ps(
            'All three share the same controller, item model and renderer. Only the geometry changes.',
            color: theme.textMuted,
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 720;
              final cards = [
                for (final option in _presentationOptions)
                  _PresentationCard(
                    key: ValueKey('open-command-palette-${option.key}'),
                    label: option.label,
                    description: option.description,
                    icon: option.icon,
                    selected: option.presentation == _presentation,
                    onPressed: () => _open(option.presentation),
                  ),
              ];

              if (compact) {
                return LdAutoSpace(defaultSpacing: LdSize.s, children: cards);
              }

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final card in cards) Expanded(child: card)],
                ).spaceS(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildScopeCard(LdTheme theme) {
    return LdCard(
      child: LdAutoSpace(
        defaultSpacing: LdSize.s,
        children: [
          Row(
            children: [
              LdText.l('Scopes'),
              const Spacer(),
              LdText.ls('deepest first', color: theme.textMuted),
            ],
          ),
          LdText.ps(
            'Each nested provider contributes a scope. The palette stacks the active scopes as '
            'cards above the search field; tap the stack to fan them out vertically and dismiss one, '
            'or press Backspace on an empty query to climb one scope at a time.',
            color: theme.textMuted,
          ),
          Wrap(
            children: [
              for (var i = 0; i < _scopeOptions.length; i++)
                LdButton(
                  key: ValueKey('scope-depth-$i'),
                  size: LdSize.s,
                  mode: i == _scopeDepth ? LdButtonMode.filled : LdButtonMode.outline,
                  leading: Icon(_scopeOptions[i].icon),
                  onPressed: () async => setState(() => _scopeDepth = i),
                  child: Text(_scopeOptions[i].label),
                ),
            ],
          ).spaceS(),
          Row(
            children: [
              Icon(LucideIcons.cornerUpLeft, size: 13, color: theme.textMuted),
              ldHSpacerXS,
              Expanded(
                child: LdText.pxs(
                  '⌘K opens “${_scopeOptions[_scopeDepth].label}”. '
                  'Backspace on an empty search leaves one scope at a time.',
                  color: theme.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBehaviorCard(LdTheme theme) {
    return LdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LdText.l('What to try'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: const [
              _BehaviorLine(keys: ['⌘', 'K'], text: 'Open, search focused'),
              _BehaviorLine(keys: ['↑', '↓'], text: 'Move between commands'),
              _BehaviorLine(keys: ['↵'], text: 'Run or open a tier'),
              _BehaviorLine(keys: ['⌫'], text: 'Up a scope when search is empty'),
              _BehaviorLine(keys: ['Esc'], text: 'Close or back out of a tier'),
            ],
          ),
          const SizedBox(height: 12),
          LdText.ps(
            'Open “New project” to enter a tier. Run “Sync workspace” to see a submit command '
            'stay open with an inline result. “Export workspace → Export as PDF” shows a submit '
            'command that dismisses on success. The task demo shows the monkey bridge.',
            color: theme.textMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(LdTheme theme) {
    final selection = _lastSelection;
    final String text;
    if (selection != null) {
      text = 'Last command: ${selection.command.titleText}';
    } else if (_lastWasDismissed) {
      text = 'The palette was dismissed without running a command.';
    } else {
      text = 'Nothing run yet. Open the palette and pick a command.';
    }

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
          Icon(selection == null ? LucideIcons.clock : LucideIcons.check, size: 14, color: theme.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LdText.ps(text, color: theme.textMuted),
                if (selection != null) ...[
                  const SizedBox(height: 4),
                  LdText.pxs(
                    'path: ${selection.path.map((item) => item.titleText).join(' → ')}'
                    ' · scopes: ${selection.scopeIds.join(', ')}'
                    ' · value: ${selection.value}',
                    color: theme.textMuted,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresentationCard extends StatelessWidget {
  const _PresentationCard({
    super.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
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
                  Icon(icon, size: 16, color: selected ? theme.primaryColor : theme.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: LdText.l(
                      label,
                      color: theme.text,
                      fontWeight: FontWeight.w700,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LdText.pxs(description, color: theme.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _BehaviorLine extends StatelessWidget {
  const _BehaviorLine({required this.keys, required this.text});

  final List<String> keys;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final key in keys) ...[LdTag(child: Text(key)), const SizedBox(width: 3)],
        const SizedBox(width: 3),
        LdText.pxs(text, color: theme.textMuted),
      ],
    );
  }
}
