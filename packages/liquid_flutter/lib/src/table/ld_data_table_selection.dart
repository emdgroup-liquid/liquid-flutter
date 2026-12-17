part of 'ld_data_table.dart';

/// Row selection, select-all, and row activation handling.
extension _LdDataTableSelectionMethods<T extends Identifiable<IdType>, IdType> on _LdDataTableState<T, IdType> {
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
      _mutate(() => _internalSelection = next);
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
}
