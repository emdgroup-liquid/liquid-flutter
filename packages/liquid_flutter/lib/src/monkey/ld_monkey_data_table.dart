import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

/// Renders an [LdDataTable] for a Monkey master pane.
///
/// Pass it through [LdMonkeyMasterPage.buildList]:
///
/// ```dart
/// LdMonkeyMasterPage<Task, int>(
///   buildList: (context, repository) => LdMonkeyDataTable<Task, int>(
///     columns: taskColumns,
///   ),
/// )
/// ```
///
/// The adapter binds the route's [LdListController] (or the injected
/// [repository]), Monkey [LdMonkeySelection] and Monkey
/// [LdMonkeySortAndFilterState], so selection and sorting stay in the URL and
/// survive navigation, remounts and reloads.
///
/// **Selection** is synchronized in both directions:
/// * The table's `selectedIds` is controlled by Monkey while
///   [LdMonkeySelection.showSelectionControls] is on.
/// * Row controls, shift ranges and select-all flow through the table's
///   `onSelectionChange` into [LdMonkeySelection.updateSelection]. A non-empty
///   result also turns the selection controls on.
/// * A row body tap mirrors the master page's immediate-view-selection rule:
///   in [LdMonkeyInteractionMode.pick] — or while selection controls are shown
///   — the tap selects the row; otherwise it updates
///   [LdMonkeySelection.updateViewing].
///
/// **Sorting** is controlled by Monkey. The active [LdSortOption] is mapped to
/// the matching [LdDataTableColumn] by its sort key (or column name) and passed
/// as the table's controlled sort. A sort change is mapped back to the declared
/// option by name and published with
/// [LdMonkeySortAndFilterState.updateSortOptions], copying `isOn` and
/// `direction` onto the declared option so `supportsReorder` and
/// `affectedByUpdate` metadata survive. When Monkey has no active sort the
/// adapter still passes a controlled, explicitly unsorted option
/// (`isOn: false`), which keeps the table's own sort state from lingering after
/// a remount. A sort change for a column that has no declared option is
/// ignored, because there is nothing to persist in the URL.
///
/// **Context menus and per-item shortcuts** match the default list. Every row
/// is wrapped in [LdMonkeySingleShortcuts] (which the
/// [LdMonkeyMasterPage.buildList] bypass would otherwise drop) and in
/// [LdMonkeyContextMenu], so right-click and long-press open the same
/// context actions with the row's selection scope. A caller-provided
/// [rowContextMenuBuilder] is applied *inside* those wrappers: the Monkey
/// context menu remains the menu trigger while the caller's wrapper decorates
/// the row content. Multi-item shortcuts and the shell's refresh, search and
/// select-all shortcuts wrap the master page and therefore apply to the table
/// too.
///
/// **The forward affordance** ([LdListDefaultTrailingForward]) is appended to
/// every row's trailing actions whenever the effective layout is
/// [LdMonkeyEffectiveLayoutMode.master] or [LdMonkeyEffectiveLayoutMode.detail],
/// matching the shell's default-list behaviour. It is omitted in side-by-side
/// layout, where the detail panel is already visible next to the row.
/// Caller-provided [rowActions] are kept and render before it.
///
/// **Reordering** is on by default and additionally requires Monkey's
/// `canReorder` state — an active sort that supports reorder, a reorderable
/// model, at most one selected row, visible selection controls and browse mode
/// — exactly like the master page's list. The table reports global paginator
/// indices, which are forwarded unchanged to [LdListController.reorder] with
/// the active sort option.
///
/// **Pagination** is always [LdDataTablePaginationMode.scroll]. Monkey's URL
/// contract tracks viewing, selection, filters and sort, not a page number, so
/// the adapter never renders paged navigation and never writes a page to the
/// URL.
///
/// The pure [LdDataTable] never imports Monkey; this adapter is the only
/// bridge.
class LdMonkeyDataTable<T extends Identifiable<IdType>, IdType> extends StatefulWidget {
  /// The column declarations rendered by the table.
  final List<LdDataTableColumn<T>> columns;

  /// Optional list controller to drive the table.
  ///
  /// Read from [LdListController.of] when omitted, which is what the
  /// [LdMonkeyMasterPage.buildList] slot needs.
  final LdListController<T, IdType>? repository;

  /// Whether more than one row can be selected at once.
  ///
  /// Mirrors [LdMonkeyMasterPage.allowMultipleSelection].
  final bool allowMultipleSelection;

  /// Spacing density of the header and rows.
  final LdTableDensity density;

  /// Layout override for the table (table or Compact Rows).
  final LdDataTableLayout layout;

  /// Minimum pane width at which the table is still rendered on desktop.
  final double? minTableWidth;

  /// Whether a separator is drawn between rows.
  final bool showSeparators;

  /// Whether odd rows get a subtle alternating background.
  ///
  /// Forwards [LdDataTable.striped]. Defaults to `false`.
  final bool striped;

  /// Optional override for the empty state.
  final LdDataTableEmptyBuilder? emptyBuilder;

  /// Optional override for the loading state.
  final LdDataTableLoadingBuilder<T>? loadingBuilder;

  /// Optional override for the error state.
  final LdDataTableErrorBuilder? errorBuilder;

  /// Caller-provided trailing row actions.
  ///
  /// They render before the Monkey forward affordance and are kept as-is.
  final LdDataTableRowActions<T>? rowActions;

  /// Caller-provided wrapper for a row's content.
  ///
  /// Applied inside the Monkey context menu wrapper, so the Monkey context menu
  /// keeps the right-click / long-press trigger while this wrapper decorates
  /// the row content.
  final LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder;

  /// Whether drag reordering is offered when Monkey allows it.
  ///
  /// Defaults to `true` for list parity. Reordering additionally requires
  /// Monkey's `canReorder` state (an active sort that supports reorder, a
  /// reorderable model, at most one selected row, visible selection controls
  /// and browse mode), exactly like the master page's list.
  final bool reorderable;

  /// Optional cache key forwarded to [LdDataTable.widthCacheKey].
  ///
  /// Bump it when a Cell's rendered text depends on something neither the
  /// Column nor the Row identity captures, for example a locale-aware formatter
  /// the table cannot observe.
  final Object? widthCacheKey;

  const LdMonkeyDataTable({
    super.key,
    required this.columns,
    this.repository,
    this.allowMultipleSelection = true,
    this.density = LdTableDensity.normal,
    this.layout = LdDataTableLayout.auto,
    this.minTableWidth,
    this.showSeparators = true,
    this.striped = false,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.rowActions,
    this.rowContextMenuBuilder,
    this.reorderable = true,
    this.widthCacheKey,
  });

  @override
  State<LdMonkeyDataTable<T, IdType>> createState() => _LdMonkeyDataTableState<T, IdType>();
}

class _LdMonkeyDataTableState<T extends Identifiable<IdType>, IdType> extends State<LdMonkeyDataTable<T, IdType>> {
  /// Name of the synthesized option that represents "no active Monkey sort".
  ///
  /// Contains a NUL prefix so it cannot collide with a real column name.
  static const String unsortedSortName = '\u0000__ld_monkey_unsorted__';

  /// The table invalidates its measured widths when the action builder
  /// identity changes, so keep one stable tear-off instead of a fresh closure
  /// per build. A new identity would re-measure every Column and flash the
  /// fallback widths for a frame on every selection or sort change.
  late final LdDataTableRowActions<T> _rowActions = _buildRowActions;

  /// The sortable column matching [name], by sort key first, then by name.
  LdDataTableColumn<T>? _columnForName(List<LdDataTableColumn<T>> columns, String name) {
    for (final column in columns) {
      if (column.isSortable && column.sortName == name) return column;
    }
    for (final column in columns) {
      if (column.isSortable && column.name == name) return column;
    }
    return null;
  }

  /// A controlled option that tells the table "explicitly unsorted".
  LdSortOption<T, IdType> _unsortedSort() {
    return LdSortOption<T, IdType>(
      name: unsortedSortName,
      label: (context) => '',
      icon: (context) => const SizedBox.shrink(),
      isOn: false,
    );
  }

  /// Maps the active Monkey sort onto the table's controlled sort option.
  ///
  /// The option is re-stamped with the column's sort-key name so the table can
  /// match it even when the declared option uses the column name instead.
  LdSortOption<T, IdType> _tableSort(LdMonkeySortAndFilterState<T, IdType> sortState) {
    final active = sortState.activeSortOptions.isEmpty ? null : sortState.activeSortOptions.first;
    if (active == null) return _unsortedSort();

    final column = _columnForName(widget.columns, active.name);
    if (column == null) return _unsortedSort();

    return LdSortOption<T, IdType>(
      name: column.sortName,
      label: active.label,
      icon: active.icon,
      isOn: active.isOn,
      direction: active.direction,
      supportsReorder: active.supportsReorder,
      affectedByUpdate: active.affectedByUpdate,
    );
  }

  /// The declared option the table's synthesized [reported] option maps to.
  LdSortOption<T, IdType>? _declaredOptionFor(
    LdSortOption<T, IdType> reported,
    List<LdSortOption<T, IdType>> declared,
  ) {
    for (final option in declared) {
      if (option.name == reported.name) return option;
    }

    // The table reports the column's sort key (or its name). A declared option
    // may use the column's name instead, so fall back through the columns.
    final column = _columnForName(widget.columns, reported.name);
    if (column == null) return null;
    for (final option in declared) {
      if (option.name == column.name) return option;
    }
    return null;
  }

  /// Whether [a] and [b] describe the same on/direction state.
  bool _sameSortState(List<LdSortOption<T, IdType>> a, List<LdSortOption<T, IdType>> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!a[index].hasSameState(b[index])) return false;
    }
    return true;
  }

  /// Publishes the table's sort change as the declared Monkey sort option.
  void _onSortChanged(BuildContext context, LdSortOption<T, IdType> reported) {
    final sortState = LdMonkeySortAndFilterState.of<T, IdType>(context, listen: false);
    final declared = _declaredOptionFor(reported, sortState.sortOptions);
    if (declared == null) return;

    final next = <LdSortOption<T, IdType>>[
      for (final option in sortState.sortOptions)
        if (identical(option, declared) || option.name == declared.name)
          option.copyWith(isOn: reported.isOn, direction: reported.direction)
        else
          option.copyWith(isOn: false),
    ];

    if (_sameSortState(sortState.sortOptions, next)) return;
    LdMonkeySortAndFilterState.updateSortOptions<T, IdType>(context, next);
  }

  /// The latest selection waiting to be forwarded to Monkey.
  Set<IdType>? _pendingSelection;

  /// Whether [_flushSelection] is already scheduled.
  bool _selectionFlushScheduled = false;

  /// Reports a selection change to Monkey, mirroring the master page.
  ///
  /// Changes are coalesced until after the control's tap finishes, and only
  /// the latest selection is applied, so rapid consecutive events cannot
  /// overwrite each other with stale snapshots.
  void _onSelectionChanged(BuildContext context, Set<IdType> selected) {
    _pendingSelection = selected;
    if (_selectionFlushScheduled) return;
    _selectionFlushScheduled = true;
    unawaited(_flushSelection(context));
  }

  Future<void> _flushSelection(BuildContext context) async {
    // Let the control's tap (and the table's own rebuild) finish before the
    // router controller replaces the providers read below.
    await Future<void>.delayed(Duration.zero);
    _selectionFlushScheduled = false;
    final selected = _pendingSelection;
    _pendingSelection = null;
    if (selected == null || !context.mounted) return;

    try {
      final selection = LdMonkeySelection.of<T, IdType>(context);
      final interactionMode = context.read<LdMonkeyInteractionMode?>() ?? LdMonkeyInteractionMode.browse;

      if (interactionMode == LdMonkeyInteractionMode.pick || selected.length > 1 || selection.showSelectionControls) {
        LdMonkeySelection.updateSelection<T, IdType>(context, selected);
        if (selected.isNotEmpty && context.mounted) {
          LdMonkeySelection.updateShowSelectionControls<T, IdType>(context, true);
        }
      } else {
        LdMonkeySelection.updateViewing<T, IdType>(context, selected);
      }
    } catch (error) {
      if (!context.mounted) return;
      LdNotificationsController.maybeOf(context)
          ?.error(LiquidLocalizations.of(context).failed, subMessage: error.toString());
    }
  }

  /// Applies the master page's immediate-view-selection rule to a row tap.
  void _onRowPressed(BuildContext context, T row) {
    final selection = LdMonkeySelection.of<T, IdType>(context);
    final interactionMode = context.read<LdMonkeyInteractionMode?>() ?? LdMonkeyInteractionMode.browse;

    if (interactionMode == LdMonkeyInteractionMode.pick || selection.showSelectionControls) {
      LdMonkeySelection.updateSelection<T, IdType>(context, {row.id});
      LdMonkeySelection.updateShowSelectionControls<T, IdType>(context, true);
    } else {
      LdMonkeySelection.updateViewing<T, IdType>(context, {row.id});
    }
  }

  /// Whether the current layout shows the forward affordance next to a row.
  bool _showsForward(BuildContext context) {
    final layoutMode = context.read<LdMonkeyEffectiveLayoutMode?>() ?? LdMonkeyEffectiveLayoutMode.master;
    return layoutMode != LdMonkeyEffectiveLayoutMode.sideBySide;
  }

  /// Composes the caller's actions with the Monkey forward affordance.
  ///
  /// Reads the effective layout per row so the stable [_rowActions] tear-off
  /// still reacts to a layout change: the shell rebuilds this adapter when the
  /// layout mode changes, which rebuilds the table and calls this builder again.
  List<Widget> _buildRowActions(BuildContext context, T row) {
    final callerActions = widget.rowActions?.call(context, row) ?? const <Widget>[];
    if (!_showsForward(context)) return callerActions;
    return <Widget>[...callerActions, const LdListDefaultTrailingForward()];
  }

  /// Wraps a row the way the default Monkey list wraps each item.
  ///
  /// The caller's [LdMonkeyDataTable.rowContextMenuBuilder] stays inside the
  /// Monkey context menu, so the Monkey menu keeps the right-click trigger.
  Widget _wrapRow(BuildContext context, T row, Widget child, LdMonkeyActions<T, IdType> actions) {
    final content = widget.rowContextMenuBuilder?.call(context, row, child) ?? child;

    return LdMonkeySingleShortcuts<T, IdType>(
      item: row.id,
      actions: actions,
      child: LdMonkeyContextMenu<T, IdType>(
        item: LdPaginatorItem<T>(value: row, state: LdPaginatorItemState.loaded),
        child: content,
      ),
    );
  }

  /// Persists a reorder and rolls back the optimistic order when it fails.
  Future<void> _persistReorder(
    BuildContext context,
    LdListController<T, IdType> repository,
    T row,
    int fromIndex,
    int toIndex,
    LdSortOption<T, IdType> activeSort,
  ) async {
    try {
      await repository.reorder(
        context,
        id: row.id,
        fromIndex: fromIndex,
        toIndex: toIndex,
        activeSortOption: activeSort,
      );
    } catch (error) {
      // The controller already moved the item optimistically. Undo that so
      // the UI does not claim an order the server rejected.
      repository.reorderIndices(toIndex, fromIndex);
      if (!context.mounted) return;
      LdNotificationsController.maybeOf(context)
          ?.error(LiquidLocalizations.of(context).failed, subMessage: error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository ?? LdListController.of<T, IdType>(context);
    final selection = LdMonkeySelection.of<T, IdType>(context, listen: true);
    final sortState = LdMonkeySortAndFilterState.of<T, IdType>(context, listen: true);
    final actions = context.watch<LdMonkeyActions<T, IdType>>();
    final interactionMode = context.read<LdMonkeyInteractionMode?>() ?? LdMonkeyInteractionMode.browse;

    // Watch the effective layout so the forward affordance follows the shell.
    context.watch<LdMonkeyEffectiveLayoutMode?>();

    // Same gating as the master page's default list.
    final activeSortOption = sortState.activeSortOptions.isEmpty ? null : sortState.activeSortOptions.first;
    final canReorder =
        widget.reorderable &&
        activeSortOption != null &&
        sortState.canReorder &&
        repository.model.supportsReorder &&
        selection.selection.length <= 1 &&
        selection.showSelectionControls &&
        interactionMode != LdMonkeyInteractionMode.pick;

    // Monkey app bars overlay the body and publish their height through
    // MediaQuery padding, exactly like the default list's SliverSafeArea
    // consumes it. Without this the pinned header and the select-all control
    // would sit underneath the bars and be unreachable.
    return Padding(
      padding: MediaQuery.paddingOf(context),
      child: LdDataTable<T, IdType>(
        paginator: repository,
        columns: widget.columns,
        density: widget.density,
        layout: widget.layout,
        minTableWidth: widget.minTableWidth,
        widthCacheKey: widget.widthCacheKey,
        showSeparators: widget.showSeparators,
        striped: widget.striped,
        emptyBuilder: widget.emptyBuilder,
        loadingBuilder: widget.loadingBuilder,
        errorBuilder: widget.errorBuilder,
        rowActions: _rowActions,
        rowContextMenuBuilder: (context, row, child) => _wrapRow(context, row, child, actions),
        // Page number is not part of the Monkey URL contract, so paging is
        // always continuous scrolling.
        pagination: LdDataTablePaginationMode.scroll,
        selectionMode: widget.allowMultipleSelection ? LdDataTableSelectionMode.multi : LdDataTableSelectionMode.single,
        // Controlled by Monkey only while the selection controls are visible;
        // the table keeps its own state while browsing.
        selectedIds: selection.showSelectionControls ? selection.selection : null,
        showSelectionControls: selection.showSelectionControls,
        onSelectionChange: (selected) => _onSelectionChanged(context, selected),
        sort: _tableSort(sortState),
        onSortChange: (reported) => _onSortChanged(context, reported),
        // The table calls this with the Row's own context. The row sits inside
        // the Monkey context menu, which overrides the selection to the item
        // scope, so bind the decision to the adapter's context instead.
        onRowPressed: (rowContext, row) => _onRowPressed(context, row),
        reorderable: canReorder,
        onReorder: canReorder
            ? (row, fromIndex, toIndex) =>
                  unawaited(_persistReorder(context, repository, row, fromIndex, toIndex, activeSortOption))
            : null,
      ),
    );
  }
}
