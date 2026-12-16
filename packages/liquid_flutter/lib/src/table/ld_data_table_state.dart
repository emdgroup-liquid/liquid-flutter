part of 'ld_data_table.dart';

/// [LdPaginator] backed by an in-memory list for [LdDataTable.fromList].
///
/// The marker type lets [_LdDataTableState] keep the paginator across parent
/// rebuilds when the row list did not change, instead of resetting paging and
/// remeasuring every Column on every rebuild.
class _LdDataTableListPaginator<T extends Identifiable<IdType>, IdType> extends LdPaginator<T, IdType> {
  _LdDataTableListPaginator(this.rows)
    : super(
        pageSize: math.max(rows.length, 1),
        debounceTime: Duration.zero,
        initialItems: rows,
        listCache: LdListCache<T, IdType>(),
        fetchListFunction: (parameters) async {
          if (parameters.offset == 0) {
            return LdListPage<T>(newItems: rows, hasMore: false, total: rows.length);
          }
          return LdListPage<T>(newItems: <T>[], hasMore: false, total: rows.length);
        },
      );

  /// The list this paginator was created from, used to detect unchanged rows.
  final List<T> rows;
}

/// Owns the roving focus of an [LdDataTable]'s Rows.
///
/// One [FocusNode] is kept per Row id so a Row that is rebuilt, re-sorted or
/// carried over to a new page keeps the same node (and therefore its focus).
/// The node of a Row that is no longer rendered is disposed by [prune].
///
/// Exactly one Row holds focus at a time because Flutter only ever has one
/// primary focus; [focusedId] is the Row that last received it and is used as
/// the anchor for arrow-key navigation.
class _LdDataTableFocusController<IdType> {
  _LdDataTableFocusController({this.onFocused});

  /// Called whenever a Row gains focus, with that Row's id.
  final void Function(IdType id)? onFocused;

  final Map<IdType, FocusNode> _nodes = {};
  final Map<IdType, VoidCallback> _listeners = {};
  IdType? _focusedId;

  /// The id of the Row that last held focus, or `null` before the first focus.
  IdType? get focusedId => _focusedId;

  /// Whether a Row (or one of its controls) currently holds primary focus.
  bool get hasRowFocus {
    final id = _focusedId;
    return id != null && (_nodes[id]?.hasFocus ?? false);
  }

  /// The focus node of [id], created on first use.
  FocusNode nodeFor(IdType id) {
    final existing = _nodes[id];
    if (existing != null) return existing;

    final node = FocusNode(debugLabel: 'ld_data_table_row_$id');
    void listener() {
      if (!node.hasFocus || _focusedId == id) return;
      _focusedId = id;
      onFocused?.call(id);
    }

    node.addListener(listener);
    _listeners[id] = listener;
    _nodes[id] = node;
    return node;
  }

  /// Disposes the nodes of every Row that is no longer in [liveIds].
  void prune(Set<IdType> liveIds) {
    final stale = _nodes.keys.where((id) => !liveIds.contains(id)).toList(growable: false);
    for (final id in stale) {
      _remove(id);
    }
  }

  /// Disposes every node. Called when the table unmounts.
  void dispose() {
    for (final id in _nodes.keys.toList(growable: false)) {
      _remove(id);
    }
  }

  void _remove(IdType id) {
    final node = _nodes.remove(id);
    final listener = _listeners.remove(id);
    if (node == null) return;
    if (listener != null) node.removeListener(listener);
    if (node.hasFocus) node.unfocus();
    node.dispose();
    if (_focusedId == id) _focusedId = null;
  }
}

class _LdDataTableState<T extends Identifiable<IdType>, IdType> extends State<LdDataTable<T, IdType>> {
  late final LdRetryController _retryController;

  /// The paginator the table currently listens to.
  ///
  /// Normally the widget's paginator; for [LdDataTable.fromList] it is kept
  /// across rebuilds while the row list is unchanged.
  late LdPaginator<T, IdType> _paginator;

  /// Error thrown while refreshing the table, when the paginator did not record
  /// it itself (for example a throwing fetch before the paginator's own catch).
  LdException? _refreshError;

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
  ///
  /// In single-select mode only one id can be active; a controlled parent that
  /// supplies several is normalized to the first one instead of rendering
  /// multiple radio rows as selected.
  Set<IdType> get _selection {
    final raw = widget.selectedIds ?? _internalSelection;
    if (widget.selectionMode == LdDataTableSelectionMode.single && raw.length > 1) {
      return {raw.first};
    }
    return raw;
  }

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

    return {for (var index = math.min(start, end); index <= math.max(start, end); index++) rows[index].id};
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

  /// Handles a tap on a Row body, honouring the modifiers selection understands.
  ///
  /// Shift extends the range from the selection anchor, Cmd/Ctrl toggles the Row
  /// and a plain tap keeps [LdDataTable.onRowPressed] as the primary action. A
  /// table without a primary action toggles the Row instead, so it stays usable.
  void _onRowBodyActivated(BuildContext context, T row) {
    if (_suppressRowBodyTap) return;

    if (_showSelectionControls && widget.selectionMode == LdDataTableSelectionMode.multi) {
      final keyboard = HardwareKeyboard.instance;
      if (keyboard.isShiftPressed) {
        // Reporting `true` makes the shared handler extend the anchor range.
        _onRowSelectionChanged(row, true);
        return;
      }
      if (keyboard.isMetaPressed || keyboard.isControlPressed) {
        _onRowSelectionChanged(row, !_selection.contains(row.id));
        return;
      }
    }

    final onPressed = widget.onRowPressed;
    if (onPressed != null) {
      onPressed(context, row);
      return;
    }

    if (_showSelectionControls) {
      _onRowSelectionChanged(row, !_selection.contains(row.id));
    }
  }

  /// Whether the reorder grip Column is rendered and dragging is wired up.
  ///
  /// Reordering is only meaningful while a *reorderable sort* is active: the
  /// caller opted in with [LdDataTable.reorderable], provides somewhere to
  /// report the order through [LdDataTable.onReorder], and controls an active
  /// [LdDataTable.sort] that declares [LdSortOption.supportsReorder]. Without
  /// such a sort the grips would promise an order the data source does not
  /// own, so they stay hidden.
  bool get _reorderEnabled {
    final sort = widget.sort;
    return widget.reorderable && widget.onReorder != null && sort != null && sort.isOn && sort.supportsReorder;
  }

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

  /// Minimum pointer travel before an armed Shift press becomes a marquee.
  static const double _marqueeDragThreshold = 4;

  /// Whether an initial fetch was attempted or the paginator arrived with data.
  ///
  /// Distinguishes "not fetched yet" (loading) from "fetched and empty" (empty),
  /// because both states have [LdPaginator.totalItems] == 0.
  bool _didAttemptInitialFetch = false;
  bool _initialFetchScheduled = false;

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

  int get _pageSize => _paginator.pageSize;

  int get _pageCount {
    final total = _paginator.totalItems;
    if (total <= 0) return 1;
    return math.max(1, (total + _pageSize - 1) ~/ _pageSize);
  }

  int get _pageOffset => _pageIndex * _pageSize;

  bool get _isPaged => widget.pagination == LdDataTablePaginationMode.paged;

  /// The error currently shown by the table.
  ///
  /// A refresh call that throws before the paginator records the error is
  /// captured in [_refreshError] so the error state is still shown.
  LdException? get _currentError => _paginator.error ?? _refreshError;

  /// Whether the table should render its error state.
  bool get _hasError => _currentError != null;

  /// Whether the paged footer is rendered.
  ///
  /// The footer needs a known range, so it is hidden while loading the first
  /// page, in the empty state and on error — the header stays visible instead.
  bool get _showPagedFooter => _isPaged && _paginator.totalItems > 0 && !_hasError;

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

  /// The Column currently matching [sort], if it is still declared.
  LdDataTableColumn<T>? _columnForSort(LdSortOption<T, IdType> sort) {
    for (final column in widget.columns) {
      if (column.isSortable && column.sortName == sort.name) return column;
    }
    return null;
  }

  /// The active direction of [column], or `null` when it is not sorted.
  LdSortOptionDirection? _sortDirectionFor(LdDataTableColumn<T> column) {
    final sort = _effectiveSort;
    if (sort == null || !sort.isOn) return null;
    if (!column.isSortable || column.sortName != sort.name) return null;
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
      name: column.sortName,
      label: (context) => label,
      icon: (context) => Icon(direction == LdSortOptionDirection.asc ? LucideIcons.arrowUp : LucideIcons.arrowDown),
      isOn: isOn,
      direction: direction,
    );
  }

  /// Cycles [column] unsorted → ascending → descending → unsorted.
  void _cycleSort(LdDataTableColumn<T> column) {
    final current = _effectiveSort;
    final isActive = current != null && current.isOn && current.name == column.sortName;

    final next = switch ((isActive, current?.direction)) {
      (true, LdSortOptionDirection.asc) => _buildSortOption(column, direction: LdSortOptionDirection.desc, isOn: true),
      (true, _) => _buildSortOption(column, direction: LdSortOptionDirection.asc, isOn: false),
      _ => _buildSortOption(column, direction: LdSortOptionDirection.asc, isOn: true),
    };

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
    final rows = _paginator.items.whereType<T>().toList(growable: false);
    final sort = _effectiveSort;
    // Reordering suppresses local sorting: the global indices reported to
    // onReorder follow the displayed order, and a local sort would contradict
    // them.
    if (sort == null || !sort.isOn || widget.onSortChange != null || _reorderEnabled) return rows;

    final comparator = _columnForSort(sort)?.comparator;
    if (comparator == null) return rows;

    return _stableSort(rows, comparator, sort.direction);
  }

  /// Sorts [rows] while keeping equal rows in their loaded order.
  List<T> _stableSort(List<T> rows, int Function(T a, T b) comparator, LdSortOptionDirection direction) {
    return _stableSortBy(
      rows,
      (a, b) => direction == LdSortOptionDirection.desc ? -comparator(a, b) : comparator(a, b),
    );
  }

  /// Sorts [items] by [compare], preserving the input order for equal items.
  List<E> _stableSortBy<E>(Iterable<E> items, int Function(E a, E b) compare) {
    final list = items.toList(growable: false);
    final order = List<int>.generate(list.length, (index) => index);
    order.sort((a, b) {
      final result = compare(list[a], list[b]);
      return result != 0 ? result : a.compareTo(b);
    });
    return [for (final index in order) list[index]];
  }

  /// Whether rows are reordered locally instead of by a sort callback.
  bool get _sortsLocally {
    // Reordering and local sorting contradict each other: see [reorderable].
    if (_reorderEnabled) return false;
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
    return [
      for (final slot in _pagedSlots())
        if (slot.item?.value != null) slot.item!.value as T,
    ];
  }

  // ---------------------------------------------------------------------------
  // Reordering
  // ---------------------------------------------------------------------------

  /// Width of a leading control Column (the reorder grip or the selection cell).
  ///
  /// The control has a fixed icon size, so the width comes from the theme instead
  /// of a measurement pass, but it is part of the table width, the header, the
  /// Rows and the skeletons so every other Column stays aligned.
  double _leadingControlWidth(LdTheme theme) {
    return _selectionControlSize(theme) + theme.paddingSize(size: LdSize.s) * 2;
  }

  /// Builds the drag grip of [row] for the table and the Compact Row layout.
  Widget? _buildReorderGrip(T row, int localIndex) {
    if (!_reorderEnabled) return null;
    return _LdDataTableReorderGrip<T, IdType>(
      key: ValueKey('ld-data-table-reorder-grip-${row.id}'),
      row: row,
      fromIndex: localIndex,
      onDragStarted: _startReorder,
      onDragUpdate: _updateReorderPointer,
      onDragEnd: _finishReorder,
    );
  }

  /// Global paginator indices of the Rows the user can currently reorder.
  ///
  /// In scroll mode that is every loaded Row; in paged mode the current page.
  /// Unloaded slots are never part of it, so a drop can never address them.
  List<int> _reorderPositions() {
    return [for (final row in _displayRows()) _paginator.getItemIndexById(row.id) ?? -1];
  }

  /// The insertion index (between displayed Rows) closest to [globalY].
  ///
  /// Only Rows that are laid out contribute a boundary, so the result can never
  /// point past the loaded Rows: `0` is the top of the first, `rowCount` the
  /// bottom of the last loaded Row.
  int _nearestDropIndex(double globalY) {
    final rows = _displayRows();
    if (rows.isEmpty) return 0;

    final bounds = <int, Rect>{};
    for (var index = 0; index < rows.length; index++) {
      final box = _reorderRowKeys[rows[index].id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      bounds[index] = box.localToGlobal(Offset.zero) & box.size;
    }
    if (bounds.isEmpty) return _reorderDropIndex ?? 0;

    final indices = bounds.keys.toList()..sort();
    final boundaries = <({int index, double y})>[];
    for (var position = 0; position < indices.length; position++) {
      final index = indices[position];
      final rect = bounds[index]!;
      if (position == 0) {
        boundaries.add((index: index, y: rect.top));
      }
      if (position + 1 == indices.length) {
        boundaries.add((index: index + 1, y: rect.bottom));
      } else {
        final next = indices[position + 1];
        boundaries.add((index: next, y: (rect.bottom + bounds[next]!.top) / 2));
      }
    }

    var best = boundaries.first;
    for (final boundary in boundaries.skip(1)) {
      if ((boundary.y - globalY).abs() < (best.y - globalY).abs()) best = boundary;
    }
    return best.index.clamp(0, rows.length);
  }

  /// The rect used by [EdgeDraggingAutoScroller] to decide whether the pointer
  /// is close enough to a viewport edge to keep scrolling.
  ///
  /// The band is centered on the pointer and derived from the actual body
  /// viewport (its render box), so it follows the body edge in a bounded pane
  /// and stays correct underneath app-bar padding. A band that does not fit the
  /// viewport would make the scroller bounce, so it is capped to a fraction of
  /// the viewport height.
  Rect _reorderDragRect(Offset globalPosition) => _dragRectFor(_reorderScrollable, globalPosition);

  /// Edge auto-scroll band for [scrollable] centered on [globalPosition].
  Rect _dragRectFor(ScrollableState? scrollable, Offset globalPosition) {
    final box = scrollable?.context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) {
      return Rect.fromCenter(center: globalPosition, width: 1, height: 1);
    }

    final viewport = box.localToGlobal(Offset.zero) & box.size;
    final band = math.max(1.0, math.min(_dragEdgeBandMaxHeight, viewport.height / _dragEdgeBandViewportFraction));
    return Rect.fromCenter(center: globalPosition, width: 1, height: band * 2);
  }

  /// Creates an edge auto-scroller when [scrollable] can actually scroll.
  EdgeDraggingAutoScroller? _createAutoScroller(ScrollableState? scrollable, VoidCallback onScroll) {
    if (scrollable == null ||
        !scrollable.position.hasContentDimensions ||
        scrollable.position.maxScrollExtent <= scrollable.position.minScrollExtent) {
      return null;
    }
    return EdgeDraggingAutoScroller(
      scrollable,
      onScrollViewScrolled: onScroll,
      velocityScalar: _autoScrollVelocityScalar,
    );
  }

  /// Starts dragging [row], which sits at [localIndex] in the displayed order.
  void _startReorder(T row, int localIndex) {
    if (_reorderDragId != null) return;
    unawaited(HapticFeedback.mediumImpact());

    final scrollable = _reorderRowKey(row.id).currentContext?.findAncestorStateOfType<ScrollableState>();
    // An unbounded table (inside a scrolling page) has nothing to auto-scroll.
    final autoScroller = _createAutoScroller(scrollable, _onReorderAutoScroll);
    _reorderScrollable = autoScroller == null ? null : scrollable;
    _reorderAutoScroller?.stopAutoScroll();
    _reorderAutoScroller = autoScroller;

    setState(() {
      _reorderDragId = row.id;
      _reorderDropIndex = localIndex;
      _reorderPointer = null;
    });
  }

  /// Tracks the pointer and moves the drop indicator to the nearest boundary.
  ///
  /// The first update after the drag is accepted reports the pointer-down
  /// position in [DragUpdateDetails.globalPosition] together with the movement
  /// that triggered acceptance in [DragUpdateDetails.delta], so the pointer is
  /// tracked by accumulating deltas instead of reading `globalPosition`.
  void _updateReorderPointer(DragUpdateDetails details) {
    if (_reorderDragId == null) return;

    final position = (_reorderPointer ?? details.globalPosition) + details.delta;
    _reorderPointer = position;

    final next = _nearestDropIndex(position.dy);
    if (next != _reorderDropIndex) {
      setState(() => _reorderDropIndex = next);
    }
    _reorderAutoScroller?.startAutoScrollIfNecessary(_reorderDragRect(position));
  }

  /// Keeps the drop indicator in sync while the body auto-scrolls under the
  /// pointer.
  void _onReorderAutoScroll() {
    final pointer = _reorderPointer;
    if (!mounted || _reorderDragId == null || pointer == null) return;

    final next = _nearestDropIndex(pointer.dy);
    if (next != _reorderDropIndex) {
      setState(() => _reorderDropIndex = next);
    }
    _reorderAutoScroller?.startAutoScrollIfNecessary(_reorderDragRect(pointer));
  }

  /// Finishes a drag: maps the displayed insertion index to a global paginator
  /// index and reports the move.
  void _finishReorder() {
    final id = _reorderDragId;
    if (id == null) return;
    final pointer = _reorderPointer;
    final rows = _displayRows();
    final positions = _reorderPositions();

    final from = _paginator.getItemIndexById(id);

    int? to;
    if (pointer != null && positions.isNotEmpty) {
      // Clamp the insertion index onto a loaded Row: dropping below the last
      // loaded Row reports that Row's index instead of an unloaded slot.
      final drop = _nearestDropIndex(pointer.dy).clamp(0, positions.length - 1);
      to = positions[drop];
    }

    _abortReorder();

    if (from == null || to == null || from == to) return;

    T? dragged;
    for (final row in rows) {
      if (row.id == id) {
        dragged = row;
        break;
      }
    }
    dragged ??= _paginator.getItemById(id)?.value;
    if (dragged == null) return;

    widget.onReorder!(dragged, from, to);

    // Announce the move for screen-reader users. A no-op drop returns above, so
    // only a real change is spoken.
    final localizations = LiquidLocalizations.of(context);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        localizations.rowMoved(to + 1),
        direction,
        assertiveness: Assertiveness.assertive,
      ),
    );
  }

  /// Clears every trace of the drag without reporting anything.
  void _abortReorder() {
    _reorderAutoScroller?.stopAutoScroll();
    _reorderAutoScroller = null;
    _reorderScrollable = null;
    if (!mounted) return;
    setState(() {
      _reorderDragId = null;
      _reorderDropIndex = null;
      _reorderPointer = null;
    });
  }

  /// Wraps a rendered Row in a drop target and, while a drag is active, in the
  /// drop indicator at its top or bottom edge.
  Widget _wrapReorderTarget(
    Widget child,
    _LdDataTableSlot<T> slot, {
    required Map<IdType, int> reorderIndexById,
    required int reorderRowCount,
  }) {
    final row = slot.item?.value;
    if (!_reorderEnabled || row == null) return child;

    final localIndex = reorderIndexById[row.id];
    if (localIndex == null) return child;

    final dropIndex = _reorderDropIndex;
    final showAbove = dropIndex == localIndex;
    final showBelow = dropIndex == reorderRowCount && localIndex == reorderRowCount - 1;

    final target = DragTarget<int>(
      key: ValueKey('ld-data-table-drop-target-${row.id}'),
      onWillAcceptWithDetails: (_) => _reorderDragId != null,
      onAcceptWithDetails: (_) {},
      builder: (context, candidateData, rejectedData) => KeyedSubtree(key: _reorderRowKey(row.id), child: child),
    );

    if (!showAbove && !showBelow) return target;

    return Stack(
      children: [
        target,
        if (showAbove) const Positioned(top: 0, left: 0, right: 0, child: _LdDataTableDropIndicator()),
        if (showBelow) const Positioned(bottom: 0, left: 0, right: 0, child: _LdDataTableDropIndicator()),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Marquee (rectangular) selection
  // ---------------------------------------------------------------------------

  /// Pretends a Row body tap was consumed, so a marquee that ended with a tiny
  /// drag cannot also toggle the Row it started on.
  void _suppressNextRowBodyTap() {
    _suppressRowBodyTap = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _suppressRowBodyTap = false);
  }

  /// Arms a marquee when Shift was held while pressing on a loaded Row body.
  ///
  /// Presses on the leading control columns (reorder grip and selection cell)
  /// are ignored so those controls and their own drags keep working.
  void _onMarqueePointerDown(PointerDownEvent event) {
    if (!_marqueeEnabled || _marqueeStart != null) return;
    if (!HardwareKeyboard.instance.isShiftPressed) return;

    final hit = _rowBoundsAt(event.position);
    if (hit == null) return;

    // Ignore the leading control columns: their own gestures own those pixels.
    if (event.position.dx < hit.rect.left + _marqueeLeadingWidth) return;

    _marqueeStart = event.position;
    _marqueePointer = event.position;
    _marqueeBaseSelection = {..._selection};
    _marqueePreview = <IdType>{};
    _marqueeRect = null;
    _marqueeDragging = false;
    _marqueeScrollable = _marqueeScrollableFor(hit.id);
  }

  /// Tracks the pointer and turns the armed press into a marquee once it moves.
  void _onMarqueePointerMove(PointerMoveEvent event) {
    if (_marqueeStart == null) return;
    _marqueePointer = event.position;

    if (!_marqueeDragging) {
      if ((event.position - _marqueeStart!).distance < _marqueeDragThreshold) return;
      _marqueeDragging = true;
      _marqueeAutoScroller?.stopAutoScroll();
      _marqueeAutoScroller = _createAutoScroller(_marqueeScrollable, _onMarqueeAutoScroll);
    }

    _updateMarqueeSelection();
  }

  /// Commits the rows the marquee added to the selection.
  void _onMarqueePointerUp(PointerUpEvent event) {
    if (_marqueeStart == null) return;
    final wasDragging = _marqueeDragging;
    final preview = _marqueePreview;
    final base = _marqueeBaseSelection;

    _stopMarquee();
    if (!wasDragging) return;

    // A tiny drag can still produce a tap; the marquee already decided.
    _suppressNextRowBodyTap();

    final next = {...base, ...preview};
    if (preview.isNotEmpty) {
      // Continue a following shift-click from the last row the marquee touched.
      final rows = _displayRows();
      for (var index = rows.length - 1; index >= 0; index--) {
        if (preview.contains(rows[index].id)) {
          _selectionAnchor = rows[index].id;
          break;
        }
      }
    }
    if (setEquals(next, _selection)) return;
    _applySelection(next);
  }

  /// Abandons an armed or active marquee without changing the selection.
  void _onMarqueePointerCancel(PointerCancelEvent event) {
    if (_marqueeStart == null) return;
    _stopMarquee();
  }

  /// Clears every trace of the marquee and rebuilds to drop the overlay.
  void _stopMarquee() {
    _marqueeAutoScroller?.stopAutoScroll();
    _marqueeAutoScroller = null;
    _marqueeScrollable = null;
    _marqueeStart = null;
    _marqueePointer = null;
    _marqueeBaseSelection = <IdType>{};
    _marqueePreview = <IdType>{};
    _marqueeDragging = false;
    if (!mounted) return;
    setState(() => _marqueeRect = null);
  }

  /// Keeps the marquee rectangle and preview in sync while the body scrolls.
  void _onMarqueeAutoScroll() {
    if (!mounted || _marqueeStart == null || !_marqueeDragging) return;
    _updateMarqueeSelection();
  }

  /// Recomputes the rectangle and the Rows it intersects.
  ///
  /// Only loaded Rows with a laid-out render box participate, so a marquee can
  /// never reach an unloaded slot.
  void _updateMarqueeSelection() {
    final start = _marqueeStart;
    final pointer = _marqueePointer;
    if (start == null || pointer == null) return;

    final globalRect = Rect.fromPoints(start, pointer);
    final box = _marqueeStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final localRect = box.globalToLocal(globalRect.topLeft) & globalRect.size;

    final preview = <IdType>{};
    for (final row in _displayRows()) {
      final rowBox = _marqueeRowKeys[row.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (rowBox == null || !rowBox.hasSize) continue;
      final rowRect = rowBox.localToGlobal(Offset.zero) & rowBox.size;
      if (globalRect.overlaps(rowRect)) preview.add(row.id);
    }

    setState(() {
      _marqueeRect = localRect;
      _marqueePreview = preview;
    });
    _marqueeAutoScroller?.startAutoScrollIfNecessary(_marqueeDragRect(pointer));
  }

  /// Band around the pointer that drives marquee edge auto-scroll.
  ///
  /// Mirrors the reorder drag band so both drags feel the same, and follows the
  /// actual body viewport instead of the app's padding.
  Rect _marqueeDragRect(Offset globalPosition) => _dragRectFor(_marqueeScrollable, globalPosition);

  /// The loaded Row whose bounds contain [position], with its rect.
  ({IdType id, Rect rect})? _rowBoundsAt(Offset position) {
    for (final row in _displayRows()) {
      final box = _marqueeRowKeys[row.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.contains(position)) return (id: row.id, rect: rect);
    }
    return null;
  }

  /// The body scrollable a marquee started on [id] auto-scrolls.
  ScrollableState? _marqueeScrollableFor(IdType id) {
    final context = _marqueeRowKeys[id]?.currentContext;
    if (context == null) return null;
    return context.findAncestorStateOfType<ScrollableState>();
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
    final map = _paginator.itemsMap;
    final total = _paginator.totalItems;
    final start = _pageOffset;
    final end = math.min(start + _pageSize, total);

    final slots = [
      for (var position = start; position < end; position++)
        _LdDataTableSlot<T>(position: position, item: map[position]),
    ];

    if (!_sortsLocally) return slots;

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = _stableSortBy(slots.where((slot) => slot.item?.value != null), (a, b) {
      final result = comparator(a.item!.value as T, b.item!.value as T);
      final directed = sort.direction == LdSortOptionDirection.desc ? -result : result;
      return directed != 0 ? directed : a.position.compareTo(b.position);
    });

    return [...loaded, ...slots.where((slot) => slot.item?.value == null)];
  }

  /// Slots for the whole loaded range, with a placeholder for every gap.
  ///
  /// Without a local sort the global position order is kept so a gap appears
  /// exactly where its Row will land. With a local sort the loaded Rows move to
  /// the top but keep their paginator position for pending-refresh requests;
  /// the remaining slots still map to their real position.
  List<_LdDataTableSlot<T>> _scrollSlots() {
    final map = _paginator.itemsMap;
    final total = _paginator.totalItems;

    if (!_sortsLocally) {
      return [
        for (var position = 0; position < total; position++)
          _LdDataTableSlot<T>(position: position, item: map[position]),
      ];
    }

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = _stableSortBy(map.entries.where((entry) => entry.value.value != null), (a, b) {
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

  // ---------------------------------------------------------------------------
  // Roving row focus and keyboard navigation
  // ---------------------------------------------------------------------------

  /// Remembers the position of the Row that just gained focus.
  void _onRowFocused(IdType id) {
    final index = _displayRows().indexWhere((row) => row.id == id);
    if (index >= 0) _lastFocusedRowIndex = index;
  }

  /// Keeps the roving focus valid after a rebuild.
  ///
  /// Runs after the frame so Rows that disappeared (page change, filter, reset)
  /// are already unmounted. Nodes of Rows that are no longer displayed are
  /// disposed; when the anchor Row disappeared while focus was inside the
  /// table, the nearest loaded Row takes focus so keyboard navigation does not
  /// silently stop working.
  void _scheduleFocusSync() {
    if (_focusSyncScheduled) return;
    _focusSyncScheduled = true;

    final rows = _displayRows();
    final ids = {for (final row in rows) row.id};
    final anchor = _rowFocus.focusedId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusSyncScheduled = false;
      if (!mounted) return;

      // A page request may be in flight, in which case the new Rows are not
      // loaded yet. Keep the anchor node until they arrive so focus can fall
      // back to the nearest Row afterwards.
      if (rows.isEmpty) return;

      _rowFocus.prune(ids);

      if (anchor == null || ids.contains(anchor)) return;
      if (_focusIsOutsideTable) return;

      // The anchor is gone: continue on the Row nearest to where it was.
      _focusRowAt(_lastFocusedRowIndex.clamp(0, rows.length - 1), forward: true);
    });
  }

  /// Whether focus is on a widget that is not part of this table.
  ///
  /// Focus that fell back to a [FocusScopeNode] (for example after a paged
  /// footer button was activated) does not represent the user working
  /// elsewhere, so it still counts as "inside" the table for focus recovery.
  bool get _focusIsOutsideTable {
    if (_tableFocusNode.hasFocus || _rowFocus.hasRowFocus) return false;
    final primary = FocusManager.instance.primaryFocus;
    return primary != null && primary is! FocusScopeNode;
  }

  /// Whether a text field inside a Cell currently owns the keyboard input.
  bool get _textInputHasFocus {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    return context.widget is EditableText || context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// Handles the keys that move row focus and select every visible Row.
  ///
  /// Only acts while a Row (or one of its controls) holds focus, so text input
  /// in Cells, header controls and the paged footer keep their own behaviour.
  KeyEventResult _onTableKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    // Never steal arrow keys or select-all from a text field inside a Cell.
    if (_textInputHasFocus) return KeyEventResult.ignored;

    final keyboard = HardwareKeyboard.instance;
    final isSelectAll =
        event.logicalKey == LogicalKeyboardKey.keyA && (keyboard.isMetaPressed || keyboard.isControlPressed);

    if (isSelectAll) {
      if (!_rowFocus.hasRowFocus) return KeyEventResult.ignored;
      // Cmd/Ctrl+A mirrors the header select-all, which multi-select provides.
      if (!_showSelectionControls || widget.selectionMode != LdDataTableSelectionMode.multi) {
        return KeyEventResult.ignored;
      }
      _onSelectAllChanged(true);
      return KeyEventResult.handled;
    }

    if (!_rowFocus.hasRowFocus) return KeyEventResult.ignored;

    final rows = _displayRows();
    if (rows.isEmpty) return KeyEventResult.ignored;

    final focusedId = _rowFocus.focusedId;
    final focusedNode = focusedId == null ? null : _rowFocus.nodeFor(focusedId);
    final isActivationKey =
        event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.space;
    if (isActivationKey && (focusedNode?.hasPrimaryFocus ?? false)) {
      // Rows without onRowPressed use _LdDataTableRowFocus instead of
      // LdTouchableSurface, so they need Enter/Space activation here.
      T? focusedRow;
      for (final row in rows) {
        if (row.id == focusedId) {
          focusedRow = row;
          break;
        }
      }
      final rowContext = focusedNode?.context;
      if (focusedRow != null && rowContext != null) {
        _onRowBodyActivated(rowContext, focusedRow);
        return KeyEventResult.handled;
      }
    }

    final focusedIndex = rows.indexWhere((row) => row.id == focusedId);

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _focusRowAt(focusedIndex < 0 ? 0 : math.min(focusedIndex + 1, rows.length - 1), forward: true);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _focusRowAt(focusedIndex < 0 ? 0 : math.max(focusedIndex - 1, 0), forward: false);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.home) {
      _focusRowAt(0, forward: false);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.end) {
      _focusRowAt(rows.length - 1, forward: true);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Moves focus to the Row at [index] of the displayed order.
  void _focusRowAt(int index, {required bool forward}) {
    final rows = _displayRows();
    if (rows.isEmpty) return;
    _focusRowId(rows[index.clamp(0, rows.length - 1)].id, forward: forward);
  }

  /// Gives focus to [id], scrolling it into view first when it is not built.
  void _focusRowId(IdType id, {required bool forward}) {
    final node = _rowFocus.nodeFor(id);
    final rowContext = node.context;
    if (rowContext != null) {
      _pendingFocusId = null;
      node.requestFocus();
      _revealRow(rowContext, forward: forward);
      return;
    }

    _pendingFocusId = id;
    _pendingFocusForward = forward;
    _pendingFocusAttempt = 0;
    _scrollToPendingRow();
  }

  /// Scrolls towards a not-yet-built Row and retries focusing it next frame.
  void _scrollToPendingRow() {
    final id = _pendingFocusId;
    if (!mounted || id == null) return;

    final node = _rowFocus.nodeFor(id);
    final rowContext = node.context;
    if (rowContext != null) {
      _pendingFocusId = null;
      node.requestFocus();
      _revealRow(rowContext, forward: _pendingFocusForward);
      return;
    }

    if (_pendingFocusAttempt >= _maxFocusRetryAttempts) {
      // The Row could not be built (for example because the list has nothing
      // laid out yet); drop the request instead of fighting the scroll view.
      _pendingFocusId = null;
      return;
    }
    _pendingFocusAttempt++;

    _scrollTowardsRow(id);
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToPendingRow());
  }

  /// Jumps the body approximately to where [id] should be laid out.
  ///
  /// Rows have content-driven heights, so this uses the average slot extent of
  /// the loaded range. It only runs for Rows that are not built, and the exact
  /// position is corrected by [_revealRow] once the Row exists.
  void _scrollTowardsRow(IdType id) {
    final position = _bodyScrollPosition;
    if (position == null || !position.hasContentDimensions) return;

    final index = _displayRows().indexWhere((row) => row.id == id);
    if (index < 0) return;

    final slots = _slots().length;
    if (slots <= 0) return;
    final totalExtent = position.maxScrollExtent + position.viewportDimension;
    final slotExtent = totalExtent / slots;
    if (!slotExtent.isFinite || slotExtent <= 0) return;

    final target = (index * slotExtent).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;
    position.jumpTo(target);
  }

  /// The scroll position of the Row body, resolved through a built Row.
  ///
  /// The table does not own a [ScrollController] on purpose: one would change
  /// how the reorder drag recognises its gesture. A focused Row's context is
  /// always inside the body while keyboard navigation is in progress.
  ScrollPosition? get _bodyScrollPosition {
    final id = _rowFocus.focusedId;
    if (id == null) return null;
    final context = _rowFocus.nodeFor(id).context;
    if (context == null) return null;
    return Scrollable.maybeOf(context)?.position;
  }

  /// Scrolls [rowContext] into view, keeping already visible Rows still.
  void _revealRow(BuildContext rowContext, {required bool forward}) {
    Scrollable.ensureVisible(
      rowContext,
      duration: Duration.zero,
      alignmentPolicy: forward
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  void _updateRetryState() {
    if (_paginator.busy) {
      _retryController.notifyOperationStarted();
    } else if (_hasError) {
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
    if (_refreshError != null && mounted) {
      setState(() => _refreshError = null);
    }
    try {
      await _paginator.refreshList(context: context, reason: LdFetchReason.refresh);
    } catch (error, stackTrace) {
      if (!mounted) return;
      final exception = error is LdException ? error : LdException(exception: error, stackTrace: stackTrace);
      setState(() => _refreshError = exception);
      _retryController.handleError(canRetry: true);
      return;
    }
    if (!mounted) return;
    _updateRetryState();
  }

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
    setState(() => _contentWidths[columnName] = width);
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
    setState(() {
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

    setState(() {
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

  /// Builds the trailing action widgets of every loaded Row, keyed by row id.
  ///
  /// Built once per build so the header, the Rows and the measurement pass all
  /// agree on whether a Row has actions and how wide they are.
  Map<IdType, List<Widget>> _buildRowActions(BuildContext context, List<T> rows) {
    final builder = widget.rowActions;
    if (builder == null) return <IdType, List<Widget>>{};
    return <IdType, List<Widget>>{for (final row in rows) row.id: builder(context, row)};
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

  /// Compact footer for [LdDataTablePaginationMode.paged].
  Widget _buildPaginationFooter(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final total = _paginator.totalItems;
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
      // The footer has to survive narrow panes and large text scales, so the
      // range and the controls flow onto separate lines instead of forcing one
      // wide Row that could overflow.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: theme.paddingSize(size: LdSize.m),
        runSpacing: theme.paddingSize(size: LdSize.xs),
        children: [
          LdText.ls(localizations.paginationRange(start, end, total), key: const ValueKey('ld-data-table-range')),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pageSizeOptions != null && pageSizeOptions.isNotEmpty && widget.onPageSizeChanged != null) ...[
                SizedBox(
                  width: 96,
                  child: LdSelect<int>(
                    key: const ValueKey('ld-data-table-page-size'),
                    size: LdSize.s,
                    value: _pageSize,
                    items: [
                      for (final size in _pageSizeChoices(pageSizeOptions))
                        LdSelectItem<int>(value: size, child: LdText.ps('$size')),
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
        ],
      ),
    );
  }

  /// Declared page sizes, always including the paginator's current page size.
  List<int> _pageSizeChoices(List<int> options) {
    final choices = {
      for (final size in options)
        if (size > 0) size,
      _pageSize,
    }.toList()..sort();
    return choices;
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
