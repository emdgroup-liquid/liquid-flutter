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
/// **Pagination** is always [LdDataTablePaginationMode.scroll]. Monkey's URL
/// contract tracks viewing, selection, filters and sort, not a page number, so
/// the adapter never renders paged navigation and never writes a page to the
/// URL.
///
/// The pure [LdDataTable] never imports Monkey; this adapter is the only
/// bridge. Full list parity (context menus, per-item shortcuts, the forward
/// affordance and drag reordering) is layered on top in follow-up work; the
/// [rowActions], [rowContextMenuBuilder] and [reorderable] parameters are the
/// seams for it.
class LdMonkeyDataTable<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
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

  /// Optional override for the empty state.
  final LdDataTableEmptyBuilder? emptyBuilder;

  /// Optional override for the loading state.
  final LdDataTableLoadingBuilder<T>? loadingBuilder;

  /// Optional override for the error state.
  final LdDataTableErrorBuilder? errorBuilder;

  /// Seam for list parity: per-row action widgets.
  final LdDataTableRowActions<T>? rowActions;

  /// Seam for list parity: wraps a row so a context menu can be attached.
  final LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder;

  /// Seam for list parity: drag reordering.
  ///
  /// Off by default. When enabled, reordering additionally requires Monkey's
  /// `canReorder` state (an active sort that supports reorder, a reorderable
  /// model, at most one selected row, visible selection controls and browse
  /// mode), exactly like the master page's list.
  final bool reorderable;

  const LdMonkeyDataTable({
    super.key,
    required this.columns,
    this.repository,
    this.allowMultipleSelection = true,
    this.density = LdTableDensity.normal,
    this.layout = LdDataTableLayout.auto,
    this.minTableWidth,
    this.showSeparators = true,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.rowActions,
    this.rowContextMenuBuilder,
    this.reorderable = false,
  });

  /// Name of the synthesized option that represents "no active Monkey sort".
  static const String unsortedSortName = '';

  /// The name a [LdDataTableColumn] reports on [LdSortOption.name].
  String _sortName(LdDataTableColumn<T> column) => column.sortKey ?? column.name;

  /// The sortable column matching [name], by sort key first, then by name.
  LdDataTableColumn<T>? _columnForName(List<LdDataTableColumn<T>> columns, String name) {
    for (final column in columns) {
      if (column.isSortable && _sortName(column) == name) return column;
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
  LdSortOption<T, IdType> _tableSort(
    LdMonkeySortAndFilterState<T, IdType> sortState,
  ) {
    final active = sortState.activeSortOptions.isEmpty ? null : sortState.activeSortOptions.first;
    if (active == null) return _unsortedSort();

    final column = _columnForName(columns, active.name);
    if (column == null) return _unsortedSort();

    return LdSortOption<T, IdType>(
      name: _sortName(column),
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
    final column = _columnForName(columns, reported.name);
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
      if (a[index].name != b[index].name) return false;
      if (a[index].isOn != b[index].isOn) return false;
      if (a[index].direction != b[index].direction) return false;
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

  /// Reports a selection change to Monkey, mirroring the master page.
  Future<void> _onSelectionChanged(BuildContext context, Set<IdType> selected) async {
    // Let the control's tap (and the table's own rebuild) finish before the
    // router controller replaces the providers read below.
    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;

    final selection = LdMonkeySelection.of<T, IdType>(context);
    final interactionMode = context.read<LdMonkeyInteractionMode?>() ?? LdMonkeyInteractionMode.browse;

    if (interactionMode == LdMonkeyInteractionMode.pick || selected.length > 1 || selection.showSelectionControls) {
      LdMonkeySelection.updateSelection<T, IdType>(context, selected);
      if (selected.isNotEmpty) {
        LdMonkeySelection.updateShowSelectionControls<T, IdType>(context, true);
      }
    } else {
      LdMonkeySelection.updateViewing<T, IdType>(context, selected);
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

  @override
  Widget build(BuildContext context) {
    final repository = this.repository ?? LdListController.of<T, IdType>(context);
    final selection = LdMonkeySelection.of<T, IdType>(context, listen: true);
    final sortState = LdMonkeySortAndFilterState.of<T, IdType>(context, listen: true);
    final interactionMode = context.read<LdMonkeyInteractionMode?>() ?? LdMonkeyInteractionMode.browse;

    // Same gating as the master page's default list. Reordering stays off until
    // the caller opts in through [reorderable]; the list parity work turns it on.
    final canReorder = reorderable &&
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
        columns: columns,
        density: density,
        layout: layout,
        minTableWidth: minTableWidth,
        showSeparators: showSeparators,
        emptyBuilder: emptyBuilder,
        loadingBuilder: loadingBuilder,
        errorBuilder: errorBuilder,
        rowActions: rowActions,
        rowContextMenuBuilder: rowContextMenuBuilder,
        // Page number is not part of the Monkey URL contract, so paging is
        // always continuous scrolling.
        pagination: LdDataTablePaginationMode.scroll,
        selectionMode: allowMultipleSelection ? LdDataTableSelectionMode.multi : LdDataTableSelectionMode.single,
        // Controlled by Monkey only while the selection controls are visible;
        // the table keeps its own state while browsing.
        selectedIds: selection.showSelectionControls ? selection.selection : null,
        showSelectionControls: selection.showSelectionControls,
        onSelectionChange: (selected) => _onSelectionChanged(context, selected),
        sort: _tableSort(sortState),
        onSortChange: (reported) => _onSortChanged(context, reported),
        onRowPressed: _onRowPressed,
        reorderable: canReorder,
        onReorder: canReorder
            ? (row, fromIndex, toIndex) => repository.reorder(
                  context,
                  id: row.id,
                  fromIndex: fromIndex,
                  toIndex: toIndex,
                  activeSortOption: sortState.activeSortOptions.first,
                )
            : null,
      ),
    );
  }
}
