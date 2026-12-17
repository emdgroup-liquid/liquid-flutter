part of 'ld_data_table.dart';

/// Drag-to-reorder gestures, drop indicators, and edge auto-scrolling.
extension _LdDataTableReorderMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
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

    _mutate(() {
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
      _mutate(() => _reorderDropIndex = next);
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
      _mutate(() => _reorderDropIndex = next);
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
    _mutate(() {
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
}
