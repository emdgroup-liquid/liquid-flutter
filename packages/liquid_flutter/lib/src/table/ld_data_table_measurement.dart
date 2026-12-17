part of 'ld_data_table.dart';

/// Column and action width measurement, caches, and the offstage pass.
extension _LdDataTableMeasurementMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
  /// Starts a new measurement pass without dropping the visible widths.
  ///
  /// The previous [contentWidths] stay on screen while the pass runs, so a
  /// density, theme or text-scale change never renders equal-width fallback
  /// Columns for a frame. The pass is swapped in atomically by
  /// [_maybeCommitMeasurements] once everything reported.
  ///
  /// Safe to call from `build`: it only mutates the caches and invalidates the
  /// measurement widgets' keys, it never calls `setState`.
  void _invalidateMeasurements() {
    _pendingContentWidths.clear();
    _reportedHeaderColumns.clear();
    _pendingActionsContentWidth = null;
    _pendingMeasurement = true;
    _measuredRows.clear();
    _measuredActionsRows.clear();
    _reportedRowColumns.clear();
    _reportedActionRows.clear();
    _expectedActionRows.clear();
    _measurementGeneration++;
  }

  /// Everything that changes the intrinsic width of a header or Cell.
  ///
  /// Column builders are called with the table's context, so a change of theme
  /// metrics, density, text scale, locale or the Column declaration itself makes
  /// previously measured widths stale. [LdDataTable.widthCacheKey] covers Cell
  /// output the table cannot observe.
  Object _computeMeasurementSignature(LdTheme theme, BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return Object.hash(
      widget.density,
      theme.themeSize,
      theme.paddingSize(size: LdSize.s),
      theme.labelSize(LdSize.s),
      theme.paragraphSize(LdSize.s),
      theme.fontFamily,
      theme.fontFamilyPackage,
      theme.headlineFontFamily,
      textScaler.scale(100),
      Localizations.maybeLocaleOf(context),
      widget.widthCacheKey,
      Object.hashAll(widget.columns.map((column) => Object.hash(column.name, column.maxWidth, column.maxLines))),
    );
  }

  /// Records the measured width of a Column's header label.
  void _onHeaderMeasured(String columnName, double width) {
    if (!mounted) return;
    if (_pendingMeasurement) {
      _reportedHeaderColumns.add(columnName);
      final current = _pendingContentWidths[columnName];
      if (current == null || width > current) {
        _pendingContentWidths[columnName] = width;
      }
      _maybeCommitMeasurements();
      return;
    }
    final current = _contentWidths[columnName];
    if (current != null && width <= current) return;
    _mutate(() => _contentWidths[columnName] = width);
  }

  /// Records the measured width of one Cell and marks its row as measured.
  void _onCellMeasured(T row, String columnName, double width) {
    if (!mounted) return;
    final alreadyMeasured = identical(_measuredRows[row.id], row);

    if (_pendingMeasurement) {
      final current = _pendingContentWidths[columnName];
      if (current == null || width > current) {
        _pendingContentWidths[columnName] = width;
      }
      _reportedRowColumns.putIfAbsent(row.id, () => <String>{}).add(columnName);
      _maybeCommitMeasurements();
      return;
    }

    final current = _contentWidths[columnName];
    final grew = current == null || width > current;
    if (alreadyMeasured && !grew) return;
    _mutate(() {
      _measuredRows[row.id] = row;
      if (grew) {
        _contentWidths[columnName] = width;
      }
    });
  }

  /// Records the measured width of a Row's actions and marks the row as
  /// measured for action purposes.
  void _onActionsMeasured(T row, double width) {
    if (!mounted) return;
    final alreadyMeasured = identical(_measuredActionsRows[row.id], row);

    if (_pendingMeasurement) {
      final current = _pendingActionsContentWidth;
      if (current == null || width > current) {
        _pendingActionsContentWidth = width;
      }
      _reportedActionRows.add(row.id);
      _maybeCommitMeasurements();
      return;
    }

    final current = _actionsContentWidth;
    final grew = current == null || width > current;
    if (alreadyMeasured && !grew) return;
    _mutate(() {
      _measuredActionsRows[row.id] = row;
      if (grew) {
        _actionsContentWidth = width;
      }
    });
  }

  /// Swaps a completed measurement pass into the visible widths.
  ///
  /// A pass is complete once every header Column and every currently loaded Row
  /// reported. Only then do the new widths replace the old ones, which is what
  /// keeps the layout stable while a remeasurement runs.
  void _maybeCommitMeasurements() {
    if (!mounted || !_pendingMeasurement) return;
    if (_reportedHeaderColumns.length < widget.columns.length) return;

    final rows = _loadedRows();
    for (final row in rows) {
      final reported = _reportedRowColumns[row.id];
      if (reported == null || reported.length < widget.columns.length) return;
      if (_expectedActionRows.contains(row.id) && !_reportedActionRows.contains(row.id)) return;
    }

    _mutate(() {
      _contentWidths
        ..clear()
        ..addAll(_pendingContentWidths);
      final pendingActions = _pendingActionsContentWidth;
      if (pendingActions != null) _actionsContentWidth = pendingActions;
      for (final row in rows) {
        _measuredRows[row.id] = row;
        if (_expectedActionRows.contains(row.id)) {
          _measuredActionsRows[row.id] = row;
        }
      }
      _pendingContentWidths.clear();
      _reportedHeaderColumns.clear();
      _pendingActionsContentWidth = null;
      _reportedRowColumns.clear();
      _reportedActionRows.clear();
      _pendingMeasurement = false;
    });
  }

  /// Column widths for the current frame, content-driven and clamped.
  ///
  /// Unmeasured Columns share the viewport equally (with a floor) so the very
  /// first frame already renders a sensible table. Their horizontal Cell
  /// padding is included so real Cells are never clipped.
  List<double> _resolveColumnWidths(LdTheme theme, double viewportWidth) {
    final padding = theme.paddingSize(size: LdSize.s) * 2;
    final fallback = viewportWidth.isFinite && viewportWidth > 0
        ? math.max(viewportWidth / widget.columns.length, _minimumUnmeasuredColumnWidth)
        : _minimumUnmeasuredColumnWidth;

    return [for (final column in widget.columns) _columnWidth(column, fallback: fallback, padding: padding)];
  }

  double _columnWidth(LdDataTableColumn<T> column, {required double fallback, required double padding}) {
    final content = _contentWidths[column.name] ?? fallback;
    final maxWidth = column.maxWidth;
    return (maxWidth == null ? content : math.min(content, maxWidth)) + padding;
  }

  /// Width available to the actions content inside the reserved Column.
  ///
  /// Measured like any Column, capped by [LdDataTable.actionsColumnWidth]. The
  /// fallback keeps the first frame sensible before measurement ran.
  double _resolveActionsContentWidth(LdTheme theme) {
    final measured = _actionsContentWidth;
    final cap = widget.actionsColumnWidth;
    if (cap != null) return math.min(measured ?? cap, cap);
    return measured ?? _actionSlotWidth(theme);
  }

  /// Lays out header labels and the Cells of not-yet-measured rows at unbounded
  /// width and reports per-Column maxima.
  ///
  /// The tree is offstage: it is laid out (so widgets report a real size) but
  /// never painted. A [Row] gives its non-flex child unbounded main-axis
  /// constraints, which is exactly the intrinsic width we want.
  Widget _buildMeasurementTree(
    BuildContext context,
    LdTheme theme,
    List<T> rows, {
    required Map<IdType, List<Widget>> actionsByRow,
  }) {
    final headerStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s);
    final cellStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);
    final actionSpacing = theme.paddingSize(size: LdSize.xs);

    if (_pendingMeasurement) {
      _expectedActionRows
        ..clear()
        ..addAll([
          for (final row in rows)
            if (actionsByRow[row.id]?.isNotEmpty ?? false) row.id,
        ]);
    }

    final children = <Widget>[
      for (final column in widget.columns)
        _MeasuredWidget(
          key: ValueKey('ld-data-table-header-${column.name}-$_measurementGeneration'),
          onWidth: (width) => _onHeaderMeasured(column.name, width),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle(
                style: headerStyle,
                textHeightBehavior: _tableTextHeightBehavior,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: column.header(context),
              ),
              // Sortable headers render an indicator next to the label, so its
              // width has to be part of the measured content width.
              if (column.isSortable) ...[
                SizedBox(width: _sortIconGap(theme)),
                Icon(LucideIcons.arrowUpDown, size: _sortIconSize(theme)),
              ],
            ],
          ),
        ),
    ];

    for (final row in rows) {
      final measured = _measuredRows[row.id];
      if (measured == null || !identical(measured, row)) {
        for (final column in widget.columns) {
          children.add(
            _MeasuredWidget(
              key: ValueKey('ld-data-table-cell-${column.name}-${row.id}-$_measurementGeneration'),
              onWidth: (width) => _onCellMeasured(row, column.name, width),
              child: DefaultTextStyle(
                style: cellStyle,
                textHeightBehavior: _tableTextHeightBehavior,
                maxLines: column.maxLines,
                overflow: TextOverflow.ellipsis,
                softWrap: column.maxLines > 1,
                child: column.cell(context, row),
              ),
            ),
          );
        }
      }

      final actions = actionsByRow[row.id];
      if (actions == null || actions.isEmpty) continue;
      final measuredActions = _measuredActionsRows[row.id];
      if (measuredActions != null && identical(measuredActions, row)) continue;
      children.add(
        _MeasuredWidget(
          key: ValueKey('ld-data-table-actions-${row.id}-$_measurementGeneration'),
          onWidth: (width) => _onActionsMeasured(row, width),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: actionSpacing, children: actions),
        ),
      );
    }

    return Offstage(
      offstage: true,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}
