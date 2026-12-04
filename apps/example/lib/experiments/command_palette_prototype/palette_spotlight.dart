// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Shared Spotlight panel used by variants A and B.
//
// Both variants render exactly this panel: search + close, optional scope strip,
// tier breadcrumb, grouped command list and footer. They differ only in the
// geometry hooks below — where the panel sits, how wide/tall it is, and how tall
// the phone sheet fallback is.

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'palette_kit.dart';

abstract class SpotlightPaletteState<W extends StatefulWidget> extends PaletteVariantState<W> {
  /// Height of the sheet fallback, as a fraction of the screen.
  double get sheetHeightFactor => 0.72;

  /// Whether the floating panel fills the available height (dock) or hugs its
  /// contents up to [floatingMaxHeight] (spotlight).
  bool get fillsHeight => false;

  /// Max height for the hugging presentation.
  double floatingMaxHeight(Size size, {required bool compact}) => size.height * (compact ? 0.78 : 0.68);

  /// Places the decorated panel on the floating canvas.
  Widget buildFloatingPanel(BuildContext context, Widget panel);

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final size = MediaQuery.sizeOf(context);
    final inSheet = context.isInSheet;

    final panel = TextFieldTapRegion(
      child: Container(
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: inSheet ? null : theme.radius(LdSize.l),
          border: inSheet ? null : Border.all(color: theme.floatingBorder, width: theme.borderWidth),
          boxShadow: inSheet
              ? null
              : [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 48, offset: const Offset(0, 18))],
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Let the panel, not the window, decide when the footer must wrap:
            // the dock is only 420 px wide even on a wide screen.
            final compact = constraints.maxWidth < 560;
            return Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: fillsHeight ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  _buildSearchBar(theme),
                  if (tierPath.isNotEmpty) PaletteBreadcrumb(path: tierPath, onBack: goBack),
                  const LdDivider(),
                  Flexible(fit: FlexFit.loose, child: _buildBody(theme)),
                  const LdDivider(),
                  _buildFooter(compact: compact),
                ],
              ),
            );
          },
        ),
      ),
    );

    // On phones the route presents a sheet: it owns the scrim, the rounded top,
    // the barrier tint and drag-to-dismiss, so only the panel is rendered.
    if (inSheet) {
      return buildKeyboardShortcuts(
        child: SizedBox(height: size.height * sheetHeightFactor, child: panel),
      );
    }

    return buildKeyboardShortcuts(
      child: Stack(
        children: [
          PaletteScrim(sigma: 10, tint: 0.16, onTap: () => closeWith(null)),
          buildFloatingPanel(context, panel),
        ],
      ),
    );
  }

  Widget _buildSearchBar(LdTheme theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
          child: PaletteSearchField(
            controller: queryController,
            focusNode: searchFocus,
            hintText: searchHint,
            onSubmit: () => activateCommand(),
            leading: PaletteSearchLeading(
              layers: layers,
              activeIndex: layerIndex,
              onDismiss: (index) => jumpLayer(index - 1),
              maxChipsWidth: constraints.maxWidth * 0.3,
              iconSize: 19,
              iconColor: theme.textMuted,
            ),
            trailing: PaletteCloseButton(tooltip: "Close palette", onTap: () => closeWith(null)),
          ),
        );
      },
    );
  }

  Widget _buildBody(LdTheme theme) {
    if (groups.isEmpty) {
      return PaletteEmptyState(query: query);
    }

    return LdScrollEdgeFade(
      fadeColor: theme.surface,
      topScrimExtent: 0,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var groupIndex = 0; groupIndex < groups.length; groupIndex++) ...[
              if (tier.isEmpty) PaletteGroupHeader(group: groups[groupIndex], isFirst: groupIndex == 0),
              for (final command in groups[groupIndex].commands)
                PaletteCommandRow(
                  key: rowKeyFor(command.id),
                  command: command,
                  selected: command == selectedCommand,
                  onTap: () => activateCommand(command),
                  onHover: () => setState(() => selected = flatCommands.indexOf(command)),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFooter({bool compact = false}) {
    final count = PaletteVariantState.commandCountLabel(flatCommands.length);
    return PaletteFooter(
      compact: compact,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 10),
      hints: [
        const PaletteHint(keys: ["↑", "↓"], label: "Navigate"),
        const PaletteHint(keys: ["↵"], label: "Open"),
        if (canClimbContext) const PaletteHint(keys: ["⌫"], label: "Up"),
        PaletteHint(keys: ["Esc"], label: escapeLabel),
      ],
      status: activeLayer == null ? count : "$layerLabel · $count",
    );
  }
}
