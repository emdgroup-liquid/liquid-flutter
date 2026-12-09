import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';

/// Width given to a Column that has not been measured yet.
///
/// Column widths are content-driven and measured after the first frame. Until a
/// Column's content is known it shares the viewport equally, with this value as
/// a floor, so the very first frame already looks like a table.
const double _minimumUnmeasuredColumnWidth = 96;

/// Builds the empty state of an `LdDataTable`.
typedef LdDataTableEmptyBuilder = Widget Function(
  BuildContext context,
  Future<void> Function() onRefresh,
);

/// Builds the loading state of an `LdDataTable`.
typedef LdDataTableLoadingBuilder<T> = Widget Function(
  BuildContext context,
  List<LdDataTableColumn<T>> columns,
);

/// Builds the error state of an `LdDataTable`.
typedef LdDataTableErrorBuilder = Widget Function(
  BuildContext context,
  Object error,
  VoidCallback onRetry,
);

/// Called when the body of a row is activated (tapped, Enter or Space).
typedef LdDataTableRowPressed<T> = void Function(BuildContext context, T row);

/// A themed table that renders rows of [Identifiable] items from declarative
/// [LdDataTableColumn] declarations.
///
/// The primary constructor consumes an [LdPaginator], so both paginated data
/// sources and an existing `LdListController` can drive the table. Use
/// [LdDataTable.fromList] for an in-memory list.
///
/// The header is rendered above the body in every state (rows, empty, loading,
/// error). Header and body share one horizontal scroll context and the header
/// stays pinned while the body scrolls vertically.
///
/// Column widths are content-driven: each Column is as wide as the widest of its
/// header label and all loaded Cells, clamped to [LdDataTableColumn.maxWidth].
/// When the Columns are narrower than the pane a trailing filler absorbs the
/// remaining space, so real Columns keep their honest content width. When they
/// are wider, the table scrolls horizontally.
class LdDataTable<T extends Identifiable<IdType>, IdType> extends StatefulWidget {
  /// The paginator that supplies the rows.
  final LdPaginator<T, IdType> paginator;

  /// The column declarations used to build the header and every row.
  final List<LdDataTableColumn<T>> columns;

  /// Spacing density of the header and rows.
  ///
  /// Reuses [LdTableDensity]; [LdTableDensity.squeezed] is a legacy value.
  final LdTableDensity density;

  /// Called when a row body is activated. The row's [Identifiable.id] is
  /// available on the passed row.
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Optional override for the empty state. The header stays visible.
  final LdDataTableEmptyBuilder? emptyBuilder;

  /// Optional override for the loading state. The header stays visible.
  final LdDataTableLoadingBuilder<T>? loadingBuilder;

  /// Optional override for the error state. The header stays visible.
  final LdDataTableErrorBuilder? errorBuilder;

  /// Retry configuration for the error state.
  final LdRetryConfig? retryConfig;

  /// Number of skeleton rows rendered while no rows are available.
  final int loadingRowCount;

  /// Whether a separator is drawn between rows.
  final bool showSeparators;

  const LdDataTable({
    super.key,
    required this.paginator,
    required this.columns,
    this.density = LdTableDensity.normal,
    this.onRowPressed,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.retryConfig,
    this.loadingRowCount = 5,
    this.showSeparators = true,
  }) : assert(loadingRowCount >= 0, 'loadingRowCount must not be negative.');

  /// Creates a table backed by an in-memory row list.
  ///
  /// The rows are wrapped in an [LdPaginator.fromList].
  factory LdDataTable.fromList({
    Key? key,
    required List<T> rows,
    required List<LdDataTableColumn<T>> columns,
    LdTableDensity density = LdTableDensity.normal,
    LdDataTableRowPressed<T>? onRowPressed,
    LdDataTableEmptyBuilder? emptyBuilder,
    LdDataTableLoadingBuilder<T>? loadingBuilder,
    LdDataTableErrorBuilder? errorBuilder,
    LdRetryConfig? retryConfig,
    int loadingRowCount = 5,
    bool showSeparators = true,
  }) {
    return LdDataTable<T, IdType>(
      key: key,
      paginator: LdPaginator<T, IdType>.fromList(rows),
      columns: columns,
      density: density,
      onRowPressed: onRowPressed,
      emptyBuilder: emptyBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      retryConfig: retryConfig,
      loadingRowCount: loadingRowCount,
      showSeparators: showSeparators,
    );
  }

  @override
  State<LdDataTable<T, IdType>> createState() => _LdDataTableState<T, IdType>();
}

class _LdDataTableState<T extends Identifiable<IdType>, IdType> extends State<LdDataTable<T, IdType>> {
  late final LdRetryController _retryController;

  /// Whether an initial fetch was attempted or the paginator arrived with data.
  ///
  /// Distinguishes "not fetched yet" (loading) from "fetched and empty" (empty),
  /// because both states have [LdPaginator.totalItems] == 0.
  bool _didAttemptInitialFetch = false;
  bool _initialFetchScheduled = false;

  /// Running maximum intrinsic content width per Column name.
  ///
  /// Excludes the horizontal Cell padding that the table adds around content.
  final Map<String, double> _contentWidths = {};

  /// Rows whose Cells were already measured, together with the measured value.
  ///
  /// Keyed by row id so a page that is loaded later only measures its own rows.
  /// The value identity also catches a row that was updated in place.
  final Map<IdType, T> _measuredRows = {};

  /// Bumped whenever the measurement cache is invalidated.
  ///
  /// Becomes part of the measurement widgets' keys, which forces
  /// [SizeReportingWidget] to report a size again after an invalidation.
  int _measurementGeneration = 0;

  /// Signature of everything that makes previously measured widths invalid.
  Object? _measurementSignature;

  /// [LdPaginator.totalItems] at the last measurement sync.
  ///
  /// A change means the data set was replaced or reset, so widths have to be
  /// measured from scratch.
  int? _measuredTotalItems;

  @override
  void initState() {
    super.initState();
    _retryController = LdRetryController(
      onRetry: () => _onRefresh(),
      config: widget.retryConfig ?? LdRetryConfig.unlimitedManualRetries(),
    );
    _didAttemptInitialFetch = _paginatorHasData;
    _measuredTotalItems = widget.paginator.totalItems;
    widget.paginator.addListener(_onPaginatorChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleInitialFetch();
  }

  @override
  void didUpdateWidget(covariant LdDataTable<T, IdType> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.paginator, widget.paginator)) {
      oldWidget.paginator.removeListener(_onPaginatorChanged);
      widget.paginator.addListener(_onPaginatorChanged);
      _initialFetchScheduled = false;
      _didAttemptInitialFetch = _paginatorHasData;
      _measuredTotalItems = widget.paginator.totalItems;
      _invalidateMeasurements();
      _scheduleInitialFetch();
    }
  }

  @override
  void dispose() {
    _retryController.dispose();
    widget.paginator.removeListener(_onPaginatorChanged);
    super.dispose();
  }

  bool get _paginatorHasData {
    return widget.paginator.totalItems > 0 || widget.paginator.currentItemCount > 0 || widget.paginator.busy;
  }

  void _onPaginatorChanged() {
    if (!mounted) return;
    if (_measuredTotalItems != widget.paginator.totalItems) {
      _measuredTotalItems = widget.paginator.totalItems;
      _invalidateMeasurements();
    }
    _updateRetryState();
    setState(() {});
  }

  void _updateRetryState() {
    if (widget.paginator.busy) {
      _retryController.notifyOperationStarted();
    } else if (widget.paginator.hasError) {
      _retryController.handleError(canRetry: true);
    } else {
      _retryController.notifyOperationCompleted();
    }
  }

  /// Fetches the first page once when the table is mounted with an empty
  /// paginator, mirroring [LdList]'s initial fetch behaviour.
  void _scheduleInitialFetch() {
    if (_initialFetchScheduled) return;
    if (_paginatorHasData) {
      _didAttemptInitialFetch = true;
      return;
    }

    _initialFetchScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_paginatorHasData) {
        _didAttemptInitialFetch = true;
        return;
      }
      _didAttemptInitialFetch = true;
      _onRefresh();
    });
  }

  Future<void> _onRefresh() async {
    _didAttemptInitialFetch = true;
    _retryController.notifyOperationStarted();
    await widget.paginator.refreshList(
      context: context,
      reason: LdFetchReason.refresh,
    );
  }

  /// Drops every measured width so the next frame measures from scratch.
  ///
  /// Safe to call from `build`: it only mutates the cache and invalidates the
  /// measurement widgets' keys, it never calls `setState`.
  void _invalidateMeasurements() {
    _contentWidths.clear();
    _measuredRows.clear();
    _measurementGeneration++;
  }

  /// Everything that changes the intrinsic width of a header or Cell.
  ///
  /// Column builders are called with the table's context, so a change of theme
  /// metrics, density, text scale or the Column declaration itself makes
  /// previously measured widths stale.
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
      Object.hashAll(
        widget.columns.map(
          (column) => Object.hash(column.name, column.maxWidth, column.maxLines),
        ),
      ),
    );
  }

  /// Records the measured width of a Column's header label.
  void _onHeaderMeasured(String columnName, double width) {
    if (!mounted) return;
    final current = _contentWidths[columnName];
    if (current != null && width <= current) return;
    setState(() => _contentWidths[columnName] = width);
  }

  /// Records the measured width of one Cell and marks its row as measured.
  void _onCellMeasured(T row, String columnName, double width) {
    if (!mounted) return;
    final alreadyMeasured = identical(_measuredRows[row.id], row);
    final current = _contentWidths[columnName];
    final grew = current == null || width > current;
    if (alreadyMeasured && !grew) return;
    setState(() {
      _measuredRows[row.id] = row;
      if (grew) {
        _contentWidths[columnName] = width;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.columns.isNotEmpty,
      'LdDataTable requires at least one LdDataTableColumn.',
    );
    assert(
      widget.columns.map((column) => column.name).toSet().length == widget.columns.length,
      'LdDataTableColumn names must be unique.',
    );

    final theme = LdTheme.of(context, listen: true);
    final signature = _computeMeasurementSignature(theme, context);
    if (signature != _measurementSignature) {
      _measurementSignature = signature;
      _invalidateMeasurements();
    }

    final rows = widget.paginator.items.whereType<T>().toList(growable: false);

    return LdAutoBackground(
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final hasBoundedHeight = constraints.hasBoundedHeight;
              final viewportWidth = constraints.maxWidth;
              final widths = _resolveColumnWidths(theme, viewportWidth);
              final contentWidth = widths.fold<double>(0, (sum, width) => sum + width);
              // Append a trailing filler when the table is narrower than the
              // pane instead of stretching honest content widths.
              final hasFiller = viewportWidth.isFinite && contentWidth < viewportWidth;
              final tableWidth = viewportWidth.isFinite ? math.max(viewportWidth, contentWidth) : contentWidth;

              // Header and body live in a single horizontal viewport, so their
              // horizontal offsets can never drift apart. Only the body scrolls
              // vertically, which keeps the header pinned.
              return SingleChildScrollView(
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
                        hasFiller: hasFiller,
                      ),
                      if (hasBoundedHeight)
                        Expanded(
                          child: _buildBody(
                            context,
                            bounded: true,
                            widths: widths,
                            hasFiller: hasFiller,
                          ),
                        )
                      else
                        _buildBody(
                          context,
                          bounded: false,
                          widths: widths,
                          hasFiller: hasFiller,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          _buildMeasurementTree(context, theme, rows),
        ],
      ),
    );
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

    return [
      for (final column in widget.columns) _columnWidth(column, fallback: fallback, padding: padding),
    ];
  }

  double _columnWidth(
    LdDataTableColumn<T> column, {
    required double fallback,
    required double padding,
  }) {
    final content = _contentWidths[column.name] ?? fallback;
    final maxWidth = column.maxWidth;
    return (maxWidth == null ? content : math.min(content, maxWidth)) + padding;
  }

  /// Lays out header labels and the Cells of not-yet-measured rows at unbounded
  /// width and reports per-Column maxima.
  ///
  /// The tree is offstage: it is laid out (so widgets report a real size) but
  /// never painted. A [Row] gives its non-flex child unbounded main-axis
  /// constraints, which is exactly the intrinsic width we want.
  Widget _buildMeasurementTree(BuildContext context, LdTheme theme, List<T> rows) {
    final headerStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s);
    final cellStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);

    final children = <Widget>[
      for (final column in widget.columns)
        _MeasuredWidget(
          key: ValueKey('ld-data-table-header-${column.name}-$_measurementGeneration'),
          onWidth: (width) => _onHeaderMeasured(column.name, width),
          child: DefaultTextStyle(
            style: headerStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: column.header(context),
          ),
        ),
    ];

    for (final row in rows) {
      final measured = _measuredRows[row.id];
      if (measured != null && identical(measured, row)) continue;
      for (final column in widget.columns) {
        children.add(
          _MeasuredWidget(
            key: ValueKey('ld-data-table-cell-${column.name}-${row.id}-$_measurementGeneration'),
            onWidth: (width) => _onCellMeasured(row, column.name, width),
            child: DefaultTextStyle(
              style: cellStyle,
              maxLines: column.maxLines,
              overflow: TextOverflow.ellipsis,
              softWrap: column.maxLines > 1,
              child: column.cell(context, row),
            ),
          ),
        );
      }
    }

    return Offstage(
      offstage: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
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
    required bool hasFiller,
  }) {
    return CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildBodySlivers(context, widths: widths, hasFiller: hasFiller),
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context, {
    required List<double> widths,
    required bool hasFiller,
  }) {
    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
        return _buildLoadingSlivers(context, widths: widths);
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final rows = widget.paginator.items.whereType<T>().toList(growable: false);
    if (rows.isEmpty) {
      return _buildLoadingSlivers(context, widths: widths);
    }

    return [
      SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showSeparators && index > 0) const LdDivider(),
              _LdDataTableRow<T, IdType>(
                key: ValueKey<IdType>(row.id),
                row: row,
                columns: widget.columns,
                density: widget.density,
                widths: widths,
                hasFiller: hasFiller,
                isOdd: index.isOdd,
                onRowPressed: widget.onRowPressed,
              ),
            ],
          );
        },
      ),
    ];
  }

  Widget _buildEmpty(BuildContext context) {
    if (widget.emptyBuilder != null) {
      return widget.emptyBuilder!(context, _onRefresh);
    }
    return LdListEmpty(onRefresh: _onRefresh).padL();
  }

  List<Widget> _buildLoadingSlivers(
    BuildContext context, {
    required List<double> widths,
  }) {
    if (widget.loadingBuilder != null) {
      return [
        SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns)),
      ];
    }
    return [
      _LdDataTableLoading<T>(
        columns: widget.columns,
        density: widget.density,
        widths: widths,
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
      child: LdExceptionView(
        exception: error,
        direction: Axis.vertical,
        retryController: _retryController,
      ),
    ).padL();
  }
}

/// Reports the intrinsic width of its [child] laid out with unbounded main-axis
/// constraints.
class _MeasuredWidget extends StatelessWidget {
  final Widget child;
  final ValueChanged<double> onWidth;

  const _MeasuredWidget({
    super.key,
    required this.child,
    required this.onWidth,
  });

  @override
  Widget build(BuildContext context) {
    return SizeReportingWidget(
      onSizeChange: (size) => onWidth(size.width),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [child],
      ),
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
  final bool hasFiller;

  const _LdDataTableHeader({
    required this.columns,
    required this.density,
    required this.widths,
    required this.hasFiller,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(color: theme.border, width: theme.borderWidth),
        ),
      ),
      padding: EdgeInsets.symmetric(vertical: _rowVerticalPadding(density) + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var index = 0; index < columns.length; index++)
            SizedBox(
              width: widths[index],
              child: _LdDataTableCell(
                column: columns[index],
                maxLines: 1,
                textStyle: ldBuildTextStyle(theme, LdTextType.label, LdSize.s),
                child: columns[index].header(context),
              ),
            ),
          if (hasFiller) const Spacer(),
        ],
      ),
    );
  }
}

class _LdDataTableRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final bool hasFiller;
  final bool isOdd;
  final LdDataTableRowPressed<T>? onRowPressed;

  const _LdDataTableRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.widths,
    required this.hasFiller,
    required this.isOdd,
    required this.onRowPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final verticalPadding = _rowVerticalPadding(density);
    final textStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);

    Widget buildRow(LdColorBundle? colors) {
      return Container(
        color: colors?.surface ?? context.surfaceColor,
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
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
            if (hasFiller) const Spacer(),
          ],
        ),
      );
    }

    final onPressed = onRowPressed;
    if (onPressed == null) {
      return buildRow(null);
    }

    return LdTouchableSurface(
      isOdd: isOdd,
      onPressed: () => onPressed(context, row),
      builder: (context, status, child) {
        return buildRow(neutralGhostColor(theme, status));
      },
    );
  }
}

class _LdDataTableCell<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final Widget child;
  final int maxLines;
  final TextStyle textStyle;

  const _LdDataTableCell({
    required this.column,
    required this.child,
    required this.maxLines,
    required this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final content = DefaultTextStyle(
      style: textStyle,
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

class _LdDataTableLoading<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
    required this.widths,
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

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
    required this.widths,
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
