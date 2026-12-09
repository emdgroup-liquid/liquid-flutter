import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Width given to a Column that has not been measured yet.
///
/// Column widths are content-driven and measured after the first frame. Until a
/// Column's content is known it shares the viewport equally, with this value as
/// a floor, so the very first frame already looks like a table.
const double _minimumUnmeasuredColumnWidth = 96;

/// The layout an `LdDataTable` uses to render its rows.
///
/// [auto] follows the theme's platform and honours
/// [LdDataTable.minTableWidth]. [table] and [cards] force one form regardless
/// of platform or pane width, for previews, tests and special screens.
enum LdDataTableLayout {
  /// Compact Rows on mobile platforms, a table elsewhere, and Compact Rows on
  /// desktop panes narrower than [LdDataTable.minTableWidth].
  auto,

  /// Always render the table.
  table,

  /// Always render Compact Rows.
  cards,
}

/// How many Rows an `LdDataTable` can have selected at once.
enum LdDataTableSelectionMode {
  /// Any number of Rows. Each Row renders a checkbox, and the header (or the
  /// top of the Compact Rows) renders a control that selects or deselects all
  /// currently loaded Rows.
  multi,

  /// At most one Row. Each Row renders a radio control and selecting a Row
  /// replaces the previous selection. There is no select-all control because
  /// it would contradict single-select.
  single,
}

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
/// On mobile platforms rows render as **Compact Rows** instead of a table: one
/// card per row, where the first non-hidden Column provides the title and every
/// remaining non-hidden Column renders a label/value line. [layout] forces one
/// form, and [minTableWidth] degrades a narrow desktop pane to Compact Rows.
///
/// The primary constructor consumes an [LdPaginator], so both paginated data
/// sources and an existing `LdListController` can drive the table. Use
/// [LdDataTable.fromList] for an in-memory list.
///
/// Sortable Columns ([LdDataTableColumn.isSortable]) cycle through ascending,
/// descending and unsorted when their header is activated, and only one Column
/// is active at a time. Sorting is callback-first: when [onSortChange] is
/// provided the table reports the new sort and leaves the loaded rows alone, so
/// a server or route can own ordering. Without a callback, loaded rows are
/// sorted locally with the Column's comparator. Pass [sort] to control the
/// active sort externally; leave it `null` to let the table keep its own state.
///
/// The header is rendered above the body in every state (rows, empty, loading,
/// error). Header and body share one horizontal scroll context and the header
/// stays pinned while the body scrolls vertically.
///
/// Selection is opt-in through [onSelectionChange]: when it is provided every
/// Row renders a leading selection control (a checkbox in
/// [LdDataTableSelectionMode.multi], a radio in
/// [LdDataTableSelectionMode.single]) and a leading selection column is added
/// to the header and the body, including Compact Rows. Tapping the Row body
/// still runs [onRowPressed] and never toggles selection; only the control
/// does. The header control selects or deselects all *loaded* Rows.
///
/// Selection is controlled by [selectedIds] when it is non-null, otherwise the
/// table keeps its own selection. Changes are reported as a `Set<IdType>` of
/// row ids. Selected ids are never pruned when a Row is no longer loaded, so
/// changing page or refreshing cannot silently drop a selection.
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

  /// Externally controlled active sort, or `null` for internal sort state.
  ///
  /// A non-null option controls the header indicator and, when [onSortChange]
  /// is absent, the local row order. An option with [LdSortOption.isOn] `false`
  /// represents a controlled, explicitly unsorted table. Passing `null` lets the
  /// table keep its own sort state, seeded from the previous controlled option
  /// when a parent releases control.
  final LdSortOption<T, IdType>? sort;

  /// Called whenever a sortable header is activated.
  ///
  /// The reported option is synthesized from the Column: its [LdSortOption.name]
  /// is the Column's [LdDataTableColumn.sortKey] when declared, otherwise the
  /// Column's [LdDataTableColumn.name]; its label is the Column's
  /// [LdDataTableColumn.semanticsLabel] and its direction is the new direction.
  /// Returning to the unsorted state reports an option with
  /// [LdSortOption.isOn] `false`.
  ///
  /// When this callback is provided the table never reorders loaded rows itself,
  /// so a server-side sort can drive the data. Without it, loaded rows are
  /// sorted locally with the Column's [LdDataTableColumn.comparator] when one is
  /// declared.
  final ValueChanged<LdSortOption<T, IdType>>? onSortChange;

  /// Spacing density of the header and rows.
  ///
  /// Reuses [LdTableDensity]; [LdTableDensity.squeezed] is a legacy value.
  final LdTableDensity density;

  /// Called when a row body is activated. The row's [Identifiable.id] is
  /// available on the passed row.
  final LdDataTableRowPressed<T>? onRowPressed;

  /// How many rows can be selected at once.
  ///
  /// Defaults to [LdDataTableSelectionMode.multi], which renders checkboxes and
  /// a select-all control. [LdDataTableSelectionMode.single] renders radio
  /// controls and replaces the selection instead.
  final LdDataTableSelectionMode selectionMode;

  /// Externally controlled selection, or `null` for internal selection state.
  ///
  /// A non-null set controls which rows render as selected. The table never
  /// mutates a controlled selection: [onSelectionChange] reports the requested
  /// set and the parent decides whether to provide it back. Dropping control
  /// (passing `null` again) seeds the internal selection from the last
  /// controlled set.
  final Set<IdType>? selectedIds;

  /// Called with the new selection whenever a row control, a shift range or
  /// the select-all control changes it.
  ///
  /// The reported set contains row [Identifiable.id]s, so callers can act on
  /// them without inspecting widgets. Providing this callback is what enables
  /// selection controls.
  final ValueChanged<Set<IdType>>? onSelectionChange;

  /// Whether the per-row selection controls are rendered.
  ///
  /// Defaults to `true`. Controls are only rendered when [onSelectionChange] is
  /// provided; set this to `false` to hide them (for example while a detail
  /// pane is open) and rebuild later to show them again.
  final bool showSelectionControls;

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

  /// Overrides the layout derived from the theme's platform.
  ///
  /// Defaults to [LdDataTableLayout.auto], which renders Compact Rows on mobile
  /// platforms and a table on desktop.
  final LdDataTableLayout layout;

  /// Minimum pane width at which the table is still rendered on desktop.
  ///
  /// When the available width is narrower than this value the table falls back
  /// to Compact Rows instead of squeezing Columns. Mobile platforms always
  /// render Compact Rows in [LdDataTableLayout.auto], regardless of this value.
  final double? minTableWidth;

  const LdDataTable({
    super.key,
    required this.paginator,
    required this.columns,
    this.sort,
    this.onSortChange,
    this.density = LdTableDensity.normal,
    this.onRowPressed,
    this.selectionMode = LdDataTableSelectionMode.multi,
    this.selectedIds,
    this.onSelectionChange,
    this.showSelectionControls = true,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.retryConfig,
    this.loadingRowCount = 5,
    this.showSeparators = true,
    this.layout = LdDataTableLayout.auto,
    this.minTableWidth,
  })  : assert(loadingRowCount >= 0, 'loadingRowCount must not be negative.'),
        assert(
          minTableWidth == null || minTableWidth > 0,
          'minTableWidth must be greater than 0 when provided.',
        );

  /// Creates a table backed by an in-memory row list.
  ///
  /// The rows are wrapped in an [LdPaginator.fromList].
  factory LdDataTable.fromList({
    Key? key,
    required List<T> rows,
    required List<LdDataTableColumn<T>> columns,
    LdSortOption<T, IdType>? sort,
    ValueChanged<LdSortOption<T, IdType>>? onSortChange,
    LdTableDensity density = LdTableDensity.normal,
    LdDataTableRowPressed<T>? onRowPressed,
    LdDataTableSelectionMode selectionMode = LdDataTableSelectionMode.multi,
    Set<IdType>? selectedIds,
    ValueChanged<Set<IdType>>? onSelectionChange,
    bool showSelectionControls = true,
    LdDataTableEmptyBuilder? emptyBuilder,
    LdDataTableLoadingBuilder<T>? loadingBuilder,
    LdDataTableErrorBuilder? errorBuilder,
    LdRetryConfig? retryConfig,
    int loadingRowCount = 5,
    bool showSeparators = true,
    LdDataTableLayout layout = LdDataTableLayout.auto,
    double? minTableWidth,
  }) {
    return LdDataTable<T, IdType>(
      key: key,
      paginator: LdPaginator<T, IdType>.fromList(rows),
      columns: columns,
      sort: sort,
      onSortChange: onSortChange,
      density: density,
      onRowPressed: onRowPressed,
      selectionMode: selectionMode,
      selectedIds: selectedIds,
      onSelectionChange: onSelectionChange,
      showSelectionControls: showSelectionControls,
      emptyBuilder: emptyBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      retryConfig: retryConfig,
      loadingRowCount: loadingRowCount,
      showSeparators: showSeparators,
      layout: layout,
      minTableWidth: minTableWidth,
    );
  }

  @override
  State<LdDataTable<T, IdType>> createState() => _LdDataTableState<T, IdType>();
}

class _LdDataTableState<T extends Identifiable<IdType>, IdType> extends State<LdDataTable<T, IdType>> {
  late final LdRetryController _retryController;

  /// Sort state used when [LdDataTable.sort] is `null`.
  ///
  /// A controlled [LdDataTable.sort] always wins; this value is only read while
  /// the table owns its sort state.
  LdSortOption<T, IdType>? _internalSort;

  LdSortOption<T, IdType>? get _effectiveSort => widget.sort ?? _internalSort;

  /// Selection used while [LdDataTable.selectedIds] is `null`.
  ///
  /// Ids are never pruned when a Row is no longer loaded, so page changes and
  /// refreshes cannot silently drop a selection.
  Set<IdType> _internalSelection = <IdType>{};

  /// The row id a shift range extends from, or `null` before the first toggle.
  IdType? _selectionAnchor;

  /// The selection that is currently reflected by the table.
  Set<IdType> get _selection => widget.selectedIds ?? _internalSelection;

  /// Whether per-row selection controls are rendered.
  bool get _showSelectionControls =>
      widget.onSelectionChange != null && widget.showSelectionControls;

  /// Whether every loaded Row is selected.
  bool get _allLoadedSelected {
    final rows = _loadedRows();
    return rows.isNotEmpty && rows.every((row) => _selection.contains(row.id));
  }

  /// The ids of the loaded Rows between [anchor] and [target], inclusive.
  ///
  /// Indices come from the display order, so a range works in a sorted table.
  Set<IdType> _rangeIds(IdType anchor, IdType target) {
    final rows = _loadedRows();
    final start = rows.indexWhere((row) => row.id == anchor);
    final end = rows.indexWhere((row) => row.id == target);
    if (start < 0 || end < 0) return <IdType>{};

    return {
      for (var index = math.min(start, end); index <= math.max(start, end); index++)
        rows[index].id,
    };
  }

  /// Toggles [row] from its selection control.
  ///
  /// Shift-clicking an unselected Row extends the selection from the last
  /// toggled Row instead of toggling a single id. Single-select mode always
  /// replaces the selection with the activated Row.
  void _onRowSelectionChanged(T row, bool selected) {
    final id = row.id;

    if (widget.selectionMode == LdDataTableSelectionMode.single) {
      _selectionAnchor = id;
      if (_selection.length == 1 && _selection.contains(id)) return;
      _applySelection({id});
      return;
    }

    final anchor = _selectionAnchor;
    if (selected && anchor != null && anchor != id && HardwareKeyboard.instance.isShiftPressed) {
      final range = _rangeIds(anchor, id);
      if (range.isEmpty) return;
      _applySelection({..._selection, ...range});
      return;
    }

    _selectionAnchor = id;
    final next = {..._selection};
    if (selected) {
      next.add(id);
    } else {
      next.remove(id);
    }
    if (setEquals(next, _selection)) return;
    _applySelection(next);
  }

  /// Selects or deselects every loaded Row, leaving unloaded ids untouched.
  void _onSelectAllChanged(bool selected) {
    final ids = {for (final row in _loadedRows()) row.id};
    if (ids.isEmpty) return;

    final next = {..._selection};
    if (selected) {
      next.addAll(ids);
    } else {
      next.removeAll(ids);
    }

    _selectionAnchor = null;
    if (setEquals(next, _selection)) return;
    _applySelection(next);
  }

  /// Publishes [next] to the parent and, when uncontrolled, to the table.
  void _applySelection(Set<IdType> next) {
    if (widget.selectedIds == null) {
      setState(() => _internalSelection = next);
    }
    widget.onSelectionChange?.call(Set<IdType>.unmodifiable(next));
  }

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
    if (oldWidget.sort != null && widget.sort == null) {
      // The parent released control: keep the last controlled sort as the
      // starting point for the table's own state.
      _internalSort = oldWidget.sort;
    }
    if (oldWidget.selectedIds != null && widget.selectedIds == null) {
      // The parent released selection control: keep the last controlled ids as
      // the starting point for the table's own state.
      _internalSelection = {...oldWidget.selectedIds!};
    }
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

  /// The wire name a Column reports on [LdSortOption.name].
  String _sortName(LdDataTableColumn<T> column) => column.sortKey ?? column.name;

  /// The Column currently matching [sort], if it is still declared.
  LdDataTableColumn<T>? _columnForSort(LdSortOption<T, IdType> sort) {
    for (final column in widget.columns) {
      if (column.isSortable && _sortName(column) == sort.name) return column;
    }
    return null;
  }

  /// The active direction of [column], or `null` when it is not sorted.
  LdSortOptionDirection? _sortDirectionFor(LdDataTableColumn<T> column) {
    final sort = _effectiveSort;
    if (sort == null || !sort.isOn) return null;
    if (!column.isSortable || _sortName(column) != sort.name) return null;
    return sort.direction;
  }

  /// Synthesizes the option reported for [column].
  LdSortOption<T, IdType> _buildSortOption(
    LdDataTableColumn<T> column, {
    required LdSortOptionDirection direction,
    required bool isOn,
  }) {
    final label = column.semanticsLabel ?? column.name;
    return LdSortOption<T, IdType>(
      name: _sortName(column),
      label: (context) => label,
      icon: (context) => Icon(
        direction == LdSortOptionDirection.asc ? LucideIcons.arrowUp : LucideIcons.arrowDown,
      ),
      isOn: isOn,
      direction: direction,
    );
  }

  /// Cycles [column] unsorted → ascending → descending → unsorted.
  void _cycleSort(LdDataTableColumn<T> column) {
    final current = _effectiveSort;
    final isActive = current != null && current.isOn && current.name == _sortName(column);

    final next = isActive
        ? current.direction == LdSortOptionDirection.asc
            ? _buildSortOption(
                column,
                direction: LdSortOptionDirection.desc,
                isOn: true,
              )
            : _buildSortOption(
                column,
                direction: LdSortOptionDirection.asc,
                isOn: false,
              )
        : _buildSortOption(
            column,
            direction: LdSortOptionDirection.asc,
            isOn: true,
          );

    widget.onSortChange?.call(next);
    if (widget.sort == null) {
      setState(() => _internalSort = next);
    }
  }

  /// The loaded rows in display order.
  ///
  /// When [LdDataTable.onSortChange] is provided the rows keep the order the
  /// paginator delivered, because the callback receiver owns sorting. Otherwise
  /// an active sort with a comparator reorders the loaded rows locally.
  List<T> _loadedRows() {
    final rows = widget.paginator.items.whereType<T>().toList(growable: false);
    final sort = _effectiveSort;
    if (sort == null || !sort.isOn || widget.onSortChange != null) return rows;

    final comparator = _columnForSort(sort)?.comparator;
    if (comparator == null) return rows;

    return _stableSort(rows, comparator, sort.direction);
  }

  /// Sorts [rows] while keeping equal rows in their loaded order.
  List<T> _stableSort(
    List<T> rows,
    int Function(T a, T b) comparator,
    LdSortOptionDirection direction,
  ) {
    final order = List<int>.generate(rows.length, (index) => index);
    order.sort((a, b) {
      final result = comparator(rows[a], rows[b]);
      final directed = direction == LdSortOptionDirection.desc ? -result : result;
      return directed != 0 ? directed : a.compareTo(b);
    });
    return [for (final index in order) rows[index]];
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

    return LdAutoBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (_useCompactLayout(theme, constraints.maxWidth)) {
            return _buildCompactLayout(
              context,
              bounded: constraints.hasBoundedHeight,
            );
          }

          final rows = _loadedRows();
          final hasBoundedHeight = constraints.hasBoundedHeight;
          final viewportWidth = constraints.maxWidth;
          final widths = _resolveColumnWidths(theme, viewportWidth);
          final selectionWidth = _showSelectionControls ? _selectionColumnWidth(theme) : 0.0;
          final contentWidth =
              selectionWidth + widths.fold<double>(0, (sum, width) => sum + width);
          // Append a trailing filler when the table is narrower than the
          // pane instead of stretching honest content widths.
          final hasFiller = viewportWidth.isFinite && contentWidth < viewportWidth;
          final tableWidth = viewportWidth.isFinite ? math.max(viewportWidth, contentWidth) : contentWidth;

          return Stack(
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
                        selectionWidth: selectionWidth,
                        allSelected: _allLoadedSelected,
                        onSelectAllChanged: _showSelectionControls &&
                                widget.selectionMode == LdDataTableSelectionMode.multi
                            ? _onSelectAllChanged
                            : null,
                        hasFiller: hasFiller,
                        sortDirectionFor: _sortDirectionFor,
                        onSortColumn: _cycleSort,
                      ),
                      if (hasBoundedHeight)
                        Expanded(
                          child: _buildBody(
                            context,
                            bounded: true,
                            widths: widths,
                            selectionWidth: selectionWidth,
                            hasFiller: hasFiller,
                          ),
                        )
                      else
                        _buildBody(
                          context,
                          bounded: false,
                          widths: widths,
                          selectionWidth: selectionWidth,
                          hasFiller: hasFiller,
                        ),
                    ],
                  ),
                ),
              ),
              _buildMeasurementTree(context, theme, rows),
            ],
          );
        },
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
  Widget _buildCompactLayout(BuildContext context, {required bool bounded}) {
    return CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildCompactSlivers(context),
    );
  }

  List<Widget> _buildCompactSlivers(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
        return _buildCompactLoadingSlivers(theme);
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final rows = _loadedRows();
    if (rows.isEmpty) {
      return _buildCompactLoadingSlivers(theme);
    }

    final gap = theme.paddingSize(size: LdSize.s);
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
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : gap),
              child: _LdDataTableCompactRow<T, IdType>(
                key: ValueKey<IdType>(row.id),
                row: row,
                columns: widget.columns,
                density: widget.density,
                isOdd: index.isOdd,
                onRowPressed: widget.onRowPressed,
                showSelectionControl: _showSelectionControls,
                selectionMode: widget.selectionMode,
                isSelected: _selection.contains(row.id),
                onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
              ),
            );
          },
        ),
      ),
    ];
  }

  /// Skeleton Compact Rows shaped like the derived cards while loading.
  List<Widget> _buildCompactLoadingSlivers(LdTheme theme) {
    if (widget.loadingBuilder != null) {
      return [
        SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns)),
      ];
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

  /// Width of the leading selection column.
  ///
  /// The control has a fixed size, so the width is derived from the theme
  /// instead of a measurement pass, but it participates in the table width and
  /// in the header, row and skeleton layouts so every Column stays aligned.
  double _selectionColumnWidth(LdTheme theme) {
    return _selectionControlSize(theme) + theme.paddingSize(size: LdSize.s) * 2;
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle(
                style: headerStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: column.header(context),
              ),
              // Sortable headers render an indicator next to the label, so its
              // width has to be part of the measured content width.
              if (column.isSortable) ...[
                SizedBox(width: _sortIconGap(theme)),
                Icon(
                  LucideIcons.arrowUpDown,
                  size: _sortIconSize(theme),
                ),
              ],
            ],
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
    required double selectionWidth,
    required bool hasFiller,
  }) {
    return CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildBodySlivers(
        context,
        widths: widths,
        selectionWidth: selectionWidth,
        hasFiller: hasFiller,
      ),
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context, {
    required List<double> widths,
    required double selectionWidth,
    required bool hasFiller,
  }) {
    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
        return _buildLoadingSlivers(
          context,
          widths: widths,
          selectionWidth: selectionWidth,
        );
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final rows = _loadedRows();
    if (rows.isEmpty) {
      return _buildLoadingSlivers(
        context,
        widths: widths,
        selectionWidth: selectionWidth,
      );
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
                selectionWidth: selectionWidth,
                hasFiller: hasFiller,
                isOdd: index.isOdd,
                onRowPressed: widget.onRowPressed,
                showSelectionControl: _showSelectionControls,
                selectionMode: widget.selectionMode,
                isSelected: _selection.contains(row.id),
                onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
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
    required double selectionWidth,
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
        selectionWidth: selectionWidth,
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

  /// Width of the leading selection column, or `0` when selection is hidden.
  final double selectionWidth;

  /// Whether every loaded Row is selected.
  final bool allSelected;

  /// Selects or deselects all loaded Rows, or `null` when no header control is
  /// rendered (single-select mode or hidden selection).
  final ValueChanged<bool>? onSelectAllChanged;

  final bool hasFiller;
  final LdSortOptionDirection? Function(LdDataTableColumn<T> column) sortDirectionFor;
  final ValueChanged<LdDataTableColumn<T>> onSortColumn;

  const _LdDataTableHeader({
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
    required this.allSelected,
    required this.onSelectAllChanged,
    required this.hasFiller,
    required this.sortDirectionFor,
    required this.onSortColumn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final textStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s);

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
          if (selectionWidth > 0) _buildSelectionCell(context),
          for (var index = 0; index < columns.length; index++)
            SizedBox(
              width: widths[index],
              child: columns[index].isSortable
                  ? _LdDataTableSortHeader<T>(
                      key: ValueKey('ld-data-table-sort-${columns[index].name}'),
                      column: columns[index],
                      direction: sortDirectionFor(columns[index]),
                      textStyle: textStyle,
                      onPressed: () => onSortColumn(columns[index]),
                    )
                  : _LdDataTableCell(
                      column: columns[index],
                      maxLines: 1,
                      textStyle: textStyle,
                      child: columns[index].header(context),
                    ),
            ),
          if (hasFiller) const Spacer(),
        ],
      ),
    );
  }

  /// Leading header cell that hosts the select-all control.
  Widget _buildSelectionCell(BuildContext context) {
    final selectAll = onSelectAllChanged;
    return SizedBox(
      width: selectionWidth,
      child: selectAll == null
          ? const SizedBox.shrink()
          : _LdDataTableSelectionCell(
              child: _LdDataTableSelectionControl(
                controlKey: const ValueKey('ld-data-table-select-all'),
                mode: LdDataTableSelectionMode.multi,
                checked: allSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: selectAll,
              ),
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
  final VoidCallback onPressed;

  const _LdDataTableSortHeader({
    super.key,
    required this.column,
    required this.direction,
    required this.textStyle,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final label = column.semanticsLabel ?? column.name;
    final directionValue = switch (direction) {
      LdSortOptionDirection.asc => localizations.sortAscending,
      LdSortOptionDirection.desc => localizations.sortDescending,
      null => null,
    };
    final icon = switch (direction) {
      LdSortOptionDirection.asc => LucideIcons.arrowUp,
      LdSortOptionDirection.desc => LucideIcons.arrowDown,
      null => LucideIcons.arrowUpDown,
    };

    final content = Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Row(
        mainAxisAlignment: _headerMainAxisAlignment(column.alignment),
        children: [
          Flexible(
            child: DefaultTextStyle(
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: column.header(context),
            ),
          ),
          SizedBox(width: _sortIconGap(theme)),
          Icon(
            icon,
            size: _sortIconSize(theme),
            color: direction == null ? theme.textMuted : theme.text,
          ),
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
          button: true,
          focused: status.focus,
          label: label,
          value: directionValue,
          hint: direction == null ? localizations.sort : null,
          onTap: onPressed,
          excludeSemantics: true,
          child: Container(
            color: highlighted ? neutralGhostColor(theme, status).surface : null,
            child: child,
          ),
        );
      },
    );
  }
}

/// Main-axis alignment for a header label plus its sort indicator.
MainAxisAlignment _headerMainAxisAlignment(Alignment alignment) {
  if (alignment.x > 0.3) return MainAxisAlignment.end;
  if (alignment.x < -0.3) return MainAxisAlignment.start;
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
  final bool hasFiller;
  final bool isOdd;
  final LdDataTableRowPressed<T>? onRowPressed;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  const _LdDataTableRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
    required this.hasFiller,
    required this.isOdd,
    required this.onRowPressed,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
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
            if (showSelectionControl)
              SizedBox(
                width: selectionWidth,
                child: _LdDataTableSelectionCell(
                  child: _LdDataTableSelectionControl(
                    controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                    mode: selectionMode,
                    checked: isSelected,
                    semanticsLabel: LiquidLocalizations.of(context).select,
                    onChanged: onSelectionChanged,
                  ),
                ),
              ),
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
  final double selectionWidth;
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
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
              selectionWidth: selectionWidth,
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
  final double selectionWidth;

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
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
  final LdDataTableRowPressed<T>? onRowPressed;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  const _LdDataTableCompactRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.isOdd,
    required this.onRowPressed,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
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

    // The title keeps its own line so a leading selection control (#215) and
    // trailing actions (#217) can join it later. The touchable surface below
    // owns the card's focus node, which #219 can lift.
    final content = LdAutoSpace(
      defaultSpacing: spacing,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showSelectionControl) ...[
              _LdDataTableSelectionControl(
                controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                mode: selectionMode,
                checked: isSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: onSelectionChanged,
              ),
              SizedBox(width: theme.paddingSize(size: spacing)),
            ],
            Expanded(
              child: DefaultTextStyle(
                style: titleStyle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                child: (titleColumn.compactCell ?? titleColumn.cell)(context, row),
              ),
            ),
          ],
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
    return LdCard(
      padding: EdgeInsets.zero,
      child: onPressed == null
          ? Padding(padding: padding, child: content)
          : LdTouchableSurface(
              isOdd: isOdd,
              onPressed: () => onPressed(context, row),
              builder: (context, status, child) {
                return Container(
                  color: neutralGhostColor(theme, status).surface,
                  padding: padding,
                  child: content,
                );
              },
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

  const _LdDataTableCompactSkeleton({
    required this.density,
    required this.lineCount,
  });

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

/// Pads a selection control inside its leading table cell.
class _LdDataTableSelectionCell extends StatelessWidget {
  final Widget child;

  const _LdDataTableSelectionCell({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(alignment: Alignment.centerLeft, child: child),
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
        ? LdRadio(
            key: controlKey,
            checked: checked,
            size: LdSize.s,
            onChanged: (_) => onChanged(true),
          )
        : LdCheckbox(
            key: controlKey,
            checked: checked,
            size: LdSize.s,
            onChanged: onChanged,
          );

    return Semantics(
      container: true,
      label: semanticsLabel,
      checked: checked,
      child: ExcludeSemantics(child: control),
    );
  }
}
