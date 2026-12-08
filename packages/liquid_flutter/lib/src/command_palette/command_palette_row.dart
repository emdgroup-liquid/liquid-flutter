part of 'command_palette.dart';

/// Shared command row used by every palette presentation.
///
/// Kept as one renderer so tiers, submit state and the console presentation can
/// extend the same row instead of forking it.
class LdCommandPaletteRow extends StatelessWidget {
  const LdCommandPaletteRow({
    super.key,
    required this.paletteController,
    required this.item,
    required this.selected,
    required this.onTap,
    this.onHover,
  });

  final LdCommandPaletteController paletteController;
  final LdCommandItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onHover;

  LdSubmitController<dynamic, dynamic>? _submitControllerFor(LdCommandItem item) {
    if (item is! LdSubmitCommand) return null;
    // Supplied controllers can be observed immediately, even before the
    // palette has activated them. Config-owned controllers appear in the
    // palette registry after the first activation.
    return item.controller ?? paletteController.submitControllerForId(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final submit = _submitControllerFor(item);
    if (submit == null) {
      return _buildRow(context, null);
    }

    return ListenableBuilder(
      listenable: submit,
      builder: (context, _) => _buildRow(context, submit),
    );
  }

  Widget _buildRow(
    BuildContext context,
    LdSubmitController<dynamic, dynamic>? submit,
  ) {
    final theme = LdTheme.of(context, listen: true);
    final accent = item.color?.center(theme.isDark) ?? theme.primaryColor;
    final state = submit?.state;
    final isLoading = state?.type == LdSubmitStateType.loading;
    final isError = state?.type == LdSubmitStateType.error;
    final isResult = state?.type == LdSubmitStateType.result;
    final activatable = paletteController._canActivate(item);

    final shortcuts = item.shortcuts.whereType<SingleActivator>().toList();
    Widget? subtitle;
    if (isLoading) {
      final loadingText = submit?.config.loadingText;
      if (loadingText != null) {
        subtitle = Text(loadingText);
      }
    } else {
      subtitle = item.subtitle;
    }

    final trailingChildren = <Widget>[
      if (item.trailing != null) item.trailing!,
      if (isLoading) ...[
        const LdLoader(size: 16),
        if (submit?.canCancel == true)
          LdButton.ghost(
            key: ValueKey<String>('LdCommandPalette.cancel.${item.id}'),
            size: LdSize.s,
            noFocusOnTap: true,
            autoLoading: false,
            onPressed: submit!.cancel,
            child: Text(LiquidLocalizations.of(context).cancel),
          ),
      ] else ...[
        for (final shortcut in shortcuts) LdShortcutIndicator(shortcut: shortcut),
        if (item.children.isNotEmpty)
          Icon(
            LucideIcons.chevronRight,
            size: 16,
            color: selected ? accent : theme.textMuted,
          ),
      ],
    ];

    Widget row = LdListItem(
      active: selected,
      disabled: item.disabled,
      onPressed: item.disabled ? () {} : (activatable ? onTap : null),
      color: item.color,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      borderRadius: theme.radius(LdSize.s),
      leading: item.leading == null
          ? null
          : IconTheme(
              data: IconThemeData(color: accent, size: 20),
              child: item.leading!,
            ),
      title: item.title,
      subtitle: subtitle,
      trailing: trailingChildren.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: trailingChildren,
            ).spaceS(),
    );

    if (item.disabled) {
      row = Semantics(
        key: ValueKey<String>('LdCommandPalette.disabledSemantics.${item.id}'),
        container: true,
        enabled: false,
        child: row,
      );
    } else if (onHover != null) {
      row = MouseRegion(onEnter: (_) => onHover!(), child: row);
    }

    Widget? supplemental;
    if (isError && state?.error != null) {
      supplemental = LdExceptionView(
        exception: state!.error!,
        retryController: submit!.retryController,
        direction: Axis.horizontal,
      );
    } else if (isResult) {
      final command = item;
      if (command is LdSubmitCommand &&
          command.resultDisposition == LdCommandDisposition.stayOpen &&
          command._hasResultRenderer) {
        supplemental = command._buildResult(
          context,
          state!.result,
          submit!,
        );
      }
    }

    if (supplemental == null) return row;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: EdgeInsets.fromLTRB(
            theme.paddingSize(size: LdSize.s),
            0,
            theme.paddingSize(size: LdSize.s),
            theme.paddingSize(size: LdSize.s),
          ),
          child: supplemental,
        ),
      ],
    );
  }
}
