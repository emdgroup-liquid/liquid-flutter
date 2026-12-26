import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Compact pill-shaped option placed in the `LdComposeBar.options` row above
/// the input.
///
/// Used for compose-time choices such as the active model, reasoning effort,
/// context usage, or the agent task list. It uses a pill radius so a row of
/// options reads as little metadata chips.
class LdComposeOption extends StatelessWidget {
  /// Label content. When null the option renders [leading] alone as an
  /// icon-only pill.
  final Widget? child;
  final Widget? leading;
  final Widget? trailing;

  /// When null the option renders disabled.
  final VoidCallback? onPressed;

  /// Highlights the option while its menu/picker is open.
  final bool active;

  final LdSize size;

  /// Optional maximum width for the label before ellipsis.
  final double? maxWidth;

  const LdComposeOption({
    super.key,
    this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.active = false,
    this.size = LdSize.m,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final iconOnly = child == null;
    final label = child ?? leading ?? const SizedBox.shrink();
    final sizedLabel = maxWidth == null
        ? label
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth!),
            child: label,
          );

    return LdButton.outline(
      onPressed: onPressed ?? () {},
      disabled: onPressed == null,
      autoLoading: false,
      noFocusOnTap: true,
      active: active,
      circular: iconOnly,
      size: size,
      borderRadius: iconOnly ? null : theme.radius(LdSize.l),
      leading: iconOnly ? null : leading,
      trailing: trailing,
      child: sizedLabel,
    );
  }
}

/// Compact [LdChoose] trigger for the `LdComposeBar.options` row.
///
/// Renders the first selected item (or the picker hint when empty) in an
/// [LdComposeOption], with an optional [leading] icon and a chevron.
class LdChooseOptionTrigger<T extends Identifiable<IdType>, IdType>
    extends StatelessWidget {
  final LdChooseTriggerConfig<T, IdType> config;
  final Widget? leading;
  final Widget? trailing;
  final LdSize size;
  final double? maxWidth;

  const LdChooseOptionTrigger({
    super.key,
    required this.config,
    this.leading,
    this.trailing,
    this.size = LdSize.m,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final selected = config.selectedItems;
    final label = selected.isEmpty
        ? config.hint
        : config.selectedItemBuilder(context, selected.first);

    return LdComposeOption(
      leading: leading,
      trailing: trailing ?? const Icon(LucideIcons.chevronDown),
      size: size,
      maxWidth: maxWidth,
      onPressed: config.disabled ? null : config.onTap,
      child: label,
    );
  }
}

/// Compact single-select option whose choices open in an [LdContextMenu].
///
/// Useful for small inline choices (such as reasoning effort) where a full
/// [LdChoose] picker would be heavier than a context menu.
class LdComposeMenuOption<T> extends StatelessWidget {
  final List<LdSelectItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final Widget? leading;
  final LdSize size;
  final double? maxWidth;

  const LdComposeMenuOption({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.leading,
    this.size = LdSize.m,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    LdSelectItem<T>? selected;
    for (final item in items) {
      if (item.value == value) {
        selected = item;
        break;
      }
    }
    final label = selected?.child ?? const Text('');

    return LdContextMenu(
      positionMode: LdContextPositionMode.relativeTrigger,
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: false,
      inheritTriggerWidth: false,
      placeAboveTrigger: true,
      menuBuilder: (menuContext) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const LdDivider(height: 1),
              LdListItem(
                key: ValueKey('ld-compose-menu-item-${items[i].value}'),
                title: items[i].child,
                leading: items[i].value == value
                    ? const Icon(LucideIcons.check)
                    : null,
                disabled: !items[i].enabled,
                onPressed: items[i].enabled
                    ? () {
                        Navigator.of(menuContext).pop();
                        onChanged(items[i].value);
                      }
                    : null,
              ),
            ],
          ],
        ),
      ),
      builder: (context, isShuttle, trigger, isOpen, child) {
        return LdComposeOption(
          leading: leading,
          trailing: Icon(
            isOpen ? LucideIcons.chevronUp : LucideIcons.chevronDown,
          ),
          active: isOpen,
          size: size,
          maxWidth: maxWidth,
          onPressed: trigger,
          child: label,
        );
      },
    );
  }
}
