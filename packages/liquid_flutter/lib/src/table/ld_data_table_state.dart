part of 'ld_data_table.dart';

class _LdDataTableState<T extends Identifiable<IdType>, IdType> extends State<LdDataTable<T, IdType>> {
  // ---------------------------------------------------------------------------
  // Paginator and refresh state
  // ---------------------------------------------------------------------------

  late final LdRetryController _retryController;

  /// The paginator the table currently listens to.
  ///
  /// Normally the widget's paginator; for [LdDataTable.fromList] it is kept
  /// across rebuilds while the row list is unchanged.
  late LdPaginator<T, IdType> _paginator;

  /// Error thrown while refreshing the table, when the paginator did not record
  /// it itself (for example a throwing fetch before the paginator's own catch).
  LdException? _refreshError;

  // ---------------------------------------------------------------------------
  // Focus and keyboard navigation state
  // ---------------------------------------------------------------------------

  /// Roving focus of the Rows: one node per Row id plus the focused Row id.
  late final _LdDataTableFocusController<IdType> _rowFocus = _LdDataTableFocusController<IdType>(
    onFocused: _onRowFocused,
  );

  /// Focus node of the whole table.
  ///
  /// It never requests focus itself; it only receives key events bubbling up
  /// from a focused Row and tells whether focus is still inside this table.
  final FocusNode _tableFocusNode = FocusNode(debugLabel: 'ld_data_table');

  /// Index of the Row that last held focus in the displayed order.
  ///
  /// Used to choose the nearest Row when the focused Row is no longer loaded
  /// (for example after changing page or filtering).
  int _lastFocusedRowIndex = 0;

  /// A Row that should receive focus once it has been built, if any.
  ///
  /// Keyboard navigation can target a Row that the lazy list has not built
  /// yet; the body is scrolled towards it and focus is retried next frame.
  IdType? _pendingFocusId;
  bool _pendingFocusForward = true;
  int _pendingFocusAttempt = 0;

  /// Whether a post-frame focus sync was already scheduled for this build.
  bool _focusSyncScheduled = false;

  // ---------------------------------------------------------------------------
  // Sort and selection state
  // ---------------------------------------------------------------------------

  /// Sort state used when [LdDataTable.sort] is `null`.
  ///
  /// A controlled [LdDataTable.sort] always wins; this value is only read while
  /// the table owns its sort state.
  LdSortOption<T, IdType>? _internalSort;

  /// Selection used while [LdDataTable.selectedIds] is `null`.
  ///
  /// Ids are never pruned when a Row is no longer loaded, so page changes and
  /// refreshes cannot silently drop a selection.
  Set<IdType> _internalSelection = <IdType>{};

  /// The row id a shift range extends from, or `null` before the first toggle.
  IdType? _selectionAnchor;

  // ---------------------------------------------------------------------------
  // Reorder drag state
  // ---------------------------------------------------------------------------

  /// The id of the Row currently being dragged, or `null`.
  IdType? _reorderDragId;

  /// The local insertion index the drop indicator currently shows, or `null`.
  ///
  /// `0` is above the first loaded Row, `rowCount` is below the last one.
  int? _reorderDropIndex;

  /// The last global pointer position seen during a reorder drag.
  ///
  /// The drop index is derived from this instead of the drag feedback's
  /// position, so the pointer (and not the feedback's anchor) decides the drop.
  Offset? _reorderPointer;

  /// Auto-scrolls the body while a dragged Row is held near its top or bottom
  /// edge. `null` while no drag is active.
  EdgeDraggingAutoScroller? _reorderAutoScroller;

  /// The body scrollable the drag auto-scrolls, captured on drag start.
  ///
  /// Its render box is the *body* viewport, which is what the edge band has to
  /// follow. Deriving it from [MediaQuery] padding would make the band track the
  /// app-bar chrome instead.
  ScrollableState? _reorderScrollable;

  /// One key per Row id, used to measure Row bounds for the drop indicator.
  final Map<IdType, GlobalKey> _reorderRowKeys = {};

  GlobalKey _reorderRowKey(IdType id) =>
      _reorderRowKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'ld_data_table_reorder_row_$id'));

  // ---------------------------------------------------------------------------
  // Marquee (rectangular) selection
  // ---------------------------------------------------------------------------

  /// Key of the table Stack, used to convert marquee pointer positions into
  /// local coordinates for the translucent overlay.
  final GlobalKey _marqueeStackKey = GlobalKey(debugLabel: 'ld_data_table_marquee_stack');

  /// One key per loaded Row id, used to intersect Row bounds with the marquee.
  final Map<IdType, GlobalKey> _marqueeRowKeys = {};

  GlobalKey _marqueeRowKey(IdType id) =>
      _marqueeRowKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'ld_data_table_marquee_row_$id'));

  /// Whether a marquee can start in the current build.
  ///
  /// Set while building the table layout: it is only true for desktop,
  /// multi-select tables with visible selection controls.
  bool _marqueeEnabled = false;

  /// Combined width of the leading control columns (reorder grip + selection),
  /// captured while building so a marquee never starts on top of them.
  double _marqueeLeadingWidth = 0;

  /// Global position the armed marquee started at, or `null` when idle.
  Offset? _marqueeStart;

  /// Last global pointer position while a marquee is armed.
  Offset? _marqueePointer;

  /// The selection at marquee start, which the dragged Rows are unioned with.
  Set<IdType> _marqueeBaseSelection = <IdType>{};

  /// Rows the marquee currently intersects, used as a live preview.
  Set<IdType> _marqueePreview = <IdType>{};

  /// The marquee rectangle in the table Stack's local coordinates, or `null`.
  Rect? _marqueeRect;

  /// Whether the pointer moved far enough to turn the armed press into a drag.
  bool _marqueeDragging = false;

  /// Body scrollable that a marquee auto-scrolls, captured when it arms.
  ScrollableState? _marqueeScrollable;

  EdgeDraggingAutoScroller? _marqueeAutoScroller;

  /// A Row body tap that should be ignored because a marquee consumed the drag.
  bool _suppressRowBodyTap = false;

  // ---------------------------------------------------------------------------
  // Paging state
  // ---------------------------------------------------------------------------

  /// Whether an initial fetch was attempted or the paginator arrived with data.
  ///
  /// Distinguishes "not fetched yet" (loading) from "fetched and empty" (empty),
  /// because both states have [LdPaginator.totalItems] == 0.
  bool _didAttemptInitialFetch = false;
  bool _initialFetchScheduled = false;

  // ---------------------------------------------------------------------------
  // Measurement state
  // ---------------------------------------------------------------------------

  /// Running maximum intrinsic content width per Column name.
  ///
  /// This is the *visible* cache: it is only replaced when a measurement pass
  /// completed, so a density, theme or text-scale change never flashes
  /// equal-width fallback Columns for a frame while the new pass runs.
  ///
  /// Excludes the horizontal Cell padding that the table adds around content.
  final Map<String, double> _contentWidths = {};

  /// Content widths collected by the measurement pass that is currently running.
  ///
  /// Swapped into [_contentWidths] atomically once every header and every loaded
  /// Row reported a size, so the table never renders a mix of old and new
  /// widths.
  final Map<String, double> _pendingContentWidths = {};

  /// Header Columns that already reported a size during the current pass.
  final Set<String> _reportedHeaderColumns = {};

  /// Whether a measurement pass is running and will replace [_contentWidths].
  bool _pendingMeasurement = false;

  /// Rows whose Cells were already measured, together with the measured value.
  ///
  /// Keyed by row id so a page that is loaded later only measures its own rows.
  /// The value identity also catches a row that was updated in place. Cleared
  /// whenever a new measurement pass starts.
  final Map<IdType, T> _measuredRows = {};

  /// Columns that reported their size for a Row during the current pass.
  ///
  /// A Row is only complete once every Column reported; relying on the first
  /// Cell alone could commit a pass before later Cells (or its actions) were
  /// measured and keep stale widths.
  final Map<IdType, Set<String>> _reportedRowColumns = {};

  /// Rows that have actions and therefore must report an action width in the
  /// current pass.
  final Set<IdType> _expectedActionRows = {};

  /// Rows whose actions already reported during the current pass.
  final Set<IdType> _reportedActionRows = {};

  /// Running maximum intrinsic width of the actions of any Row.
  ///
  /// Excludes the horizontal padding of the reserved actions Column.
  double? _actionsContentWidth;

  /// Action width collected by the measurement pass that is currently running.
  double? _pendingActionsContentWidth;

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

  /// Whether a controlled refresh was already observed.
  ///
  /// A refresh replaces the result set (filters, sort or manual refresh), so
  /// paging has to start over even when the total happens to stay the same.
  bool _wasControlledRefresh = false;

  @override
  void initState() {
    super.initState();
    assert(
      widget.pageSizeOptions == null || widget.pageSizeOptions!.every((size) => size > 0),
      'pageSizeOptions must contain only positive page sizes.',
    );
    _paginator = widget.paginator;
    _retryController = LdRetryController(
      onRetry: () => _onRefresh(),
      config: widget.retryConfig ?? LdRetryConfig.unlimitedManualRetries(),
    );
    _didAttemptInitialFetch = _paginatorHasData;
    _measuredTotalItems = _paginator.totalItems;
    _wasControlledRefresh = _paginator.isControlledRefresh;
    _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(_paginator);
    _paginator.addListener(_onPaginatorChanged);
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
    if (widget.selectionMode == LdDataTableSelectionMode.single && _internalSelection.length > 1) {
      _internalSelection = {_internalSelection.first};
    }
    if (!identical(oldWidget.rowActions, widget.rowActions)) {
      // A different action builder can produce different action widths.
      _invalidateMeasurements();
    }
    final previousPaginator = _paginator;
    final nextPaginator = _resolvePaginator(previousPaginator);
    final paginatorChanged = !identical(previousPaginator, nextPaginator);
    if ((!_reorderEnabled || paginatorChanged) && _reorderDragId != null) {
      // Reordering disappeared mid-drag: forget the drag instead of reporting
      // indices the new widget tree no longer supports.
      _abortReorder();
    }
    if (!_sameSort(oldWidget.sort, widget.sort)) {
      // A new sort means a new result set, so paging has to start over.
      _resetPageIndex();
    }
    if (paginatorChanged || oldWidget.pagination != widget.pagination) {
      _resetPageIndex();
    }
    if (paginatorChanged) {
      previousPaginator.removeListener(_onPaginatorChanged);
      _paginator = nextPaginator;
      _paginator.addListener(_onPaginatorChanged);
      _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(_paginator);
      _initialFetchScheduled = false;
      _didAttemptInitialFetch = _paginatorHasData;
      _measuredTotalItems = _paginator.totalItems;
      _wasControlledRefresh = _paginator.isControlledRefresh;
      _refreshError = null;
      _invalidateMeasurements();
      _scheduleInitialFetch();
    }
  }

  /// Picks the paginator to listen to, reusing an in-memory one when its rows
  /// did not change between parent rebuilds.
  LdPaginator<T, IdType> _resolvePaginator(LdPaginator<T, IdType> previous) {
    final next = widget.paginator;
    if (previous is _LdDataTableListPaginator<T, IdType> &&
        next is _LdDataTableListPaginator<T, IdType> &&
        listEquals(previous.rows, next.rows)) {
      return previous;
    }
    return next;
  }

  /// Whether two options represent the same sort state.
  bool _sameSort(LdSortOption<T, IdType>? a, LdSortOption<T, IdType>? b) {
    if (a == null || b == null) return a == b;
    return a.hasSameState(b);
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
    _reorderAutoScroller?.stopAutoScroll();
    _marqueeAutoScroller?.stopAutoScroll();
    _retryController.dispose();
    _rowFocus.dispose();
    _tableFocusNode.dispose();
    _paginator.removeListener(_onPaginatorChanged);
    super.dispose();
  }

  bool get _paginatorHasData {
    return _paginator.totalItems > 0 || _paginator.currentItemCount > 0 || _paginator.busy;
  }

  void _onPaginatorChanged() {
    if (!mounted) return;
    if (_measuredTotalItems != _paginator.totalItems) {
      _measuredTotalItems = _paginator.totalItems;
      _invalidateMeasurements();
      _clampPageIndex();
    }
    if (_paginator.isControlledRefresh && !_wasControlledRefresh) {
      // A refresh replaces the result set (for example after filtering), so
      // paging has to start from the first page again.
      _pageIndex = 0;
    }
    _wasControlledRefresh = _paginator.isControlledRefresh;
    // Every paginator change can expose or re-expose a gap, and the paginator
    // drops page requests issued while a controlled refresh runs. Forgetting
    // the requested pages mirrors [LdList], so the next build re-requests the
    // gaps that are still visible; the paginator de-duplicates the fetches.
    _scrollTrigger.reset();
    _updateRetryState();
    setState(() {});
  }

  /// Runs [callback] through [setState], ignoring calls after disposal.
  ///
  /// The focused helper files are extensions on this state, which cannot call
  /// the protected [setState] directly.
  void _mutate(VoidCallback callback) {
    if (!mounted) return;
    setState(callback);
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.columns.isNotEmpty, 'LdDataTable requires at least one LdDataTableColumn.');
    assert(widget.columns.every((column) => column.name.isNotEmpty), 'LdDataTableColumn names must not be empty.');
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

    _scheduleFocusSync();

    return Focus(
      focusNode: _tableFocusNode,
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onTableKeyEvent,
      child: LdAutoBackground(child: LayoutBuilder(builder: _buildTable)),
    );
  }
}
