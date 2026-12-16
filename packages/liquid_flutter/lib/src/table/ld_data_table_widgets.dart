part of 'ld_data_table.dart';

/// One position in the table body.
///
/// A slot either holds a paginator item whose value is loaded, or it is a gap
/// that renders a skeleton and requests the page behind [position].
class _LdDataTableSlot<T extends Identifiable> {
  final int position;
  final LdPaginatorItem<T>? item;

  const _LdDataTableSlot({required this.position, this.item});
}

/// Centered indicator appended below the Rows while another page loads.
class _LdDataTableLoadingMore extends StatelessWidget {
  const _LdDataTableLoadingMore({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: theme.pad(size: LdSize.m),
      child: Center(
        child: LdAnimatedLoadingGradient(height: theme.labelSize(LdSize.s), width: theme.labelSize(LdSize.s) * 6),
      ),
    );
  }
}

/// Icon-only previous/next button of the paged footer.
class _PaginationButton extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final String semanticsLabel;
  final bool enabled;
  final VoidCallback? onPressed;

  const _PaginationButton({
    required this.buttonKey,
    required this.icon,
    required this.semanticsLabel,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: LdButton.outline(
          key: buttonKey,
          size: LdSize.s,
          disabled: !enabled,
          onPressed: onPressed ?? () {},
          child: Icon(icon),
        ),
      ),
    );
  }
}

/// Reports the intrinsic width of its [child] laid out with unbounded main-axis
/// constraints.
class _MeasuredWidget extends StatelessWidget {
  final Widget child;
  final ValueChanged<double> onWidth;

  const _MeasuredWidget({super.key, required this.child, required this.onWidth});

  @override
  Widget build(BuildContext context) {
    return SizeReportingWidget(
      onSizeChange: (size) => onWidth(size.width),
      child: Row(mainAxisSize: MainAxisSize.min, children: [child]),
    );
  }
}

/// The header row of an [LdDataTable].
///
/// Rendered above the vertically scrolling body inside the table's single
/// horizontal scroll context, so it stays pinned while rows scroll and can
/// never drift horizontally from them.
class _LdDataTableHeader<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;

  /// Width of the leading reorder grip Column, or `0` when reordering is off.
  final double reorderWidth;

  /// Width of the leading selection column, or `0` when selection is hidden.
  final double selectionWidth;

  /// Width of the trailing actions Column, or `0` when no Row has actions.
  final double actionsWidth;

  /// Whether every loaded Row is selected.
  final bool allSelected;

  /// Selects or deselects all visible Rows, or `null` when no header control is
  /// rendered (single-select mode or hidden selection).
  final ValueChanged<bool>? onSelectAllChanged;

  final bool hasFiller;

  /// Whether sortable Columns render as sort controls.
  ///
  /// Disabled while a reorder-owned sort owns the Row order, so headers do not
  /// offer a sort the table cannot apply.
  final bool sortingEnabled;

  final LdSortOptionDirection? Function(LdDataTableColumn<T> column) sortDirectionFor;
  final ValueChanged<LdDataTableColumn<T>> onSortColumn;

  const _LdDataTableHeader({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.allSelected,
    required this.onSelectAllChanged,
    required this.hasFiller,
    required this.sortingEnabled,
    required this.sortDirectionFor,
    required this.onSortColumn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final textStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s);
    final verticalPadding = _rowVerticalPadding(density) + 2;

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(color: theme.border, width: theme.borderWidth),
        ),
      ),
      // The vertical padding lives inside each header cell (below), so the whole
      // cell — not just its label or control — is the hit target and the
      // hover/focus highlight covers the padded area. `IntrinsicHeight` plus
      // `stretch` then makes every cell exactly as tall as the header, which is
      // what turns the leading selection cell into a full-height target.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (reorderWidth > 0)
              SizedBox(
                key: const ValueKey('ld-data-table-reorder-header'),
                width: reorderWidth,
                child: const SizedBox.shrink(),
              ),
            if (selectionWidth > 0) _buildSelectionCell(context, verticalPadding),
            for (var index = 0; index < columns.length; index++)
              SizedBox(
                width: widths[index],
                child: sortingEnabled && columns[index].isSortable
                    ? _LdDataTableSortHeader<T>(
                        key: ValueKey('ld-data-table-sort-${columns[index].name}'),
                        column: columns[index],
                        direction: sortDirectionFor(columns[index]),
                        textStyle: textStyle,
                        verticalPadding: verticalPadding,
                        onPressed: () => onSortColumn(columns[index]),
                      )
                    : _LdDataTableHeaderLabel<T>(
                        column: columns[index],
                        textStyle: textStyle,
                        verticalPadding: verticalPadding,
                      ),
              ),
            if (actionsWidth > 0)
              SizedBox(
                key: const ValueKey('ld-data-table-actions-header'),
                width: actionsWidth,
                child: const SizedBox.shrink(),
              ),
            if (hasFiller) const Spacer(),
          ],
        ),
      ),
    );
  }

  /// Leading header cell that hosts the select-all control.
  ///
  /// The entire padded cell toggles select-all, not only the small checkbox, so
  /// the header behaves like a full-height target. A tap on the checkbox itself
  /// still wins the gesture arena and toggles exactly once.
  Widget _buildSelectionCell(BuildContext context, double verticalPadding) {
    final selectAll = onSelectAllChanged;
    return SizedBox(
      width: selectionWidth,
      child: selectAll == null
          ? const SizedBox.shrink()
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => selectAll(!allSelected),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: verticalPadding),
                  child: _LdDataTableLeadingCell(
                    child: _LdDataTableSelectionControl(
                      controlKey: const ValueKey('ld-data-table-select-all'),
                      mode: LdDataTableSelectionMode.multi,
                      checked: allSelected,
                      semanticsLabel: LiquidLocalizations.of(context).select,
                      onChanged: selectAll,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// A non-sortable header cell, announced as a header.
///
/// A Column with an explicit [LdDataTableColumn.semanticsLabel] replaces the
/// visible label for assistive technology; otherwise the rendered header (text,
/// icon or rich label) is merged into the header node unchanged.
class _LdDataTableHeaderLabel<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final TextStyle textStyle;

  /// Vertical padding that keeps the header and the Rows optically aligned.
  final double verticalPadding;

  const _LdDataTableHeaderLabel({required this.column, required this.textStyle, required this.verticalPadding});

  @override
  Widget build(BuildContext context) {
    final label = column.semanticsLabel;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Semantics(
        header: true,
        container: true,
        label: label,
        excludeSemantics: label != null,
        child: _LdDataTableCell<T>(column: column, maxLines: 1, textStyle: textStyle, child: column.header(context)),
      ),
    );
  }
}

/// A sortable header cell: the Column label plus a direction indicator.
///
/// The whole cell is a focusable, button-like control. Unsorted sortable
/// Columns show a muted neutral affordance; the active Column shows an
/// ascending or descending arrow.
class _LdDataTableSortHeader<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final LdSortOptionDirection? direction;
  final TextStyle textStyle;

  /// Vertical padding that keeps the header and the Rows optically aligned.
  final double verticalPadding;
  final VoidCallback onPressed;

  const _LdDataTableSortHeader({
    super.key,
    required this.column,
    required this.direction,
    required this.textStyle,
    required this.verticalPadding,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final label = column.semanticsLabel ?? column.name;
    // A screen reader has to hear the current direction even when the Column is
    // not the active sort Column, so unsorted is an explicit value instead of a
    // missing one.
    final directionValue = switch (direction) {
      LdSortOptionDirection.asc => localizations.sortAscending,
      LdSortOptionDirection.desc => localizations.sortDescending,
      null => localizations.notSorted,
    };
    final icon = switch (direction) {
      LdSortOptionDirection.asc => LucideIcons.arrowUp,
      LdSortOptionDirection.desc => LucideIcons.arrowDown,
      null => LucideIcons.arrowUpDown,
    };

    // The vertical padding is part of the content, so the touchable surface and
    // its hover/focus highlight span the whole cell instead of only the label.
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.paddingSize(size: LdSize.s),
        vertical: verticalPadding,
      ),
      child: Row(
        mainAxisAlignment: _headerMainAxisAlignment(column.alignment),
        children: [
          Flexible(
            child: DefaultTextStyle(
              style: textStyle,
              textHeightBehavior: _tableTextHeightBehavior,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: column.header(context),
            ),
          ),
          SizedBox(width: _sortIconGap(theme)),
          Icon(icon, size: _sortIconSize(theme), color: direction == null ? theme.textMuted : theme.text),
        ],
      ),
    );

    return LdTouchableSurface(
      onPressed: onPressed,
      child: content,
      builder: (context, status, child) {
        final highlighted = status.hovering || status.focus || status.pressed;
        return Semantics(
          container: true,
          header: true,
          button: true,
          focused: status.focus,
          label: label,
          value: directionValue,
          hint: direction == null ? localizations.sort : null,
          onTap: onPressed,
          excludeSemantics: true,
          child: Container(color: highlighted ? neutralGhostColor(theme, status).surface : null, child: child),
        );
      },
    );
  }
}

/// Main-axis alignment for a header label plus its sort indicator.
MainAxisAlignment _headerMainAxisAlignment(Alignment alignment) {
  if (alignment.x > _headerAlignmentTolerance) return MainAxisAlignment.end;
  if (alignment.x < -_headerAlignmentTolerance) return MainAxisAlignment.start;
  return MainAxisAlignment.center;
}

/// Gap between a header label and its sort indicator.
double _sortIconGap(LdTheme theme) => theme.paddingSize(size: LdSize.xs);

/// Size of the header sort indicator, derived from the label size.
double _sortIconSize(LdTheme theme) => theme.labelSize(LdSize.s) * 1.2;

class _LdDataTableRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double selectionWidth;
  final double actionsWidth;
  final List<Widget> actions;
  final bool hasFiller;
  final bool isOdd;

  /// Whether this Row renders its striped (odd) background.
  final bool striped;
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Handles a tap on the Row body, including Shift and Cmd/Ctrl pathways.
  ///
  /// `null` falls back to [onRowPressed], which keeps Rows without selection
  /// behaving exactly as before.
  final VoidCallback? onRowBodyActivated;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  /// Roving focus node owned by the table, so arrow navigation can move focus
  /// between Rows and remember it across rebuilds.
  final FocusNode? focusNode;

  /// Width of the leading reorder grip cell, or `0` when reordering is off.
  final double reorderWidth;

  /// The drag grip rendered in the leading reorder cell, or `null`.
  final Widget? reorderGrip;

  const _LdDataTableRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.actions,
    required this.hasFiller,
    required this.isOdd,
    required this.striped,
    required this.onRowPressed,
    this.onRowBodyActivated,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
    this.focusNode,
    this.reorderWidth = 0,
    this.reorderGrip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final verticalPadding = _rowVerticalPadding(density);
    final textStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);

    Widget buildRow(LdColorBundle? colors) {
      final rawBaseColor = colors?.surface ?? context.surfaceColor;
      final baseColor = striped ? _stripedRowBackground(theme, rawBaseColor) : rawBaseColor;
      final rowContainer = Container(
        color: isSelected ? _selectedRowBackground(theme, baseColor) : baseColor,
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (reorderGrip != null)
              SizedBox(
                width: reorderWidth,
                child: _LdDataTableLeadingCell(child: reorderGrip!),
              ),
            // The selection control itself lives in the full-height overlay
            // below, so a Row only reserves the Column's width here.
            if (showSelectionControl) SizedBox(width: selectionWidth),
            for (var index = 0; index < columns.length; index++)
              SizedBox(
                width: widths[index],
                child: _LdDataTableCell(
                  column: columns[index],
                  maxLines: columns[index].maxLines,
                  textStyle: textStyle,
                  child: columns[index].cell(context, row),
                ),
              ),
            if (actionsWidth > 0 && actions.isNotEmpty)
              SizedBox(
                key: ValueKey('ld-data-table-actions-${row.id}'),
                width: actionsWidth,
                child: _LdDataTableActionCell<T, IdType>(row: row, actions: actions),
              ),
            if (hasFiller) const Spacer(),
          ],
        ),
      );

      if (!showSelectionControl) return rowContainer;

      // The leading selection cell spans the whole Row height — including the
      // vertical padding — so the Row can be selected without hitting the small
      // checkbox exactly. A tap on the checkbox still wins the gesture arena, so
      // it never toggles twice.
      return Stack(
        children: [
          rowContainer,
          PositionedDirectional(
            start: reorderGrip != null ? reorderWidth : 0,
            top: 0,
            bottom: 0,
            width: selectionWidth,
            child: _LdDataTableRowSelectionCell(
              onTap: () => onSelectionChanged(!isSelected),
              child: _LdDataTableSelectionControl(
                controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                mode: selectionMode,
                checked: isSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: onSelectionChanged,
              ),
            ),
          ),
        ],
      );
    }

    final onPressed = onRowPressed;
    final onBodyTap = onRowBodyActivated ?? (onPressed == null ? null : () => onPressed(context, row));
    final rowKey = ValueKey('ld-data-table-row-${row.id}');
    final indicatorKey = ValueKey('ld-data-table-row-focus-${row.id}');

    if (onPressed == null) {
      Widget content = buildRow(null);
      if (onBodyTap != null) {
        // Selection-only Rows are still tappable; without a primary action a
        // plain tap toggles the Row (see `_onRowBodyActivated`).
        content = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onBodyTap, child: content);
      }
      return _wrapRowSemantics(
        context,
        _LdDataTableRowFocus(
          key: rowKey,
          focusNode: focusNode,
          indicatorKey: indicatorKey,
          ownFocus: true,
          onActivate: onBodyTap,
          child: content,
        ),
      );
    }

    return _wrapRowSemantics(
      context,
      LdTouchableSurface(
        key: rowKey,
        focusNode: focusNode,
        isOdd: isOdd,
        // Roving focus survives taps on other Rows' controls and on the header;
        // a tap on an actual focusable widget still moves focus by itself.
        allowTapOutside: true,
        onPressedKeys: _rowActivationKeys,
        onPressed: onBodyTap ?? () => onPressed(context, row),
        builder: (context, status, child) {
          return _LdDataTableRowFocus(
            focusNode: focusNode,
            indicatorKey: indicatorKey,
            child: buildRow(neutralGhostColor(theme, status)),
          );
        },
      ),
    );
  }

  /// Exposes the Row's selected state and primary action to assistive
  /// technology without replacing the semantics of the Cells and controls it
  /// contains.
  Widget _wrapRowSemantics(BuildContext context, Widget child) {
    final onPressed = onRowPressed;
    return Semantics(
      key: ValueKey('ld-data-table-row-semantics-${row.id}'),
      container: true,
      selected: showSelectionControl ? isSelected : null,
      button: onPressed != null,
      onTap: onPressed == null ? null : () => onPressed(context, row),
      child: child,
    );
  }
}

class _LdDataTableCell<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final Widget child;
  final int maxLines;
  final TextStyle textStyle;

  const _LdDataTableCell({required this.column, required this.child, required this.maxLines, required this.textStyle});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final content = DefaultTextStyle(
      style: textStyle,
      textHeightBehavior: _tableTextHeightBehavior,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      softWrap: maxLines > 1,
      child: child,
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(
        alignment: column.alignment,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: column.maxWidth ?? double.infinity),
          child: content,
        ),
      ),
    );
  }
}

/// Pads and aligns a Row's actions inside the reserved trailing Column.
class _LdDataTableActionCell<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<Widget> actions;

  const _LdDataTableActionCell({required this.row, required this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(
        alignment: Alignment.centerRight,
        child: _LdDataTableActions<T, IdType>(row: row, actions: actions),
      ),
    );
  }
}

/// Lays a Row's actions out on one line, moving the ones that do not fit into
/// an ellipsis menu.
///
/// [LdOverflowView] keeps every action on the same line and reports which ones
/// were moved off stage, so the Row height stays the height of a single action
/// whether or not the menu is shown.
class _LdDataTableActions<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<Widget> actions;

  const _LdDataTableActions({required this.row, required this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final spacing = theme.paddingSize(size: LdSize.xs);

    return LdOverflowView(
      spacing: spacing,
      crossAxisAlignment: CrossAxisAlignment.center,
      builder: (context, overflowedChildIndices) {
        if (overflowedChildIndices.isEmpty) return const SizedBox.shrink();
        return _LdDataTableActionOverflowMenu<T, IdType>(
          key: ValueKey('ld-data-table-actions-overflow-${row.id}'),
          actions: [for (final index in overflowedChildIndices) actions[index]],
        );
      },
      children: actions,
    );
  }
}

/// The ellipsis trigger and menu that holds the actions that did not fit.
class _LdDataTableActionOverflowMenu<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final List<Widget> actions;

  const _LdDataTableActionOverflowMenu({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return LdContextMenu(
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: true,
      // The menu is a route above the table, so it needs the surface context
      // that every Liquid control reads (buttons would throw without it).
      menuProviders: (context) => [Provider<LdSurfaceInfo>.value(value: LdSurfaceInfo.of(context))],
      builder: (context, isShuttle, open, isOpen, child) =>
          LdButton.ghost(size: LdSize.s, active: isOpen, onPressed: open, child: const Icon(LucideIcons.ellipsis)),
      menuBuilder: (context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _actionOverflowMenuMaxWidth),
        child: LdButtonConfigProvider(
          config: const LdButtonConfig(
            mode: LdButtonMode.ghost,
            disableSqueeze: true,
            alignment: MainAxisAlignment.start,
            width: double.infinity,
            borderRadius: BorderRadius.zero,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ),
    );
  }
}

class _LdDataTableLoading<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double reorderWidth;
  final double selectionWidth;
  final double actionsWidth;
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.rowCount,
    required this.showSeparators,
  });

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: rowCount,
      itemBuilder: (context, index) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showSeparators && index > 0) const LdDivider(),
            _LdDataTableSkeletonRow<T>(
              columns: columns,
              density: density,
              widths: widths,
              reorderWidth: reorderWidth,
              selectionWidth: selectionWidth,
              actionsWidth: actionsWidth,
            ),
          ],
        );
      },
    );
  }
}

class _LdDataTableSkeletonRow<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double reorderWidth;
  final double selectionWidth;
  final double actionsWidth;

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final barHeight = theme.labelSize(LdSize.s);
    final padding = theme.paddingSize(size: LdSize.s);

    return Container(
      padding: EdgeInsets.symmetric(vertical: _rowVerticalPadding(density)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (reorderWidth > 0)
            SizedBox(
              width: reorderWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
          if (selectionWidth > 0)
            SizedBox(
              width: selectionWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
          for (var index = 0; index < columns.length; index++)
            SizedBox(
              width: widths[index],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: columns[index].alignment,
                  child: LdAnimatedLoadingGradient(
                    height: barHeight,
                    width: math.min(barHeight * 6, math.max(0, widths[index] - padding * 2)),
                  ),
                ),
              ),
            ),
          if (actionsWidth > 0)
            SizedBox(
              width: actionsWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

double _rowVerticalPadding(LdTableDensity density) {
  return switch (density) {
    LdTableDensity.squeezed => 2,
    LdTableDensity.compact => 4,
    LdTableDensity.normal => 6,
    LdTableDensity.relaxed => 8,
  };
}

/// The Columns that participate in Compact Rows, in declaration order.
List<LdDataTableColumn<T>> _compactColumns<T>(List<LdDataTableColumn<T>> columns) {
  return [
    for (final column in columns)
      if (!column.hideInCompact) column,
  ];
}

/// Spacing between the title and the label/value lines of a Compact Row.
LdSize _compactSpacing(LdTableDensity density) {
  return switch (density) {
    LdTableDensity.squeezed => LdSize.xs,
    LdTableDensity.compact => LdSize.s,
    LdTableDensity.normal => LdSize.s,
    LdTableDensity.relaxed => LdSize.m,
  };
}

/// Inner padding of a Compact Row, derived from [density].
EdgeInsets _compactPadding(LdTheme theme, LdTableDensity density) {
  return theme.pad(
    size: switch (density) {
      LdTableDensity.squeezed => LdSize.xs,
      LdTableDensity.compact => LdSize.s,
      LdTableDensity.normal => LdSize.m,
      LdTableDensity.relaxed => LdSize.l,
    },
  );
}

/// One Compact Row: a card derived from the same Columns as the table.
///
/// The first non-hidden Column provides the title. Every remaining non-hidden
/// Column renders a label/value line, using the Column's [compactLabel]
/// override (falling back to its header) and [compactCell] override (falling
/// back to its cell).
class _LdDataTableCompactRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final bool isOdd;

  /// Whether this Row renders its striped (odd) card background.
  final bool striped;
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Handles a tap on the card body, including Shift and Cmd/Ctrl pathways.
  final VoidCallback? onRowBodyActivated;
  final List<Widget> actions;
  final double? actionsWidthCap;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  /// Roving focus node owned by the table, shared with the table layout.
  final FocusNode? focusNode;

  /// The drag grip rendered at the start of the title line, or `null`.
  final Widget? reorderGrip;

  const _LdDataTableCompactRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.isOdd,
    required this.striped,
    required this.onRowPressed,
    this.onRowBodyActivated,
    required this.actions,
    required this.actionsWidthCap,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
    this.focusNode,
    this.reorderGrip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final visibleColumns = _compactColumns(columns);
    if (visibleColumns.isEmpty) return const SizedBox.shrink();

    final titleColumn = visibleColumns.first;
    final detailColumns = visibleColumns.skip(1);
    final spacing = _compactSpacing(density);
    final padding = _compactPadding(theme, density);
    final titleStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.m);
    final labelStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s, color: theme.textMuted);
    final valueStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);
    final controlSize = _selectionControlSize(theme);
    final selectionGap = theme.paddingSize(size: spacing);
    final gripGap = reorderGrip == null ? 0.0 : controlSize + selectionGap;

    // The title keeps its own line so a leading selection control (#215) and
    // trailing actions (#217) can join it later. The touchable surface below
    // owns the card's roving focus node (#219).
    final content = LdAutoSpace(
      defaultSpacing: spacing,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Reserve room for the trailing actions on the title line. Without
            // an explicit cap actions get at most 60% of the card so the title
            // stays readable; the rest overflows into the ellipsis menu.
            final maxActions = constraints.maxWidth * _compactActionsWidthFraction;
            final reserved = actions.isEmpty ? 0.0 : math.min(actionsWidthCap ?? maxActions, maxActions);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (reorderGrip != null) ...[reorderGrip!, SizedBox(width: selectionGap)],
                // The control itself lives in the full-height overlay below, so
                // the title line only reserves the leading cell's width here.
                if (showSelectionControl) ...[SizedBox(width: controlSize + selectionGap)],
                Expanded(
                  child: DefaultTextStyle(
                    style: titleStyle,
                    textHeightBehavior: _tableTextHeightBehavior,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    child: (titleColumn.compactCell ?? titleColumn.cell)(context, row),
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  SizedBox(width: theme.paddingSize(size: spacing)),
                  SizedBox(
                    key: ValueKey('ld-data-table-actions-${row.id}'),
                    width: reserved,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _LdDataTableActions<T, IdType>(row: row, actions: actions),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        for (final column in detailColumns)
          _LdDataTableCompactLine(
            label: (column.compactLabel ?? column.header)(context),
            value: (column.compactCell ?? column.cell)(context, row),
            alignment: column.alignment,
            maxLines: column.maxLines,
            labelStyle: labelStyle,
            valueStyle: valueStyle,
            spacing: theme.paddingSize(size: spacing),
          ),
      ],
    );

    final onPressed = onRowPressed;
    final onBodyTap = onRowBodyActivated ?? (onPressed == null ? null : () => onPressed(context, row));
    final rowKey = ValueKey('ld-data-table-row-${row.id}');
    final indicatorKey = ValueKey('ld-data-table-row-focus-${row.id}');
    Widget buildCard(Color rawBaseColor) {
      final baseColor = striped ? _stripedRowBackground(theme, rawBaseColor) : rawBaseColor;
      final Color? cardColor;
      if (isSelected) {
        cardColor = _selectedRowBackground(theme, baseColor);
      } else if (striped) {
        cardColor = baseColor;
      } else {
        cardColor = null;
      }
      final padded = cardColor == null
          ? Padding(padding: padding, child: content)
          : Container(color: cardColor, padding: padding, child: content);

      // The leading selection cell spans the whole card height — including the
      // card padding — so the Row can be selected without hitting the small
      // checkbox exactly. A tap on the checkbox still wins the gesture arena,
      // so it never toggles twice. Both the plain and the touchable surface
      // branches share this construction so selection controls never disappear
      // when a Row has a primary action.
      if (!showSelectionControl) return padded;
      return Stack(
        children: [
          padded,
          PositionedDirectional(
            start: padding.left + gripGap,
            top: 0,
            bottom: 0,
            width: controlSize + selectionGap,
            child: _LdDataTableCompactSelectionCell(
              topPadding: padding.top,
              onTap: () => onSelectionChanged(!isSelected),
              child: _LdDataTableSelectionControl(
                controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                mode: selectionMode,
                checked: isSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: onSelectionChanged,
              ),
            ),
          ),
        ],
      );
    }

    Widget cardBody() {
      final body = buildCard(context.surfaceColor);
      if (onBodyTap == null) return body;
      return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onBodyTap, child: body);
    }

    return Semantics(
      key: ValueKey('ld-data-table-row-semantics-${row.id}'),
      container: true,
      selected: showSelectionControl ? isSelected : null,
      button: onPressed != null,
      onTap: onPressed == null ? null : () => onPressed(context, row),
      child: LdCard(
        padding: EdgeInsets.zero,
        child: onPressed == null
            ? _LdDataTableRowFocus(
                key: rowKey,
                focusNode: focusNode,
                indicatorKey: indicatorKey,
                borderRadius: theme.radius(LdSize.m),
                ownFocus: true,
                onActivate: onBodyTap,
                child: cardBody(),
              )
            : LdTouchableSurface(
                key: rowKey,
                focusNode: focusNode,
                isOdd: isOdd,
                allowTapOutside: true,
                onPressedKeys: _rowActivationKeys,
                onPressed: onBodyTap ?? () => onPressed(context, row),
                builder: (context, status, child) {
                  final base = neutralGhostColor(theme, status).surface;
                  return _LdDataTableRowFocus(
                    focusNode: focusNode,
                    indicatorKey: indicatorKey,
                    borderRadius: theme.radius(LdSize.m),
                    child: buildCard(base),
                  );
                },
              ),
      ),
    );
  }
}

/// A label/value line of a Compact Row.
class _LdDataTableCompactLine extends StatelessWidget {
  final Widget label;
  final Widget value;
  final Alignment alignment;
  final int maxLines;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final double spacing;

  const _LdDataTableCompactLine({
    required this.label,
    required this.value,
    required this.alignment,
    required this.maxLines,
    required this.labelStyle,
    required this.valueStyle,
    required this.spacing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DefaultTextStyle(
            style: labelStyle,
            textHeightBehavior: _tableTextHeightBehavior,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: label,
          ),
        ),
        SizedBox(width: spacing),
        Flexible(
          flex: 2,
          child: Align(
            alignment: alignment,
            child: DefaultTextStyle(
              style: valueStyle,
              textHeightBehavior: _tableTextHeightBehavior,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              softWrap: maxLines > 1,
              child: value,
            ),
          ),
        ),
      ],
    );
  }
}

/// Skeleton Compact Row shown while rows are loading.
class _LdDataTableCompactSkeleton extends StatelessWidget {
  final LdTableDensity density;
  final int lineCount;

  const _LdDataTableCompactSkeleton({required this.density, required this.lineCount});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final spacing = _compactSpacing(density);
    final padding = _compactPadding(theme, density);
    final titleHeight = theme.labelSize(LdSize.m);
    final lineHeight = theme.paragraphSize(LdSize.s);

    return LdCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: LdAutoSpace(
          defaultSpacing: spacing,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: LdAnimatedLoadingGradient(height: titleHeight, width: 140),
            ),
            for (var index = 0; index < lineCount; index++)
              Row(
                children: [
                  LdAnimatedLoadingGradient(height: lineHeight, width: 60),
                  const Spacer(),
                  LdAnimatedLoadingGradient(height: lineHeight, width: 40),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Size of the checkbox or radio used to select a Row.
double _selectionControlSize(LdTheme theme) => theme.labelSize(LdSize.s) * 1.5;

/// Fallback width of a single action before the measurement pass ran.
///
/// A leading control and an action slot are both square at this size, so this
/// reuses [_selectionControlSize] instead of duplicating the formula.
double _actionSlotWidth(LdTheme theme) => _selectionControlSize(theme);

/// Keys that activate the focused Row, matching [LdTouchableSurface]'s default.
final Set<LogicalKeyboardKey> _rowActivationKeys = {LogicalKeyboardKey.enter, LogicalKeyboardKey.space};

/// Paints a primary-coloured ring around the focused Row.
///
/// The ring is a foreground decoration so it never changes Row heights, and it
/// matches the focus surface that [neutralGhostColor] applies, which keeps the
/// indication visible in light and dark themes.
class _LdDataTableFocusRing extends StatelessWidget {
  const _LdDataTableFocusRing({super.key, required this.child, this.borderRadius = BorderRadius.zero});

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: theme.primaryColor, width: math.max(theme.borderWidth, 1) * 2),
      ),
      child: child,
    );
  }
}

/// Makes a Row focusable and visibly focused when it has no row action.
///
/// Rows with an [LdTouchableSurface] get their focus handling from the surface;
/// this wrapper gives action-less Rows the same roving focus and ring so
/// keyboard navigation works for browsing-only tables too.
class _LdDataTableRowFocus extends StatefulWidget {
  const _LdDataTableRowFocus({
    super.key,
    required this.focusNode,
    required this.indicatorKey,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.ownFocus = false,
    this.onActivate,
  });

  final FocusNode? focusNode;
  final Key indicatorKey;
  final Widget child;
  final BorderRadius borderRadius;

  /// Whether this widget inserts the [Focus] node itself.
  ///
  /// `false` is used for Rows whose focus is already owned by an
  /// [LdTouchableSurface]; this widget then only paints the focus ring.
  final bool ownFocus;

  /// Called when Enter or Space is pressed while this widget owns focus.
  ///
  /// Only used together with [ownFocus], for Rows without an
  /// [LdTouchableSurface] (for example selection-only Rows).
  final VoidCallback? onActivate;

  @override
  State<_LdDataTableRowFocus> createState() => _LdDataTableRowFocusState();
}

class _LdDataTableRowFocusState extends State<_LdDataTableRowFocus> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
    widget.focusNode?.addListener(_onFocusChanged);
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _LdDataTableRowFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      widget.focusNode?.addListener(_onFocusChanged);
    }
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChanged);
    FocusManager.instance.removeListener(_onFocusChanged);
    super.dispose();
  }

  /// Rebuilds only when the Row itself gained or lost primary focus.
  ///
  /// `hasFocus` would also flip when a descendant control takes focus, which
  /// would light the whole Row up just because its checkbox was checked.
  void _onFocusChanged() {
    if (!mounted) return;
    final focused = widget.focusNode?.hasPrimaryFocus ?? false;
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final content = _focused
        ? _LdDataTableFocusRing(key: widget.indicatorKey, borderRadius: widget.borderRadius, child: widget.child)
        : widget.child;
    if (!widget.ownFocus) return content;

    final node = widget.focusNode;
    if (node == null) return widget.child;

    return Focus(
      focusNode: node,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: widget.onActivate == null
          ? null
          : (node, event) {
              if (event is KeyDownEvent && _rowActivationKeys.contains(event.logicalKey)) {
                widget.onActivate!();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
      child: content,
    );
  }
}

/// The leading selection cell of a table Row, tappable over the whole Row height.
class _LdDataTableRowSelectionCell extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  const _LdDataTableRowSelectionCell({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _LdDataTableLeadingCell(child: child),
      ),
    );
  }
}

/// The leading selection cell of a Compact Row, tappable over the card height.
class _LdDataTableCompactSelectionCell extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  /// Distance from the top of the card to the title line's content.
  final double topPadding;

  const _LdDataTableCompactSelectionCell({required this.child, required this.onTap, required this.topPadding});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final size = _selectionControlSize(theme);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: size, height: size, child: child),
          ),
        ),
      ),
    );
  }
}

/// Base colour of a selected Row: a subtle primary tint over [base].
///
/// It keeps the hover and press colours from [neutralGhostColor] visible while
/// making the selection readable in light and dark themes.
Color _selectedRowBackground(LdTheme theme, Color base) {
  final tint = theme.primaryColor.withAlpha(theme.isDark ? 46 : 20);
  return Color.alphaBlend(tint, base);
}

/// Background of a striped (odd) Row: a barely-there neutral wash over [base].
///
/// The wash is a low-alpha black in light themes and white in dark themes, so
/// it reads on both surfaces while staying under the hover, press and selection
/// colours that are blended on top of it.
Color _stripedRowBackground(LdTheme theme, Color base) {
  final tint = (theme.isDark ? Colors.white : Colors.black).withAlpha(theme.isDark ? 16 : 8);
  return Color.alphaBlend(tint, base);
}

/// Pads a leading control (selection control or reorder grip) inside its cell.
class _LdDataTableLeadingCell extends StatelessWidget {
  final Widget child;

  const _LdDataTableLeadingCell({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
  }
}

/// The line that shows where a dragged Row will land.
///
/// It is painted on top of the edge of the Row at the insertion point, so it
/// never changes Row heights (and therefore never moves the Rows under the
/// pointer while a drag is in progress).
class _LdDataTableDropIndicator extends StatelessWidget {
  const _LdDataTableDropIndicator();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(key: const ValueKey('ld-data-table-drop-indicator'), height: 2, color: theme.primaryColor);
  }
}

/// The grip that starts a Row reorder drag.
///
/// Only the grip is draggable, never the Row body, so a drag cannot be
/// confused with a Row tap, a selection control or horizontal scrolling.
class _LdDataTableReorderGrip<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final int fromIndex;
  final void Function(T row, int fromIndex) onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnd;

  const _LdDataTableReorderGrip({
    super.key,
    required this.row,
    required this.fromIndex,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final iconSize = _selectionControlSize(theme);
    final grip = Icon(LucideIcons.gripVertical, size: iconSize, color: theme.textMuted);

    return Draggable<int>(
      data: fromIndex,
      maxSimultaneousDrags: 1,
      // The ghost follows the pointer, so the pointer (not the ghost's
      // top-left corner) decides the drop position.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: _LdDataTableDragFeedback(iconSize: iconSize),
      childWhenDragging: Opacity(opacity: 0.4, child: grip),
      onDragStarted: () => onDragStarted(row, fromIndex),
      onDragUpdate: onDragUpdate,
      onDragEnd: (_) => onDragEnd(),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Semantics(
          container: true,
          button: true,
          label: LiquidLocalizations.of(context).reorderRow,
          child: ExcludeSemantics(child: grip),
        ),
      ),
    );
  }
}

/// The small grip ghost that follows the pointer while a Row is dragged.
class _LdDataTableDragFeedback extends StatelessWidget {
  final double iconSize;

  const _LdDataTableDragFeedback({required this.iconSize});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: theme.pad(size: LdSize.xs),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: theme.radius(LdSize.xs),
          border: Border.all(color: theme.border, width: theme.borderWidth),
          boxShadow: [
            BoxShadow(
              color: theme.neutralShade(2),
              blurRadius: theme.paddingSize(size: LdSize.s),
            ),
          ],
        ),
        child: Icon(LucideIcons.gripVertical, size: iconSize, color: theme.text),
      ),
    );
  }
}

/// The control that toggles one Row (or every loaded Row) in or out of the
/// selection.
///
/// Multi-select renders a checkbox, single-select a radio. The control only
/// reports through [onChanged]; it has no internal state, so a controlled
/// selection is always reflected exactly as the parent provides it.
class _LdDataTableSelectionControl extends StatelessWidget {
  final LdDataTableSelectionMode mode;
  final bool checked;
  final String semanticsLabel;
  final ValueChanged<bool> onChanged;

  /// Key applied to the public checkbox/radio widget, so callers can target a
  /// Row's control without reaching into private widgets.
  final Key? controlKey;

  const _LdDataTableSelectionControl({
    required this.mode,
    required this.checked,
    required this.semanticsLabel,
    required this.onChanged,
    this.controlKey,
  });

  @override
  Widget build(BuildContext context) {
    final control = mode == LdDataTableSelectionMode.single
        ? LdRadio(key: controlKey, checked: checked, size: LdSize.s, onChanged: (_) => onChanged(true))
        : LdCheckbox(key: controlKey, checked: checked, size: LdSize.s, onChanged: onChanged);

    return Semantics(
      container: true,
      label: semanticsLabel,
      checked: checked,
      child: ExcludeSemantics(child: control),
    );
  }
}
