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
