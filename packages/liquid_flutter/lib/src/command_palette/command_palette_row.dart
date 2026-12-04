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
      onPressed: activatable ? onTap : null,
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
      subtitle: subtitle == null
          ? null
          : DefaultTextStyle.merge(
              style: TextStyle(color: theme.textMuted),
              child: subtitle,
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
      row = Semantics(
        key: ValueKey<String>('LdCommandPalette.disabledSemantics.${item.id}'),
        container: true,
        enabled: false,
        child: IgnorePointer(
          child: Opacity(opacity: 0.45, child: row),
        ),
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
        supplemental = _LdCommandSubmitResult(
          command: command,
          controller: submit!,
          result: state!.result,
          epoch: paletteController.submitResultEpoch(command.id),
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
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: supplemental,
        ),
      ],
    );
  }
}

/// Caches the result widget for one loading→result edge.
///
/// Submit controllers also notify for unrelated changes (for example
/// [LdSubmitController.disabled]). Keeping the built result tied to
/// [LdCommandPaletteController.submitResultEpoch] prevents those notifications
/// from re-running the result builder.
class _LdCommandSubmitResult extends StatefulWidget {
  const _LdCommandSubmitResult({
    required this.command,
    required this.controller,
    required this.result,
    required this.epoch,
  });

  final LdSubmitCommand<dynamic> command;
  final LdSubmitController<dynamic, dynamic> controller;
  final dynamic result;
  final int epoch;

  @override
  State<_LdCommandSubmitResult> createState() => _LdCommandSubmitResultState();
}

class _LdCommandSubmitResultState extends State<_LdCommandSubmitResult> {
  Widget? _cached;

  @override
  void didUpdateWidget(covariant _LdCommandSubmitResult oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch || oldWidget.command.id != widget.command.id) {
      _cached = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _cached ??= widget.command._buildResult(
      context,
      widget.result,
      widget.controller,
    );
  }
}
