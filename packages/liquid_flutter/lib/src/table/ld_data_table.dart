import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/paginator_scroll_trigger.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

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

/// How an `LdDataTable` moves through a paginated data source.
enum LdDataTablePaginationMode {
  /// Rows load continuously as the user scrolls towards the end. The default.
  ///
  /// The table renders a skeleton for every slot up to
  /// [LdPaginator.totalItems] that has not been loaded yet and asks the
  /// paginator for the page behind it, reusing the same gap-fill trigger as
  /// [LdList]. Unloaded slots keep the table's height stable and an end loader
  /// appears while a further page is on its way.
  scroll,

  /// Only the current page is visible. A compact footer offers previous and
  /// next navigation, the visible range and an optional page-size choice.
  ///
  /// The page size follows [LdPaginator.pageSize]. Provide [pageSizeOptions]
  /// together with [onPageSizeChanged] to let the user change it; the callback
  /// receives the requested size and is expected to rebuild the paginator with
  /// that size. The table resets to the first page when the size changes.
  paged,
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

/// Builds the trailing action widgets of a Row.
///
/// The returned widgets render inside the reserved actions Column. Actions
/// must be intrinsically sized interactive widgets (icon buttons, menu
/// triggers): the table measures them at unbounded width and never wraps them.
typedef LdDataTableRowActions<T> = List<Widget> Function(
  BuildContext context,
  T row,
);

/// Wraps the content of a Row so callers can attach a context menu.
///
/// [child] is the tappable Row content. Returning it unchanged is a no-op;
/// returning a wrapper (for example `LdMonkeyContextMenu(item: ..., child:
/// child)` in the Monkey adapter) lets the wrapper observe right-click and
/// long-press gestures without the table depending on that library.
typedef LdDataTableRowContextMenuBuilder<T> = Widget Function(
  BuildContext context,
  T row,
  Widget child,
);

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
/// Pagination defaults to [LdDataTablePaginationMode.scroll], which renders a
/// skeleton for every unloaded slot up to [LdPaginator.totalItems] and asks the
/// paginator for the page behind it as the slot becomes visible. Set
/// [pagination] to [LdDataTablePaginationMode.paged] to show one page at a time
/// with previous/next navigation, the visible range and an optional page-size
/// choice. Sorting, filtering (through a paginator refresh) or changing the
/// page size returns paging to the first page; selected ids are kept.
///
/// Per-Row actions are declared with [rowActions] and render in a trailing
/// Column that is reserved in the header and in every Row. Actions that do not
/// fit the Column (see [actionsColumnWidth]) collapse into an ellipsis menu
/// without changing the Row height, and tapping an action never runs
/// [onRowPressed]. [rowContextMenuBuilder] wraps every Row so callers can attach
/// a context menu. Both work in the table layout and in Compact Rows.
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

  /// Builds the trailing action widgets of a Row.
  ///
  /// Actions render inside a trailing Column that is reserved in both the
  /// header and every Row, so the actions of all Rows stay vertically aligned.
  /// The Column is as wide as the widest Row's actions (measured like any
  /// Column) unless [actionsColumnWidth] caps it.
  ///
  /// Actions are interactive widgets, not text. Taps on them are absorbed by
  /// the action and never run [onRowPressed]. When the reserved Column is too
  /// narrow for all actions of a Row, the actions that fit render inline and
  /// the rest collapse into an ellipsis menu that opens on tap. The menu does
  /// not change the Row height.
  ///
  /// Actions are rendered as given, so callers should provide intrinsically
  /// sized widgets (for example icon [LdButton]s) rather than expanding ones.
  /// An action that wants to close the overflow menu can call
  /// `maybePopContextMenu(context)`; the table never closes it automatically
  /// because it cannot know whether an action navigates somewhere else.
  final LdDataTableRowActions<T>? rowActions;

  /// Optional cap on the width available to the actions of a Row.
  ///
  /// In the table layout this is the content width inside the reserved actions
  /// Column, excluding the Column's horizontal padding. Without it the Column
  /// grows to the widest Row's actions. Capping it makes actions overflow into
  /// the menu instead of widening the table.
  ///
  /// Compact Rows bound their inline actions to this width as well (or to 60%
  /// of the card when it is not provided) and move the rest into the menu.
  final double? actionsColumnWidth;

  /// Wraps the content of every Row so callers can attach a context menu.
  ///
  /// The builder runs for the table layout and for Compact Rows and receives
  /// the Row, so an adapter can inject per-item context actions. The table does
  /// not provide a context menu itself and never imports such a library.
  final LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder;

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

  /// How the table moves through a paginated data source.
  ///
  /// Defaults to [LdDataTablePaginationMode.scroll], which loads further pages
  /// as the user reaches the end. [LdDataTablePaginationMode.paged] shows one
  /// page at a time with a footer for navigation.
  final LdDataTablePaginationMode pagination;

  /// Page sizes offered in the paged mode footer.
  ///
  /// Only used together with [onPageSizeChanged]. The table itself never
  /// mutates [LdPaginator.pageSize]; the callback lets the caller rebuild or
  /// replace the paginator with the requested size. The table resets to the
  /// first page when the size changes.
  final List<int>? pageSizeOptions;

  /// Called when the user picks a page size from the paged mode footer.
  ///
  /// Rebuild the paginator with the new [LdPaginator.pageSize] in response. The
  /// table already reset its page index to the first page before this callback
  /// runs.
  final ValueChanged<int>? onPageSizeChanged;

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
    this.rowActions,
    this.actionsColumnWidth,
    this.rowContextMenuBuilder,
    this.selectionMode = LdDataTableSelectionMode.multi,
    this.selectedIds,
    this.onSelectionChange,
    this.showSelectionControls = true,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.retryConfig,
    this.pagination = LdDataTablePaginationMode.scroll,
    this.pageSizeOptions,
    this.onPageSizeChanged,
    this.loadingRowCount = 5,
    this.showSeparators = true,
    this.layout = LdDataTableLayout.auto,
    this.minTableWidth,
  })  : assert(loadingRowCount >= 0, 'loadingRowCount must not be negative.'),
        assert(
          minTableWidth == null || minTableWidth > 0,
          'minTableWidth must be greater than 0 when provided.',
        ),
        assert(
          actionsColumnWidth == null || actionsColumnWidth > 0,
          'actionsColumnWidth must be greater than 0 when provided.',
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
    LdDataTableRowActions<T>? rowActions,
    double? actionsColumnWidth,
    LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder,
    LdDataTableSelectionMode selectionMode = LdDataTableSelectionMode.multi,
    Set<IdType>? selectedIds,
    ValueChanged<Set<IdType>>? onSelectionChange,
    bool showSelectionControls = true,
    LdDataTableEmptyBuilder? emptyBuilder,
    LdDataTableLoadingBuilder<T>? loadingBuilder,
    LdDataTableErrorBuilder? errorBuilder,
    LdRetryConfig? retryConfig,
    LdDataTablePaginationMode pagination = LdDataTablePaginationMode.scroll,
    List<int>? pageSizeOptions,
    ValueChanged<int>? onPageSizeChanged,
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
      rowActions: rowActions,
      actionsColumnWidth: actionsColumnWidth,
      rowContextMenuBuilder: rowContextMenuBuilder,
      selectionMode: selectionMode,
      selectedIds: selectedIds,
      onSelectionChange: onSelectionChange,
      showSelectionControls: showSelectionControls,
      emptyBuilder: emptyBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      retryConfig: retryConfig,
      pagination: pagination,
      pageSizeOptions: pageSizeOptions,
      onPageSizeChanged: onPageSizeChanged,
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
  bool get _showSelectionControls => widget.onSelectionChange != null && widget.showSelectionControls;

  /// Whether every Row the user can currently see is selected.
  bool get _allLoadedSelected {
    final rows = _displayRows();
    return rows.isNotEmpty && rows.every((row) => _selection.contains(row.id));
  }

  /// The ids of the visible Rows between [anchor] and [target], inclusive.
  ///
  /// Indices come from the display order, so a range works in a sorted table.
  Set<IdType> _rangeIds(IdType anchor, IdType target) {
    final rows = _displayRows();
    final start = rows.indexWhere((row) => row.id == anchor);
    final end = rows.indexWhere((row) => row.id == target);
    if (start < 0 || end < 0) return <IdType>{};

    return {
      for (var index = math.min(start, end); index <= math.max(start, end); index++) rows[index].id,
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

  /// Selects or deselects every visible Row, leaving other ids untouched.
  void _onSelectAllChanged(bool selected) {
    final ids = {for (final row in _displayRows()) row.id};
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

  /// Running maximum intrinsic width of the actions of any Row.
  ///
  /// Excludes the horizontal padding of the reserved actions Column.
  double? _actionsContentWidth;

  /// Rows whose actions were already measured.
  ///
  /// Kept apart from [_measuredRows] because a caller may add actions while the
  /// Cells of a row stay the same.
  final Map<IdType, T> _measuredActionsRows = {};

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

  /// Drives gap-fill requests in scroll mode and page requests in paged mode.
  ///
  /// Reuses the same helper as [LdList], so page-size normalization and the
  /// paginator's debounce behavior are identical in both components.
  late LdPaginatorScrollTrigger<T, IdType> _scrollTrigger;

  /// Zero-based index of the visible page in [LdDataTablePaginationMode.paged].
  ///
  /// Ignored in scroll mode. The effective page size is always
  /// [LdPaginator.pageSize].
  int _pageIndex = 0;

  /// Whether the last build saw an error, used to re-arm page requests after
  /// the error clears.
  bool _hadError = false;

  /// Whether a controlled refresh was already observed.
  ///
  /// A refresh replaces the result set (filters, sort or manual refresh), so
  /// paging has to start over even when the total happens to stay the same.
  bool _wasControlledRefresh = false;

  /// Number of loaded Rows at the last build.
  ///
  /// A change means a page was inserted or the data set was replaced, so gap
  /// requests may target new pages and the trigger has to be re-armed.
  int? _loadedItemCount;

  int get _pageSize => widget.paginator.pageSize;

  int get _pageCount {
    final total = widget.paginator.totalItems;
    if (total <= 0) return 1;
    return math.max(1, (total + _pageSize - 1) ~/ _pageSize);
  }

  int get _pageOffset => _pageIndex * _pageSize;

  bool get _isPaged => widget.pagination == LdDataTablePaginationMode.paged;

  /// Whether the paged footer is rendered.
  ///
  /// The footer needs a known range, so it is hidden while loading the first
  /// page, in the empty state and on error — the header stays visible instead.
  bool get _showPagedFooter => _isPaged && widget.paginator.totalItems > 0 && !widget.paginator.hasError;

  @override
  void initState() {
    super.initState();
    _retryController = LdRetryController(
      onRetry: () => _onRefresh(),
      config: widget.retryConfig ?? LdRetryConfig.unlimitedManualRetries(),
    );
    _didAttemptInitialFetch = _paginatorHasData;
    _measuredTotalItems = widget.paginator.totalItems;
    _hadError = widget.paginator.hasError;
    _wasControlledRefresh = widget.paginator.isControlledRefresh;
    _loadedItemCount = widget.paginator.currentItemCount;
    _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(widget.paginator);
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
    if (!identical(oldWidget.rowActions, widget.rowActions)) {
      // A different action builder can produce different action widths.
      _invalidateMeasurements();
    }
    if (!_sameSort(oldWidget.sort, widget.sort)) {
      // A new sort means a new result set, so paging has to start over.
      _resetPageIndex();
    }
    if (!identical(oldWidget.paginator, widget.paginator) || oldWidget.pagination != widget.pagination) {
      _resetPageIndex();
    }
    if (!identical(oldWidget.paginator, widget.paginator)) {
      oldWidget.paginator.removeListener(_onPaginatorChanged);
      widget.paginator.addListener(_onPaginatorChanged);
      _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(widget.paginator);
      _initialFetchScheduled = false;
      _didAttemptInitialFetch = _paginatorHasData;
      _measuredTotalItems = widget.paginator.totalItems;
      _hadError = widget.paginator.hasError;
      _wasControlledRefresh = widget.paginator.isControlledRefresh;
      _loadedItemCount = widget.paginator.currentItemCount;
      _invalidateMeasurements();
      _scheduleInitialFetch();
    }
  }

  /// Whether two options represent the same sort state.
  bool _sameSort(LdSortOption<T, IdType>? a, LdSortOption<T, IdType>? b) {
    if (a == null || b == null) return a == b;
    return a.name == b.name && a.isOn == b.isOn && a.direction == b.direction;
  }

  /// Returns to the first page and forgets queued page requests.
  void _resetPageIndex() {
    _pageIndex = 0;
    _scrollTrigger.reset();
  }

  /// Clamps the page index into the current result set.
  void _clampPageIndex() {
    final lastPage = _pageCount - 1;
    if (_pageIndex > lastPage) {
      _pageIndex = lastPage;
    }
    if (_pageIndex < 0) {
      _pageIndex = 0;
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
      // A replaced or reset data set invalidates both gap memory and page math.
      _scrollTrigger.reset();
      _clampPageIndex();
    }
    if (_hadError != widget.paginator.hasError) {
      _hadError = widget.paginator.hasError;
      // Re-arm gap/page requests so a successful retry can fill them.
      _scrollTrigger.reset();
    }
    if (_loadedItemCount != widget.paginator.currentItemCount) {
      _loadedItemCount = widget.paginator.currentItemCount;
      // A page arrived or the data set was replaced: new gaps may be exposed.
      _scrollTrigger.reset();
    }
    if (widget.paginator.isControlledRefresh && !_wasControlledRefresh) {
      // A refresh replaces the result set (for example after filtering), so
      // paging has to start from the first page again.
      _pageIndex = 0;
      _scrollTrigger.reset();
    }
    _wasControlledRefresh = widget.paginator.isControlledRefresh;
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

    _resetPageIndex();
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

  /// Whether rows are reordered locally instead of by a sort callback.
  bool get _sortsLocally {
    final sort = _effectiveSort;
    return sort != null && sort.isOn && widget.onSortChange == null && _columnForSort(sort)?.comparator != null;
  }

  /// The Rows the user can currently act on.
  ///
  /// In scroll mode that is every loaded Row; in paged mode only the current
  /// page. Selection ranges and the header select-all use this so they never
  /// reach into a page the user cannot see.
  List<T> _displayRows() {
    if (!_isPaged) return _loadedRows();
    return _pageRows();
  }

  /// The loaded Rows of the current page, in display order.
  List<T> _pageRows() {
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;
    final start = _pageOffset;
    final end = math.min(start + _pageSize, total);

    final rows = <T>[
      for (var position = start; position < end; position++)
        if (map[position]?.value != null) map[position]!.value as T,
    ];

    final sort = _effectiveSort;
    if (_sortsLocally) {
      final comparator = _columnForSort(sort!)!.comparator!;
      return _stableSort(rows, comparator, sort.direction);
    }
    return rows;
  }

  /// The page slots the body renders, including not-yet-loaded gaps.
  List<_LdDataTableSlot<T>> _slots() {
    return _isPaged ? _pagedSlots() : _scrollSlots();
  }

  /// Slots for one page: only `[offset, offset + pageSize)` positions.
  ///
  /// A local sort reorders the loaded slots of this page; gaps keep their real
  /// position so a pending fetch still targets the right page.
  List<_LdDataTableSlot<T>> _pagedSlots() {
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;
    final start = _pageOffset;
    final end = math.min(start + _pageSize, total);

    final slots = [
      for (var position = start; position < end; position++)
        _LdDataTableSlot<T>(position: position, item: map[position]),
    ];

    if (!_sortsLocally) return slots;

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = slots.where((slot) => slot.item?.value != null).toList()
      ..sort((a, b) {
        final result = comparator(a.item!.value as T, b.item!.value as T);
        final directed = sort.direction == LdSortOptionDirection.desc ? -result : result;
        return directed != 0 ? directed : a.position.compareTo(b.position);
      });

    return [
      ...loaded,
      ...slots.where((slot) => slot.item?.value == null),
    ];
  }

  /// Slots for the whole loaded range, with a placeholder for every gap.
  ///
  /// Without a local sort the global position order is kept so a gap appears
  /// exactly where its Row will land. With a local sort the loaded Rows move to
  /// the top but keep their paginator position for pending-refresh requests;
  /// the remaining slots still map to their real position.
  List<_LdDataTableSlot<T>> _scrollSlots() {
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;

    if (!_sortsLocally) {
      return [
        for (var position = 0; position < total; position++)
          _LdDataTableSlot<T>(position: position, item: map[position]),
      ];
    }

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = map.entries.where((entry) => entry.value.value != null).toList()
      ..sort((a, b) {
        final result = comparator(a.value.value as T, b.value.value as T);
        final directed = sort.direction == LdSortOptionDirection.desc ? -result : result;
        return directed != 0 ? directed : a.key.compareTo(b.key);
      });

    return [
      for (final entry in loaded) _LdDataTableSlot<T>(position: entry.key, item: entry.value),
      for (var position = 0; position < total; position++)
        if (map[position]?.value == null) _LdDataTableSlot<T>(position: position),
    ];
  }

  /// Moves to [pageIndex] in paged mode, clamped to the available pages.
  void _goToPage(int pageIndex) {
    final clamped = pageIndex.clamp(0, _pageCount - 1).toInt();
    if (clamped == _pageIndex) return;
    setState(() => _pageIndex = clamped);
    _scrollTrigger.reset();
  }

  /// Resets to the first page and reports the requested page size.
  void _onPageSizeChanged(int size) {
    if (size <= 0) return;
    if (_pageIndex != 0) {
      setState(() => _pageIndex = 0);
    }
    _scrollTrigger.reset();
    widget.onPageSizeChanged?.call(size);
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
    _actionsContentWidth = null;
    _measuredActionsRows.clear();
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

  /// Records the measured width of a Row's actions and marks the row as
  /// measured for action purposes.
  void _onActionsMeasured(T row, double width) {
    if (!mounted) return;
    final alreadyMeasured = identical(_measuredActionsRows[row.id], row);
    final current = _actionsContentWidth;
    final grew = current == null || width > current;
    if (alreadyMeasured && !grew) return;
    setState(() {
      _measuredActionsRows[row.id] = row;
      if (grew) {
        _actionsContentWidth = width;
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
          final rows = _loadedRows();
          final actionsByRow = _buildRowActions(context, rows);
          final hasActions = actionsByRow.values.any((actions) => actions.isNotEmpty);
          final actionsContentWidth = hasActions ? _resolveActionsContentWidth(theme) : 0.0;
          final actionsPadding = theme.paddingSize(size: LdSize.s) * 2;
          final actionsWidth = hasActions ? actionsContentWidth + actionsPadding : 0.0;

          if (_useCompactLayout(theme, constraints.maxWidth)) {
            return _buildCompactLayout(
              context,
              bounded: constraints.hasBoundedHeight,
              actionsByRow: actionsByRow,
            );
          }

          final hasBoundedHeight = constraints.hasBoundedHeight;
          final viewportWidth = constraints.maxWidth;
          final widths = _resolveColumnWidths(theme, viewportWidth);
          final selectionWidth = _showSelectionControls ? _selectionColumnWidth(theme) : 0.0;
          final contentWidth = selectionWidth + widths.fold<double>(0, (sum, width) => sum + width) + actionsWidth;
          // Append a trailing filler when the table is narrower than the
          // pane instead of stretching honest content widths.
          final hasFiller = viewportWidth.isFinite && contentWidth < viewportWidth;
          final tableWidth = viewportWidth.isFinite ? math.max(viewportWidth, contentWidth) : contentWidth;

          final table = Stack(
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
                        actionsWidth: actionsWidth,
                        allSelected: _allLoadedSelected,
                        onSelectAllChanged:
                            _showSelectionControls && widget.selectionMode == LdDataTableSelectionMode.multi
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
                            actionsWidth: actionsWidth,
                            actionsByRow: actionsByRow,
                            hasFiller: hasFiller,
                          ),
                        )
                      else
                        _buildBody(
                          context,
                          bounded: false,
                          widths: widths,
                          selectionWidth: selectionWidth,
                          actionsWidth: actionsWidth,
                          actionsByRow: actionsByRow,
                          hasFiller: hasFiller,
                        ),
                    ],
                  ),
                ),
              ),
              _buildMeasurementTree(context, theme, rows, actionsByRow: actionsByRow),
            ],
          );

          if (!_showPagedFooter) return table;

          // The footer spans the viewport rather than the (possibly wider)
          // table content, so it never drifts with horizontal scrolling.
          return Column(
            mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasBoundedHeight) Expanded(child: table) else table,
              _buildPaginationFooter(context),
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
  Widget _buildCompactLayout(
    BuildContext context, {
    required bool bounded,
    required Map<IdType, List<Widget>> actionsByRow,
  }) {
    final scrollView = CustomScrollView(
      shrinkWrap: !bounded,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: _buildCompactSlivers(
        context,
        actionsByRow: actionsByRow,
      ),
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

  List<Widget> _buildCompactSlivers(
    BuildContext context, {
    required Map<IdType, List<Widget>> actionsByRow,
  }) {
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

    final slots = _slots();
    if (slots.isEmpty) {
      return _buildCompactLoadingSlivers(theme);
    }

    final loadedCount = slots.where((slot) => slot.item?.value != null).length;
    final showEndLoader = !_isPaged && widget.paginator.busy && loadedCount < widget.paginator.totalItems;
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
            final rowWidget = _LdDataTableCompactRow<T, IdType>(
              key: ValueKey<IdType>(row.id),
              row: row,
              columns: widget.columns,
              density: widget.density,
              isOdd: index.isOdd,
              onRowPressed: widget.onRowPressed,
              actions: actionsByRow[row.id] ?? const [],
              actionsWidthCap: widget.actionsColumnWidth,
              showSelectionControl: _showSelectionControls,
              selectionMode: widget.selectionMode,
              isSelected: _selection.contains(row.id),
              onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
            );
            return Padding(
              padding: padding,
              child: widget.rowContextMenuBuilder?.call(context, row, rowWidget) ?? rowWidget,
            );
          },
        ),
      ),
      if (showEndLoader)
        const SliverToBoxAdapter(
          child: _LdDataTableLoadingMore(
            key: ValueKey('ld-data-table-loading-more'),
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

  /// Builds the trailing action widgets of every loaded Row, keyed by row id.
  ///
  /// Built once per build so the header, the Rows and the measurement pass all
  /// agree on whether a Row has actions and how wide they are.
  Map<IdType, List<Widget>> _buildRowActions(BuildContext context, List<T> rows) {
    final builder = widget.rowActions;
    if (builder == null) return <IdType, List<Widget>>{};
    return <IdType, List<Widget>>{
      for (final row in rows) row.id: builder(context, row),
    };
  }

  /// Width available to the actions content inside the reserved Column.
  ///
  /// Measured like any Column, capped by [LdDataTable.actionsColumnWidth]. The
  /// fallback keeps the first frame sensible before measurement ran.
  double _resolveActionsContentWidth(LdTheme theme) {
    final measured = _actionsContentWidth;
    final cap = widget.actionsColumnWidth;
    if (cap != null) return math.min(measured ?? cap, cap);
    return measured ?? _actionSlotSize(theme);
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
      if (measured == null || !identical(measured, row)) {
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

      final actions = actionsByRow[row.id];
      if (actions == null || actions.isEmpty) continue;
      final measuredActions = _measuredActionsRows[row.id];
      if (measuredActions != null && identical(measuredActions, row)) continue;
      children.add(
        _MeasuredWidget(
          key: ValueKey('ld-data-table-actions-${row.id}-$_measurementGeneration'),
          onWidth: (width) => _onActionsMeasured(row, width),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: actionSpacing,
            children: actions,
          ),
        ),
      );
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
    required double selectionWidth,
    required double actionsWidth,
    required Map<IdType, List<Widget>> actionsByRow,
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
        selectionWidth: selectionWidth,
        actionsWidth: actionsWidth,
      );
    }

    final loadedCount = slots.where((slot) => slot.item?.value != null).length;
    final showEndLoader = !_isPaged && widget.paginator.busy && loadedCount < widget.paginator.totalItems;

    return [
      SliverList.builder(
        itemCount: slots.length,
        itemBuilder: (context, index) => _buildSlot(
          context,
          slots[index],
          index,
          widths: widths,
          selectionWidth: selectionWidth,
          actionsWidth: actionsWidth,
          actionsByRow: actionsByRow,
          hasFiller: hasFiller,
        ),
      ),
      if (showEndLoader)
        const SliverToBoxAdapter(
          child: _LdDataTableLoadingMore(
            key: ValueKey('ld-data-table-loading-more'),
          ),
        ),
    ];
  }

  /// Renders one global slot: a loaded Row or a skeleton with a gap request.
  Widget _buildSlot(
    BuildContext context,
    _LdDataTableSlot<T> slot,
    int index, {
    required List<double> widths,
    required double selectionWidth,
    required double actionsWidth,
    required Map<IdType, List<Widget>> actionsByRow,
    required bool hasFiller,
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
      onRowPressed: widget.onRowPressed,
      showSelectionControl: _showSelectionControls,
      selectionMode: widget.selectionMode,
      isSelected: _selection.contains(row.id),
      onSelectionChanged: (selected) => _onRowSelectionChanged(row, selected),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSeparators && index > 0) const LdDivider(),
        widget.rowContextMenuBuilder?.call(context, row, rowWidget) ?? rowWidget,
      ],
    );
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
    required double actionsWidth,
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
        actionsWidth: actionsWidth,
        rowCount: widget.loadingRowCount,
        showSeparators: widget.showSeparators,
      ),
    ];
  }

  /// Compact footer for [LdDataTablePaginationMode.paged].
  Widget _buildPaginationFooter(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final total = widget.paginator.totalItems;
    final start = total == 0 ? 0 : math.min(_pageOffset + 1, total);
    final end = math.min(_pageOffset + _pageSize, total);
    final canGoPrevious = _pageIndex > 0;
    final canGoNext = _pageIndex < _pageCount - 1;
    final pageSizeOptions = widget.pageSizeOptions;

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          top: BorderSide(color: theme.border, width: theme.borderWidth),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: theme.paddingSize(size: LdSize.s),
        vertical: theme.paddingSize(size: LdSize.xs),
      ),
      child: Row(
        children: [
          LdText.ls(
            localizations.paginationRange(start, end, total),
            key: const ValueKey('ld-data-table-range'),
          ),
          const Spacer(),
          if (pageSizeOptions != null && pageSizeOptions.isNotEmpty && widget.onPageSizeChanged != null) ...[
            SizedBox(
              width: 96,
              child: LdSelect<int>(
                key: const ValueKey('ld-data-table-page-size'),
                size: LdSize.s,
                value: _pageSize,
                items: [
                  for (final size in _pageSizeChoices(pageSizeOptions))
                    LdSelectItem<int>(
                      value: size,
                      child: LdText.ps('$size'),
                    ),
                ],
                onChanged: _onPageSizeChanged,
              ),
            ),
            ldSpacerM,
          ],
          _PaginationButton(
            buttonKey: const ValueKey('ld-data-table-previous-page'),
            icon: LucideIcons.chevronLeft,
            semanticsLabel: localizations.previousPage,
            enabled: canGoPrevious,
            onPressed: canGoPrevious ? () => _goToPage(_pageIndex - 1) : null,
          ),
          ldSpacerS,
          _PaginationButton(
            buttonKey: const ValueKey('ld-data-table-next-page'),
            icon: LucideIcons.chevronRight,
            semanticsLabel: localizations.nextPage,
            enabled: canGoNext,
            onPressed: canGoNext ? () => _goToPage(_pageIndex + 1) : null,
          ),
        ],
      ),
    );
  }

  /// Declared page sizes, always including the paginator's current page size.
  List<int> _pageSizeChoices(List<int> options) {
    final choices = {...options, _pageSize}.toList()..sort();
    return choices;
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
        child: LdAnimatedLoadingGradient(
          height: theme.labelSize(LdSize.s),
          width: theme.labelSize(LdSize.s) * 6,
        ),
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

  /// Width of the trailing actions Column, or `0` when no Row has actions.
  final double actionsWidth;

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
    required this.actionsWidth,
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
          if (actionsWidth > 0)
            SizedBox(
              key: const ValueKey('ld-data-table-actions-header'),
              width: actionsWidth,
              child: const SizedBox.shrink(),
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
  final double actionsWidth;
  final List<Widget> actions;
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
    required this.actionsWidth,
    required this.actions,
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
            if (actionsWidth > 0 && actions.isNotEmpty)
              SizedBox(
                key: ValueKey('ld-data-table-actions-${row.id}'),
                width: actionsWidth,
                child: _LdDataTableActionCell<T, IdType>(
                  row: row,
                  actions: actions,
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

/// Pads and aligns a Row's actions inside the reserved trailing Column.
class _LdDataTableActionCell<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<Widget> actions;

  const _LdDataTableActionCell({
    required this.row,
    required this.actions,
  });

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

  const _LdDataTableActions({
    required this.row,
    required this.actions,
  });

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

  const _LdDataTableActionOverflowMenu({
    super.key,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return LdContextMenu(
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: true,
      // The menu is a route above the table, so it needs the surface context
      // that every Liquid control reads (buttons would throw without it).
      menuProviders: (context) => [
        Provider<LdSurfaceInfo>.value(value: LdSurfaceInfo.of(context)),
      ],
      builder: (context, isShuttle, open, isOpen, child) => LdButton.ghost(
        size: LdSize.s,
        active: isOpen,
        onPressed: open,
        child: const Icon(LucideIcons.ellipsis),
      ),
      menuBuilder: (context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: LdButtonConfigProvider(
          config: const LdButtonConfig(
            mode: LdButtonMode.ghost,
            disableSqueeze: true,
            alignment: MainAxisAlignment.start,
            width: double.infinity,
            borderRadius: BorderRadius.zero,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: actions,
          ),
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
  final double actionsWidth;
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
    required this.widths,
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
  final double selectionWidth;
  final double actionsWidth;

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
    required this.widths,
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
  final LdDataTableRowPressed<T>? onRowPressed;
  final List<Widget> actions;
  final double? actionsWidthCap;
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
    required this.actions,
    required this.actionsWidthCap,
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
        LayoutBuilder(
          builder: (context, constraints) {
            // Reserve room for the trailing actions on the title line. Without
            // an explicit cap actions get at most 60% of the card so the title
            // stays readable; the rest overflows into the ellipsis menu.
            final maxActions = constraints.maxWidth * 0.6;
            final reserved = actions.isEmpty ? 0.0 : math.min(actionsWidthCap ?? maxActions, maxActions);
            return Row(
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
                if (actions.isNotEmpty) ...[
                  SizedBox(width: theme.paddingSize(size: spacing)),
                  SizedBox(
                    key: ValueKey('ld-data-table-actions-${row.id}'),
                    width: reserved,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _LdDataTableActions<T, IdType>(
                        row: row,
                        actions: actions,
                      ),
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

/// Fallback width of a single action before the measurement pass ran.
double _actionSlotSize(LdTheme theme) => theme.labelSize(LdSize.s) * 1.5;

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
