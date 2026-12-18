part of 'ld_data_table.dart';

/// Roving row focus, keyboard navigation, and focus recovery.
extension _LdDataTableFocusMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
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
}
