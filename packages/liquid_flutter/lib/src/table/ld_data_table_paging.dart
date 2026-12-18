part of 'ld_data_table.dart';

/// Paged and scroll pagination, slot derivation, and pagination footer.
extension _LdDataTablePagingMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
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
    _mutate(() => _pageIndex = clamped);
    _scrollTrigger.reset();
  }

  /// Resets to the first page and reports the requested page size.
  void _onPageSizeChanged(int size) {
    if (size <= 0) return;
    if (_pageIndex != 0) {
      _mutate(() => _pageIndex = 0);
    }
    _scrollTrigger.reset();
    widget.onPageSizeChanged?.call(size);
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
      _mutate(() => _refreshError = null);
    }
    try {
      await _paginator.refreshList(context: context, reason: LdFetchReason.refresh);
    } catch (error, stackTrace) {
      if (!mounted) return;
      final exception = error is LdException ? error : LdException(exception: error, stackTrace: stackTrace);
      _mutate(() => _refreshError = exception);
      _retryController.handleError(canRetry: true);
      return;
    }
    if (!mounted) return;
    _updateRetryState();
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
}
