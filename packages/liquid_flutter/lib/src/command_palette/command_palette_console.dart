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

    return LdAutoBackground(
      key: LdCommandPalette.consoleRailKey,
      child: SizedBox(
        width: 218,
        child: Builder(
          builder: (context) {
            final railColor = context.surfaceColor;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: theme.pad(size: LdSize.m).copyWith(
                        bottom: theme.paddingSize(size: LdSize.s),
                      ),
                  child: Row(
                    children: [
                      LdText.lxs(
                        LiquidLocalizations.of(context).groups,
                        color: focused ? theme.primaryColor : theme.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                      if (focused) ...[
                        ldHSpacerXS,
                        LdText.lxs(
                          '↑↓',
                          color: theme.primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: LdScrollEdgeFade(
                    controller: scrollController,
                    fadeColor: railColor,
                    topScrimExtent: 0,
                    child: ListView(
                      controller: scrollController,
                      padding: EdgeInsets.symmetric(
                        horizontal: theme.paddingSize(size: LdSize.s),
                        vertical: theme.paddingSize(size: LdSize.xs),
                      ),
                      children: [
                        for (final item in items)
                          LdListItem(
                            key: LdCommandPalette.consoleGroupKey(item.id ?? '__all__'),
                            active: item.id == activeId,
                            onPressed: () => onSelected(item.id),
                            padding: EdgeInsets.symmetric(
                              horizontal: theme.paddingSize(size: LdSize.s),
                              vertical: theme.paddingSize(size: LdSize.xs),
                            ),
                            borderRadius: theme.radius(LdSize.s),
                            leading: item.icon == null ? null : LdAvatar(child: Icon(item.icon)),
                            title: Text(item.title),
                            trailing: LdMute(child: LdText.l('${item.count}')),
                          ),
                      ],
                    ),
                  ),
                ),
                const LdDivider(),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: theme.paddingSize(size: LdSize.m),
                    vertical: theme.paddingSize(size: LdSize.s),
                  ),
                  child: LdText.lxs(
                    hintText,
                    color: theme.textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            );
          },
        ),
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
      duration: _animationsEnabled(context) ? const Duration(milliseconds: 90) : Duration.zero,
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
                if (i > 0) ldHSpacerXS,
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
                Icon(item.icon),
                ldHSpacerXS,
              ],
              Text(item.title),
              ldHSpacerXS,
              LdMute(child: LdText.l('${item.count}')),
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
    final Color accentText;
    if (command?.color == null) {
      accentText = theme.primaryColorText;
    } else {
      accentText = command!.color!.contrastingText(
        accent,
        isDark: theme.isDark,
      );
    }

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
            LdText.ps(
              'No command selected',
              color: theme.textMuted,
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
                    LdText.lxs(
                      command.children.isNotEmpty ? 'Open' : 'Run',
                      color: accentText,
                      fontWeight: FontWeight.w700,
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
      return LdText.ls(
        command.titleText,
        color: style.color,
        fontWeight: FontWeight.w700,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
      return LdText.pxs(
        'Opens ${command.children.length} options — press ↵ to continue',
        color: style.color,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (command.subtitleText.isNotEmpty) {
      return LdText.pxs(
        command.subtitleText,
        color: style.color,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
