import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// A predefined monkey action that opens the command palette.
///
/// Add it to a route's action list and place a [LdCommandPaletteController]
/// above the route (for example via `Provider`). The action renders as a
/// regular app-bar action and is excluded from the palette itself.
class LdMonkeyOpenPaletteAction<T extends Identifiable<IdType>, IdType> extends LdMonkeyAction<T, IdType> {
  LdMonkeyOpenPaletteAction({
    this.label,
    this.icon,
    Set<LdMonkeyActionVisibility<T, IdType>>? visibility,
  }) : super(
          visibility: visibility ??
              {
                LdMonkeyActionVisibility(
                  location: LdMonkeyActionLocation.masterAppBar,
                ),
                LdMonkeyActionVisibility(
                  location: LdMonkeyActionLocation.detailAppBar,
                ),
              },
        );

  /// Overrides the localized "Command palette" label.
  final String? label;

  /// Overrides the default command icon.
  final IconData? icon;

  String _label(BuildContext context) => label ?? LiquidLocalizations.of(context).commandPalette;

  Future<void> _open(BuildContext context) async {
    final controller = context.read<LdCommandPaletteController?>();
    if (controller == null) return;
    await LdCommandPalette.show(context, controller);
  }

  @override
  Future<void> onShortcutPressed(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope, {
    LdMonkeyActionLocation? location,
  }) =>
      _open(triggerContext);

  @override
  Widget buildTrigger(
    BuildContext triggerContext,
    LdMonkeyActionScope<T, IdType> scope,
  ) {
    final controller = triggerContext.read<LdCommandPaletteController?>();
    if (controller == null) {
      return const SizedBox.shrink();
    }
    return LdAppBarAction(
      tooltip: LiquidLocalizations.of(triggerContext).openCommandPalette,
      leading: Icon(icon ?? LucideIcons.command),
      onPressed: () => _open(triggerContext),
      child: Text(_label(triggerContext)),
    );
  }
}
