part of 'ld_data_table.dart';

/// Sorting helpers for [LdDataTable].
extension _LdDataTableSortMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
  LdSortOption<T, IdType>? get _effectiveSort => widget.sort ?? _internalSort;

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
      _mutate(() => _internalSort = next);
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
}
