part of 'ld_data_table.dart';

/// Table, compact card, body, slot, and state-view rendering.
extension _LdDataTableBuildMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
  /// Width of a leading control Column (the reorder grip or the selection cell).
  ///
  /// The control has a fixed icon size, so the width comes from the theme instead
  /// of a measurement pass, but it is part of the table width, the header, the
  /// Rows and the skeletons so every other Column stays aligned.
  double _leadingControlWidth(LdTheme theme) {
    return _selectionControlSize(theme) + theme.paddingSize(size: LdSize.s) * 2;
  }

  /// Builds the bounded/unbounded table (or Compact Rows) for [constraints].
  ///
  /// Extracted from [build] so the widget wiring and the layout math stay
  /// readable; it has no state of its own beyond the caches the state owns.
  Widget _buildTable(BuildContext context, BoxConstraints constraints) {
    final theme = LdTheme.of(context, listen: true);
    final rows = _loadedRows();
    final actionsByRow = _buildRowActions(context, rows);
    final hasActions = actionsByRow.values.any((actions) => actions.isNotEmpty);
    final actionsContentWidth = hasActions ? _resolveActionsContentWidth(theme) : 0.0;
    final actionsPadding = theme.paddingSize(size: LdSize.s) * 2;
    final actionsWidth = hasActions ? actionsContentWidth + actionsPadding : 0.0;
    final hasBoundedHeight = constraints.hasBoundedHeight;

    // Compact Rows never marquee-select; the table layout below sets these.
    _marqueeEnabled = false;
    _marqueeLeadingWidth = 0;

    if (_useCompactLayout(theme, constraints.maxWidth)) {
      return _buildCompactLayout(context, bounded: hasBoundedHeight, actionsByRow: actionsByRow);
    }

    final viewportWidth = constraints.maxWidth;
    final widths = _resolveColumnWidths(theme, viewportWidth);
    final reorderWidth = _reorderEnabled ? _leadingControlWidth(theme) : 0.0;
    final selectionWidth = _showSelectionControls ? _leadingControlWidth(theme) : 0.0;
    final contentWidth =
        reorderWidth + selectionWidth + widths.fold<double>(0, (sum, width) => sum + width) + actionsWidth;
    // Append a trailing filler when the table is narrower than the pane instead
    // of stretching honest content widths.
    final hasFiller = viewportWidth.isFinite && contentWidth < viewportWidth;
    final tableWidth = viewportWidth.isFinite ? math.max(viewportWidth, contentWidth) : contentWidth;

    final marqueeEnabled =
        _showSelectionControls && widget.selectionMode == LdDataTableSelectionMode.multi && theme.platform.isDesktop;
    _marqueeEnabled = marqueeEnabled;
    _marqueeLeadingWidth = reorderWidth + selectionWidth;

    final body = _buildBody(
      context,
      bounded: hasBoundedHeight,
      widths: widths,
      reorderWidth: reorderWidth,
      selectionWidth: selectionWidth,
      actionsWidth: actionsWidth,
      actionsByRow: actionsByRow,
      hasFiller: hasFiller,
    );

    final table = Stack(
      key: _marqueeStackKey,
      children: [
        // Header and body live in a single horizontal viewport, so their
        // horizontal offsets can never drift apart. Only the body scrolls
        // vertically, which keeps the header pinned.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Column(
              mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LdDataTableHeader<T>(
                  columns: widget.columns,
                  density: widget.density,
                  widths: widths,
                  reorderWidth: reorderWidth,
                  selectionWidth: selectionWidth,
                  actionsWidth: actionsWidth,
                  allSelected: _allLoadedSelected,
                  onSelectAllChanged: _showSelectionControls && widget.selectionMode == LdDataTableSelectionMode.multi
                      ? _onSelectAllChanged
                      : null,
                  hasFiller: hasFiller,
                  sortingEnabled: !_reorderEnabled,
                  sortDirectionFor: _sortDirectionFor,
                  onSortColumn: _cycleSort,
                ),
                if (hasBoundedHeight) Expanded(child: body) else body,
              ],
            ),
          ),
        ),
        _buildMeasurementTree(context, theme, rows, actionsByRow: actionsByRow),
        if (_marqueeRect != null) _buildMarqueeOverlay(theme, _marqueeRect!),
      ],
    );

    final interactiveTable = marqueeEnabled
        ? Listener(
            onPointerDown: _onMarqueePointerDown,
            onPointerMove: _onMarqueePointerMove,
            onPointerUp: _onMarqueePointerUp,
            onPointerCancel: _onMarqueePointerCancel,
            child: table,
          )
        : table;

    if (!_showPagedFooter) return interactiveTable;

    // The footer spans the viewport rather than the (possibly wider) table
    // content, so it never drifts with horizontal scrolling.
    return Column(
      mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasBoundedHeight) Expanded(child: interactiveTable) else interactiveTable,
        _buildPaginationFooter(context),
      ],
    );
  }

  /// The translucent rectangle painted while a marquee drag selects Rows.
  Widget _buildMarqueeOverlay(LdTheme theme, Rect rect) {
    return Positioned(
      left: rect.left,
      top: rect.top,
      width: math.max(rect.width, 1),
      height: math.max(rect.height, 1),
      child: IgnorePointer(
        child: Container(
          key: const ValueKey('ld-data-table-marquee'),
          decoration: BoxDecoration(
            color: theme.primaryColor.withAlpha(50),
            border: Border.all(color: theme.primaryColor),
          ),
        ),
      ),
    );
  }

  /// Whether rows are rendered as Compact Rows instead of a table.
  ///
  /// [LdDataTableLayout.auto] follows the theme's platform: mobile renders
  /// Compact Rows, desktop renders a table unless the pane is narrower than
  /// [LdDataTable.minTableWidth]. An explicit [LdDataTableLayout] always wins.
  bool _useCompactLayout(LdTheme theme, double viewportWidth) {
    switch (widget.layout) {
      case LdDataTableLayout.cards:
        return true;
      case LdDataTableLayout.table:
        return false;
      case LdDataTableLayout.auto:
        if (theme.platform.isMobile) return true;
        if (!theme.platform.isDesktop) return false;
        final minWidth = widget.minTableWidth;
        return minWidth != null && viewportWidth.isFinite && viewportWidth < minWidth;
    }
  }

  /// Builds the Compact Row body: a scrolling list of themed cards.
  ///
  /// [bounded] tells whether the parent supplies a finite height, mirroring
  /// the table body so a Compact Row list works both as a pane and inside a
  /// scrolling page.
  Widget _buildCompactLayout(
    BuildContext context, {
    required bool bounded,
    required Map<IdType, List<Widget>> actionsByRow,
  }) {
    final scrollView = CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildCompactSlivers(context, actionsByRow: actionsByRow),
    );

    if (!_showPagedFooter) return scrollView;

    return Column(
      mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bounded) Expanded(child: scrollView) else scrollView,
        _buildPaginationFooter(context),
      ],
    );
  }

  List<Widget> _buildCompactSlivers(BuildContext context, {required Map<IdType, List<Widget>> actionsByRow}) {
    final theme = LdTheme.of(context, listen: true);

    if (_hasError) {
      return [SliverToBoxAdapter(child: _buildError(context, _currentError!))];
    }

    if (_paginator.totalItems == 0) {
      if (_paginator.busy || !_didAttemptInitialFetch) {
        return _buildCompactLoadingSlivers(theme);
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final slots = _slots();
    if (slots.isEmpty) {
      return _buildCompactLoadingSlivers(theme);
    }

    final loadedCount = slots.where((slot) => slot.item?.value != null).length;
    final showEndLoader = !_isPaged && _paginator.busy && loadedCount < _paginator.totalItems;
    final gap = theme.paddingSize(size: LdSize.s);

    final reorderRows = _reorderEnabled ? _displayRows() : <T>[];
    final reorderIndexById = <IdType, int>{
      for (var index = 0; index < reorderRows.length; index++) reorderRows[index].id: index,
    };

    return [
      if (_showSelectionControls && widget.selectionMode == LdDataTableSelectionMode.multi)
        SliverPadding(
          padding: theme.pad(size: LdSize.m).copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _LdDataTableSelectionControl(
                controlKey: const ValueKey('ld-data-table-select-all'),
                mode: widget.selectionMode,
                checked: _allLoadedSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: _onSelectAllChanged,
              ),
            ),
          ),
        ),
      SliverPadding(
        padding: theme.pad(size: LdSize.m),
        sliver: SliverList.builder(
          itemCount: slots.length,
          itemBuilder: (context, index) {
            final slot = slots[index];
            final row = slot.item?.value;
            final padding = EdgeInsets.only(top: index == 0 ? 0 : gap);

            if (row == null) {
              _scrollTrigger.requestPageForPosition(context, slot.position);
              return Padding(
                key: ValueKey('ld-data-table-slot-${slot.position}'),
                padding: padding,
                child: _LdDataTableCompactSkeleton(
                  density: widget.density,
                  lineCount: math.max(_compactColumns(widget.columns).length - 1, 0),
                ),
              );
            }

            _scrollTrigger.requestPendingRefresh(context, slot.position, slot.item!.state);
            final reorderIndex = reorderIndexById[row.id];
            final rowWidget = _LdDataTableCompactRow<T, IdType>(
              key: ValueKey<IdType>(row.id),
              row: row,
              columns: widget.columns,
              density: widget.density,
              isOdd: index.isOdd,
              striped: widget.striped && index.isOdd,
              onRowPressed: widget.onRowPressed,
              onRowBodyActivated: _showSelectionControls ? () => _onRowBodyActivated(context, row) : null,
              focusNode: _rowFocus.nodeFor(row.id),
              actions: actionsByRow[row.id] ?? const [],
              actionsWidthCap: widget.actionsColumnWidth,
              showSelectionControl: _showSelectionControls,
              selectionMode: widget.selectionMode,
              isSelected: _isRowSelected(row.id),
              onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
              reorderGrip: reorderIndex == null ? null : _buildReorderGrip(row, reorderIndex),
            );
            final padded = Padding(
              padding: padding,
              child: widget.rowContextMenuBuilder?.call(context, row, rowWidget) ?? rowWidget,
            );
            return _wrapReorderTarget(
              padded,
              slot,
              reorderIndexById: reorderIndexById,
              reorderRowCount: reorderRows.length,
            );
          },
        ),
      ),
      if (showEndLoader)
        const SliverToBoxAdapter(child: _LdDataTableLoadingMore(key: ValueKey('ld-data-table-loading-more'))),
    ];
  }

  /// Skeleton Compact Rows shaped like the derived cards while loading.
  List<Widget> _buildCompactLoadingSlivers(LdTheme theme) {
    if (widget.loadingBuilder != null) {
      return [SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns))];
    }

    final visibleColumns = _compactColumns(widget.columns);
    final gap = theme.paddingSize(size: LdSize.s);
    return [
      SliverPadding(
        padding: theme.pad(size: LdSize.m),
        sliver: SliverList.builder(
          itemCount: widget.loadingRowCount,
          itemBuilder: (context, index) => Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : gap),
            child: _LdDataTableCompactSkeleton(
              density: widget.density,
              lineCount: math.max(visibleColumns.length - 1, 0),
            ),
          ),
        ),
      ),
    ];
  }

  /// Builds the trailing action widgets of every loaded Row, keyed by row id.
  ///
  /// Built once per build so the header, the Rows and the measurement pass all
  /// agree on whether a Row has actions and how wide they are.
  Map<IdType, List<Widget>> _buildRowActions(BuildContext context, List<T> rows) {
    final builder = widget.rowActions;
    if (builder == null) return <IdType, List<Widget>>{};
    return <IdType, List<Widget>>{for (final row in rows) row.id: builder(context, row)};
  }

  /// Builds the vertically scrolling body below the pinned header.
  ///
  /// [bounded] tells whether the parent supplies a finite height. A bounded
  /// parent fills the available height and scrolls; an unbounded parent (for
  /// example a table inside a `Column`) shrink-wraps instead of asserting.
  Widget _buildBody(
    BuildContext context, {
    required bool bounded,
    required List<double> widths,
    required double reorderWidth,
    required double selectionWidth,
    required double actionsWidth,
    required Map<IdType, List<Widget>> actionsByRow,
    required bool hasFiller,
  }) {
    return CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildBodySlivers(
        context,
        widths: widths,
        reorderWidth: reorderWidth,
        selectionWidth: selectionWidth,
        actionsWidth: actionsWidth,
        actionsByRow: actionsByRow,
        hasFiller: hasFiller,
      ),
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context, {
    required List<double> widths,
    required double reorderWidth,
    required double selectionWidth,
    required double actionsWidth,
    required Map<IdType, List<Widget>> actionsByRow,
    required bool hasFiller,
  }) {
    if (_hasError) {
      return [SliverToBoxAdapter(child: _buildError(context, _currentError!))];
    }

    if (_paginator.totalItems == 0) {
      if (_paginator.busy || !_didAttemptInitialFetch) {
        return _buildLoadingSlivers(
          context,
          widths: widths,
          reorderWidth: reorderWidth,
          selectionWidth: selectionWidth,
          actionsWidth: actionsWidth,
        );
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final slots = _slots();
    if (slots.isEmpty) {
      return _buildLoadingSlivers(
        context,
        widths: widths,
        reorderWidth: reorderWidth,
        selectionWidth: selectionWidth,
        actionsWidth: actionsWidth,
      );
    }

    final loadedCount = slots.where((slot) => slot.item?.value != null).length;
    final showEndLoader = !_isPaged && _paginator.busy && loadedCount < _paginator.totalItems;

    // Reordering addresses the displayed Rows, so every slot needs to know
    // which local index its Row has. Only computed while reordering is enabled.
    final reorderRows = _reorderEnabled ? _displayRows() : <T>[];
    final reorderIndexById = <IdType, int>{
      for (var index = 0; index < reorderRows.length; index++) reorderRows[index].id: index,
    };

    return [
      SliverList.builder(
        itemCount: slots.length,
        itemBuilder: (context, index) {
          final slot = slots[index];
          final reorderIndex = reorderIndexById[slot.item?.value?.id];
          final row = _buildSlot(
            context,
            slot,
            index,
            widths: widths,
            reorderWidth: reorderWidth,
            selectionWidth: selectionWidth,
            actionsWidth: actionsWidth,
            actionsByRow: actionsByRow,
            hasFiller: hasFiller,
            reorderIndex: reorderIndex,
          );
          return _wrapReorderTarget(row, slot, reorderIndexById: reorderIndexById, reorderRowCount: reorderRows.length);
        },
      ),
      if (showEndLoader)
        const SliverToBoxAdapter(child: _LdDataTableLoadingMore(key: ValueKey('ld-data-table-loading-more'))),
    ];
  }

  /// Renders one global slot: a loaded Row or a skeleton with a gap request.
  Widget _buildSlot(
    BuildContext context,
    _LdDataTableSlot<T> slot,
    int index, {
    required List<double> widths,
    required double reorderWidth,
    required double selectionWidth,
    required double actionsWidth,
    required Map<IdType, List<Widget>> actionsByRow,
    required bool hasFiller,
    int? reorderIndex,
  }) {
    final item = slot.item;
    final row = item?.value;

    if (row == null) {
      // Rendering a gap is what drives scroll pagination. The shared trigger
      // collapses every slot of the same page into a single request.
      _scrollTrigger.requestPageForPosition(context, slot.position);
      return Column(
        key: ValueKey('ld-data-table-slot-${slot.position}'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showSeparators && index > 0) const LdDivider(),
          _LdDataTableSkeletonRow<T>(
            columns: widget.columns,
            density: widget.density,
            widths: widths,
            reorderWidth: reorderWidth,
            selectionWidth: selectionWidth,
            actionsWidth: actionsWidth,
          ),
        ],
      );
    }

    _scrollTrigger.requestPendingRefresh(context, slot.position, item!.state);

    final rowWidget = _LdDataTableRow<T, IdType>(
      key: ValueKey<IdType>(row.id),
      row: row,
      columns: widget.columns,
      density: widget.density,
      widths: widths,
      selectionWidth: selectionWidth,
      actionsWidth: actionsWidth,
      actions: actionsByRow[row.id] ?? const [],
      hasFiller: hasFiller,
      isOdd: index.isOdd,
      striped: widget.striped && index.isOdd,
      onRowPressed: widget.onRowPressed,
      onRowBodyActivated: _showSelectionControls ? () => _onRowBodyActivated(context, row) : null,
      focusNode: _rowFocus.nodeFor(row.id),
      showSelectionControl: _showSelectionControls,
      selectionMode: widget.selectionMode,
      isSelected: _isRowSelected(row.id),
      onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
      reorderWidth: reorderIndex == null ? 0 : reorderWidth,
      reorderGrip: reorderIndex == null ? null : _buildReorderGrip(row, reorderIndex),
    );

    // A stable key per loaded Row lets a marquee drag intersect Row bounds.
    final keyedRow = _marqueeEnabled ? KeyedSubtree(key: _marqueeRowKey(row.id), child: rowWidget) : rowWidget;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSeparators && index > 0) const LdDivider(),
        widget.rowContextMenuBuilder?.call(context, row, keyedRow) ?? keyedRow,
      ],
    );
  }

  /// Whether [id] renders as selected, including a live marquee preview.
  bool _isRowSelected(IdType id) => _selection.contains(id) || _marqueePreview.contains(id);

  Widget _buildEmpty(BuildContext context) {
    if (widget.emptyBuilder != null) {
      return widget.emptyBuilder!(context, _onRefresh);
    }
    return LdListEmpty(onRefresh: _onRefresh).padL();
  }

  List<Widget> _buildLoadingSlivers(
    BuildContext context, {
    required List<double> widths,
    required double reorderWidth,
    required double selectionWidth,
    required double actionsWidth,
  }) {
    if (widget.loadingBuilder != null) {
      return [SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns))];
    }
    return [
      _LdDataTableLoading<T>(
        columns: widget.columns,
        density: widget.density,
        widths: widths,
        reorderWidth: reorderWidth,
        selectionWidth: selectionWidth,
        actionsWidth: actionsWidth,
        rowCount: widget.loadingRowCount,
        showSeparators: widget.showSeparators,
      ),
    ];
  }

  Widget _buildError(BuildContext context, LdException error) {
    if (widget.errorBuilder != null) {
      return widget.errorBuilder!(context, error, _onRefresh);
    }
    return Center(
      child: LdExceptionView(exception: error, direction: Axis.vertical, retryController: _retryController),
    ).padL();
  }
}
