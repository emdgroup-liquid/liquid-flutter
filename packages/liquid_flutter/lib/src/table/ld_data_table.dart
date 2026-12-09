import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Narrowest width the table lays itself out at.
///
/// Column widths are equal/flexible in this iteration, so this floor only
/// guarantees that a very narrow pane scrolls horizontally instead of
/// squeezing every Column to nothing. Content-driven widths replace this
/// floor in a later iteration.
const double _minimumTableWidth = 320;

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

  @override
  void initState() {
    super.initState();
    _retryController = LdRetryController(
      onRetry: () => _onRefresh(),
      config: widget.retryConfig ?? LdRetryConfig.unlimitedManualRetries(),
    );
    _didAttemptInitialFetch = _paginatorHasData;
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

    return LdAutoBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasBoundedHeight = constraints.hasBoundedHeight;
          final viewportWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : _minimumTableWidth;
          // At minimum fill the viewport so the header and the body stay
          // aligned; a table wider than the pane scrolls horizontally.
          final tableWidth = math.max(viewportWidth, _minimumTableWidth);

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
                  ),
                  if (hasBoundedHeight)
                    Expanded(child: _buildBody(context, bounded: true))
                  else
                    _buildBody(context, bounded: false),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Builds the vertically scrolling body below the pinned header.
  ///
  /// [bounded] tells whether the parent supplies a finite height. A bounded
  /// parent fills the available height and scrolls; an unbounded parent (for
  /// example a table inside a `Column`) shrink-wraps instead of asserting.
  Widget _buildBody(BuildContext context, {required bool bounded}) {
    return CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildBodySlivers(context),
    );
  }

  List<Widget> _buildBodySlivers(BuildContext context) {
    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
        return _buildLoadingSlivers(context);
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final rows = widget.paginator.items.whereType<T>().toList(growable: false);
    if (rows.isEmpty) {
      return _buildLoadingSlivers(context);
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

  List<Widget> _buildLoadingSlivers(BuildContext context) {
    if (widget.loadingBuilder != null) {
      return [
        SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns)),
      ];
    }
    return [
      _LdDataTableLoading<T>(
        columns: widget.columns,
        density: widget.density,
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

/// The header row of an [LdDataTable].
///
/// Rendered above the vertically scrolling body inside the table's single
/// horizontal scroll context, so it stays pinned while rows scroll and can
/// never drift horizontally from them.
class _LdDataTableHeader<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;

  const _LdDataTableHeader({
    required this.columns,
    required this.density,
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
          for (final column in columns)
            Expanded(
              child: _LdDataTableCell(
                column: column,
                maxLines: 1,
                textStyle: ldBuildTextStyle(theme, LdTextType.label, LdSize.s),
                child: column.header(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _LdDataTableRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final bool isOdd;
  final LdDataTableRowPressed<T>? onRowPressed;

  const _LdDataTableRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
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
            for (final column in columns)
              Expanded(
                child: _LdDataTableCell(
                  column: column,
                  maxLines: column.maxLines,
                  textStyle: textStyle,
                  child: column.cell(context, row),
                ),
              ),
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
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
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

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final barHeight = theme.labelSize(LdSize.s);

    return Container(
      padding: EdgeInsets.symmetric(vertical: _rowVerticalPadding(density)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final column in columns)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
                child: Align(
                  alignment: column.alignment,
                  child: LdAnimatedLoadingGradient(
                    height: barHeight,
                    width: barHeight * 6,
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
