part of 'command_palette.dart';

/// Shared command row used by every palette presentation.
///
/// Kept as one renderer so tiers, submit state and the console presentation can
/// extend the same row instead of forking it.
class LdCommandPaletteRow extends StatelessWidget {
  const LdCommandPaletteRow({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
    this.onHover,
  });

  final LdCommandItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onHover;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final accent = item.color?.center(theme.isDark) ?? theme.primaryColor;
    final enabled = !item.disabled;

    final shortcuts = item.shortcuts.whereType<SingleActivator>().toList();
    final trailingChildren = <Widget>[
      if (item.trailing != null) item.trailing!,
      for (final shortcut in shortcuts) LdShortcutIndicator(shortcut: shortcut),
      if (item.children.isNotEmpty)
        Icon(
          LucideIcons.chevronRight,
          size: 16,
          color: selected ? accent : theme.textMuted,
        ),
    ];

    Widget row = LdListItem(
      active: selected,
      disabled: item.disabled,
      onPressed: enabled ? onTap : null,
      color: item.color,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      borderRadius: theme.radius(LdSize.s),
      leading: item.leading == null
          ? null
          : IconTheme(
              data: IconThemeData(color: accent, size: 20),
              child: item.leading!,
            ),
      title: DefaultTextStyle.merge(
        style: TextStyle(
          color: item.color == null ? theme.text : accent,
          fontWeight: FontWeight.w700,
        ),
        child: item.title,
      ),
      subtitle: item.subtitle == null
          ? null
          : DefaultTextStyle.merge(
              style: TextStyle(color: theme.textMuted),
              child: item.subtitle!,
            ),
      trailing: trailingChildren.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < trailingChildren.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  trailingChildren[i],
                ],
              ],
            ),
    );

    if (item.disabled) {
      row = IgnorePointer(
        child: Opacity(opacity: 0.45, child: row),
      );
    } else if (onHover != null) {
      row = MouseRegion(onEnter: (_) => onHover!(), child: row);
    }

    return row;
  }
}
