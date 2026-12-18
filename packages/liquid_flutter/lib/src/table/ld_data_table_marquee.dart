part of 'ld_data_table.dart';

/// Shift-drag marquee selection across table rows.
extension _LdDataTableMarqueeMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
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
    _mutate(() => _marqueeRect = null);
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

    _mutate(() {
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
}
