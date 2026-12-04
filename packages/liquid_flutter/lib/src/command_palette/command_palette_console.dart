part of 'command_palette.dart';

/// One entry in the console rail/tab strip.
///
/// A null [id] represents the synthetic "All actions" entry.
class _ConsoleRailItem {
  const _ConsoleRailItem({
    required this.id,
    required this.title,
    required this.count,
    this.icon,
    this.tabKey,
  });

  final String? id;
  final String title;
  final IconData? icon;
  final int count;
  final GlobalKey? tabKey;
}

/// Persistent wide-console group rail.
class _ConsoleGroupRail extends StatelessWidget {
  const _ConsoleGroupRail({
    required this.items,
    required this.activeId,
    required this.focused,
    required this.hintText,
    required this.onSelected,
    required this.scrollController,
  });

  final List<_ConsoleRailItem> items;
  final String? activeId;
  final bool focused;
  final String hintText;
  final ValueChanged<String?> onSelected;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return Container(
      key: LdCommandPalette.consoleRailKey,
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
                  'GROUPS',
                  style: TextStyle(
                    color: focused ? theme.primaryColor : theme.textMuted,
                    fontSize: theme.labelSize(LdSize.xs),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                if (focused) ...[
                  const SizedBox(width: 6),
                  Text(
                    '↑↓',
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
              controller: scrollController,
              fadeColor: theme.neutralShade(1),
              topScrimExtent: 0,
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                children: [
                  for (final item in items)
                    LdListItem(
                      key: LdCommandPalette.consoleGroupKey(item.id ?? '__all__'),
                      active: item.id == activeId,
                      onPressed: () => onSelected(item.id),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      borderRadius: theme.radius(LdSize.s),
                      leading: item.icon == null
                          ? null
                          : Icon(
                              item.icon,
                              size: 14,
                              color: item.id == activeId ? theme.primaryColor : theme.textMuted,
                            ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          color: item.id == activeId ? theme.text : theme.textMuted,
                          fontSize: theme.labelSize(LdSize.s),
                          fontWeight: item.id == activeId ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      trailing: Text(
                        '${item.count}',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: theme.labelSize(LdSize.xs),
                        ),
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
              hintText,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: theme.labelSize(LdSize.xs),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Phone-width horizontal tab strip that replaces the group rail.
class _ConsoleGroupTabs extends StatelessWidget {
  const _ConsoleGroupTabs({
    required this.items,
    required this.activeId,
    required this.focused,
    required this.onSelected,
    required this.scrollController,
  });

  final List<_ConsoleRailItem> items;
  final String? activeId;
  final bool focused;
  final ValueChanged<String?> onSelected;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return AnimatedContainer(
      key: LdCommandPalette.consoleTabsKey,
      duration: ldDisableAnimations ? Duration.zero : const Duration(milliseconds: 90),
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(
            color: focused ? theme.primaryColor : theme.border,
            width: focused ? 2 : theme.borderWidth,
          ),
        ),
      ),
      child: LdScrollEdgeFade(
        axis: Axis.horizontal,
        controller: scrollController,
        fadeColor: theme.surface,
        child: SingleChildScrollView(
          controller: scrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                KeyedSubtree(
                  key: LdCommandPalette.consoleGroupKey(
                    items[i].id ?? '__all__',
                  ),
                  child: _ConsoleTab(
                    key: items[i].tabKey,
                    item: items[i],
                    active: items[i].id == activeId,
                    onTap: () => onSelected(items[i].id),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsoleTab extends StatelessWidget {
  const _ConsoleTab({
    super.key,
    required this.item,
    required this.active,
    required this.onTap,
  });

  final _ConsoleRailItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: LdTag(
          color: active ? theme.primary : theme.palette.neutral,
          size: LdSize.xs,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.icon != null) ...[
                Icon(item.icon, size: 11),
                const SizedBox(width: 4),
              ],
              Text(item.title),
              const SizedBox(width: 5),
              Text(
                '${item.count}',
                style: TextStyle(
                  color: theme.textMuted,
                  fontSize: theme.labelSize(LdSize.xs),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom strip showing the selected command's details.
class _ConsoleDetailStrip extends StatelessWidget {
  const _ConsoleDetailStrip({
    required this.item,
    required this.compact,
  });

  final LdCommandItem? item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final command = item;
    final accent = command?.color?.center(theme.isDark) ?? theme.primaryColor;
    final accentText = command?.color == null
        ? theme.primaryColorText
        : command!.color!.center(theme.isDark).computeLuminance() > 0.5
            ? Colors.black
            : Colors.white;

    return Container(
      key: LdCommandPalette.consoleDetailKey,
      color: theme.neutralShade(1),
      padding: EdgeInsets.fromLTRB(
        compact ? 10 : 18,
        compact ? 10 : 11,
        compact ? 10 : 18,
        compact ? 10 : 11,
      ),
      child: Row(
        children: [
          if (command == null)
            Text(
              'No command selected',
              style: TextStyle(
                color: theme.textMuted,
                fontSize: theme.paragraphSize(LdSize.s),
              ),
            )
          else ...[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: theme.radius(LdSize.s),
              ),
              child: IconTheme(
                data: IconThemeData(color: accent, size: 16),
                child: command.leading ?? const Icon(LucideIcons.terminal),
              ),
            ),
            SizedBox(width: compact ? 10 : 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(theme, command),
                  const SizedBox(height: 2),
                  _subtitle(theme, command),
                ],
              ),
            ),
            SizedBox(width: compact ? 8 : 16),
            for (final shortcut in command.shortcuts.whereType<SingleActivator>())
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: LdShortcutIndicator(shortcut: shortcut),
              ),
            if (!compact) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: theme.radius(LdSize.xs),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      command.children.isNotEmpty ? 'Open' : 'Run',
                      style: TextStyle(
                        color: accentText,
                        fontSize: theme.labelSize(LdSize.xs),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      LucideIcons.cornerDownLeft,
                      size: 12,
                      color: accentText,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _title(LdTheme theme, LdCommandItem command) {
    final style = TextStyle(
      color: command.color == null ? theme.text : command.color!.center(theme.isDark),
      fontSize: theme.labelSize(LdSize.s),
      fontWeight: FontWeight.w700,
    );

    if (command.titleText.isNotEmpty) {
      return Text(
        command.titleText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    return DefaultTextStyle.merge(
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: command.title,
    );
  }

  Widget _subtitle(LdTheme theme, LdCommandItem command) {
    final style = TextStyle(
      color: theme.textMuted,
      fontSize: theme.paragraphSize(LdSize.xs),
    );

    if (command.children.isNotEmpty) {
      return Text(
        'Opens ${command.children.length} options — press ↵ to continue',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    if (command.subtitleText.isNotEmpty) {
      return Text(
        command.subtitleText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    if (command.subtitle != null) {
      return DefaultTextStyle.merge(
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: command.subtitle!,
      );
    }

    return const SizedBox.shrink();
  }
}
