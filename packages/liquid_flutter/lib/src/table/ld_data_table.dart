import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/semantics.dart' show Assertiveness, SemanticsService;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/loading_animation.dart';
import 'package:liquid_flutter/src/list/paginator_scroll_trigger.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// Width given to a Column that has not been measured yet.
///
/// Column widths are content-driven and measured after the first frame. Until a
/// Column's content is known it shares the viewport equally, with this value as
/// a floor, so the very first frame already looks like a table.
const double _minimumUnmeasuredColumnWidth = 96;

/// Trims the line-height leading above the first ascent and below the last
/// descent of table text.
///
/// Without it a multi-line-height paragraph carries extra leading at the top
/// that makes glyphs sit low inside a vertically centred Row or header. This is
/// the same height behaviour [LdText] applies, so table text matches body copy.
const TextHeightBehavior _tableTextHeightBehavior = TextHeightBehavior(
  applyHeightToFirstAscent: false,
  applyHeightToLastDescent: false,
);

/// The layout an `LdDataTable` uses to render its rows.
///
/// [auto] follows the theme's platform and honours
/// [LdDataTable.minTableWidth]. [table] and [cards] force one form regardless
/// of platform or pane width, for previews, tests and special screens.
enum LdDataTableLayout {
  /// Compact Rows on mobile platforms, a table elsewhere, and Compact Rows on
  /// desktop panes narrower than [LdDataTable.minTableWidth].
  auto,

  /// Always render the table.
  table,

  /// Always render Compact Rows.
  cards,
}

/// How many Rows an `LdDataTable` can have selected at once.
enum LdDataTableSelectionMode {
  /// Any number of Rows. Each Row renders a checkbox, and the header (or the
  /// top of the Compact Rows) renders a control that selects or deselects all
  /// currently loaded Rows.
  multi,

  /// At most one Row. Each Row renders a radio control and selecting a Row
  /// replaces the previous selection. There is no select-all control because
  /// it would contradict single-select.
  single,
}

/// How an `LdDataTable` moves through a paginated data source.
enum LdDataTablePaginationMode {
  /// Rows load continuously as the user scrolls towards the end. The default.
  ///
  /// The table renders a skeleton for every slot up to
  /// [LdPaginator.totalItems] that has not been loaded yet and asks the
  /// paginator for the page behind it, reusing the same gap-fill trigger as
  /// [LdList]. Unloaded slots keep the table's height stable and an end loader
  /// appears while a further page is on its way.
  scroll,

  /// Only the current page is visible. A compact footer offers previous and
  /// next navigation, the visible range and an optional page-size choice.
  ///
  /// The page size follows [LdPaginator.pageSize]. Provide [pageSizeOptions]
  /// together with [onPageSizeChanged] to let the user change it; the callback
  /// receives the requested size and is expected to rebuild the paginator with
  /// that size. The table resets to the first page when the size changes.
  paged,
}

/// Builds the empty state of an `LdDataTable`.
typedef LdDataTableEmptyBuilder = Widget Function(
  BuildContext context,
  Future<void> Function() onRefresh,
);

/// Builds the loading state of an `LdDataTable`.
typedef LdDataTableLoadingBuilder<T> = Widget Function(
  BuildContext context,
  List<LdDataTableColumn<T>> columns,
);

/// Builds the error state of an `LdDataTable`.
typedef LdDataTableErrorBuilder = Widget Function(
  BuildContext context,
  Object error,
  VoidCallback onRetry,
);

/// Called when the body of a row is activated (tapped, Enter or Space).
typedef LdDataTableRowPressed<T> = void Function(BuildContext context, T row);

/// Builds the trailing action widgets of a Row.
///
/// The returned widgets render inside the reserved actions Column. Actions
/// must be intrinsically sized interactive widgets (icon buttons, menu
/// triggers): the table measures them at unbounded width and never wraps them.
typedef LdDataTableRowActions<T> = List<Widget> Function(
  BuildContext context,
  T row,
);

/// Wraps the content of a Row so callers can attach a context menu.
///
/// [child] is the tappable Row content. Returning it unchanged is a no-op;
/// returning a wrapper (for example `LdMonkeyContextMenu(item: ..., child:
/// child)` in the Monkey adapter) lets the wrapper observe right-click and
/// long-press gestures without the table depending on that library.
typedef LdDataTableRowContextMenuBuilder<T> = Widget Function(
  BuildContext context,
  T row,
  Widget child,
);

/// A themed table that renders rows of [Identifiable] items from declarative
/// [LdDataTableColumn] declarations.
///
/// On mobile platforms rows render as **Compact Rows** instead of a table: one
/// card per row, where the first non-hidden Column provides the title and every
/// remaining non-hidden Column renders a label/value line. [layout] forces one
/// form, and [minTableWidth] degrades a narrow desktop pane to Compact Rows.
///
/// The primary constructor consumes an [LdPaginator], so both paginated data
/// sources and an existing `LdListController` can drive the table. Use
/// [LdDataTable.fromList] for an in-memory list.
///
/// Sortable Columns ([LdDataTableColumn.isSortable]) cycle through ascending,
/// descending and unsorted when their header is activated, and only one Column
/// is active at a time. Sorting is callback-first: when [onSortChange] is
/// provided the table reports the new sort and leaves the loaded rows alone, so
/// a server or route can own ordering. Without a callback, loaded rows are
/// sorted locally with the Column's comparator. Pass [sort] to control the
/// active sort externally; leave it `null` to let the table keep its own state.
///
/// The header is rendered above the body in every state (rows, empty, loading,
/// error). Header and body share one horizontal scroll context and the header
/// stays pinned while the body scrolls vertically.
///
/// Selection is opt-in through [onSelectionChange]: when it is provided every
/// Row renders a leading selection control (a checkbox in
/// [LdDataTableSelectionMode.multi], a radio in
/// [LdDataTableSelectionMode.single]) and a leading selection column is added
/// to the header and the body, including Compact Rows. The whole leading cell —
/// the full Row height and its horizontal padding, not only the small control —
/// toggles that Row, and the matching header cell toggles select-all. The header
/// control selects or deselects all *loaded* Rows, and selected Rows are tinted
/// so the selection is visible next to the checked control.
///
/// The Row body keeps [onRowPressed] as its primary action, and adds the
/// selection shortcuts users expect: Shift+click extends the range from the
/// selection anchor, Cmd/Ctrl+click toggles that one Row, and with no
/// [onRowPressed] a plain body click toggles the Row instead. In
/// [LdDataTableSelectionMode.multi] on desktop, holding Shift and dragging over
/// the loaded Rows draws a rectangular marquee that adds every intersecting Row
/// to the selection it started with. Single-select never marquees and always
/// replaces the selection.
///
/// Selection is controlled by [selectedIds] when it is non-null, otherwise the
/// table keeps its own selection. Changes are reported as a `Set<IdType>` of
/// row ids. Selected ids are never pruned when a Row is no longer loaded, so
/// changing page or refreshing cannot silently drop a selection.
///
/// Pagination defaults to [LdDataTablePaginationMode.scroll], which renders a
/// skeleton for every unloaded slot up to [LdPaginator.totalItems] and asks the
/// paginator for the page behind it as the slot becomes visible. Set
/// [pagination] to [LdDataTablePaginationMode.paged] to show one page at a time
/// with previous/next navigation, the visible range and an optional page-size
/// choice. Sorting, filtering (through a paginator refresh) or changing the
/// page size returns paging to the first page; selected ids are kept.
///
/// Per-Row actions are declared with [rowActions] and render in a trailing
/// Column that is reserved in the header and in every Row. Actions that do not
/// fit the Column (see [actionsColumnWidth]) collapse into an ellipsis menu
/// without changing the Row height, and tapping an action never runs
/// [onRowPressed]. [rowContextMenuBuilder] wraps every Row so callers can attach
/// a context menu. Both work in the table layout and in Compact Rows.
///
/// Reordering is opt-in through [reorderable] and [onReorder] together with a
/// controlled [sort] that is on and declares [LdSortOption.supportsReorder].
/// When enabled, a leading grip Column is injected into the header and every
/// Row (and every Compact Row), and dragging a Row by its grip reports the Row
/// together with the global paginator indices it moved between. Dragging only
/// starts on the grip, so it never fights a Row tap or horizontal scrolling, and
/// only loaded Rows participate: the drop indicator and edge auto-scroll are
/// clamped to the loaded Rows the user can see.
///
/// Column widths are content-driven: each Column is as wide as the widest of its
/// header label and all loaded Cells, clamped to [LdDataTableColumn.maxWidth].
/// When the Columns are narrower than the pane a trailing filler absorbs the
/// remaining space, so real Columns keep their honest content width. When they
/// are wider, the table scrolls horizontally.
///
/// Rows support **roving keyboard focus** in both the table and the Compact Row
/// layout. Exactly one Row holds focus at a time: Tab moves focus into the
/// table, the arrow keys move it to the previous or next loaded Row, Home and
/// End jump to the first or last loaded Row, and Enter or Space activates the
/// focused Row through [onRowPressed]. Cmd+A (macOS) or Ctrl+A selects every
/// loaded Row when selection is enabled, reusing the header select-all
/// behaviour. The focused Row is highlighted with the theme's focus surface and
/// a primary-coloured focus ring in both light and dark themes, and is scrolled
/// into view when it moves off screen. Focus is remembered by Row id, so it
/// survives selection and page changes; when the focused Row is no longer
/// loaded the nearest loaded Row takes focus instead.
class LdDataTable<T extends Identifiable<IdType>, IdType> extends StatefulWidget {
  /// The paginator that supplies the rows.
  final LdPaginator<T, IdType> paginator;

  /// The column declarations used to build the header and every row.
  final List<LdDataTableColumn<T>> columns;

  /// Externally controlled active sort, or `null` for internal sort state.
  ///
  /// A non-null option controls the header indicator and, when [onSortChange]
  /// is absent, the local row order. An option with [LdSortOption.isOn] `false`
  /// represents a controlled, explicitly unsorted table. Passing `null` lets the
  /// table keep its own sort state, seeded from the previous controlled option
  /// when a parent releases control.
  final LdSortOption<T, IdType>? sort;

  /// Called whenever a sortable header is activated.
  ///
  /// The reported option is synthesized from the Column: its [LdSortOption.name]
  /// is the Column's [LdDataTableColumn.sortKey] when declared, otherwise the
  /// Column's [LdDataTableColumn.name]; its label is the Column's
  /// [LdDataTableColumn.semanticsLabel] and its direction is the new direction.
  /// Returning to the unsorted state reports an option with
  /// [LdSortOption.isOn] `false`.
  ///
  /// When this callback is provided the table never reorders loaded rows itself,
  /// so a server-side sort can drive the data. Without it, loaded rows are
  /// sorted locally with the Column's [LdDataTableColumn.comparator] when one is
  /// declared.
  ///
  /// While a reorder-owned sort is active ([reorderable] with an active
  /// [LdSortOption.supportsReorder] sort), header sort controls are disabled:
  /// the manual order owns the Row order, so change the sort from your own UI
  /// instead.
  final ValueChanged<LdSortOption<T, IdType>>? onSortChange;

  /// Spacing density of the header and rows.
  ///
  /// Reuses [LdTableDensity]; [LdTableDensity.squeezed] is a legacy value.
  final LdTableDensity density;

  /// Called when a row body is activated. The row's [Identifiable.id] is
  /// available on the passed row.
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Builds the trailing action widgets of a Row.
  ///
  /// Actions render inside a trailing Column that is reserved in both the
  /// header and every Row, so the actions of all Rows stay vertically aligned.
  /// The Column is as wide as the widest Row's actions (measured like any
  /// Column) unless [actionsColumnWidth] caps it.
  ///
  /// Actions are interactive widgets, not text. Taps on them are absorbed by
  /// the action and never run [onRowPressed]. When the reserved Column is too
  /// narrow for all actions of a Row, the actions that fit render inline and
  /// the rest collapse into an ellipsis menu that opens on tap. The menu does
  /// not change the Row height.
  ///
  /// Actions are rendered as given, so callers should provide intrinsically
  /// sized widgets (for example icon [LdButton]s) rather than expanding ones.
  /// An action that wants to close the overflow menu can call
  /// `maybePopContextMenu(context)`; the table never closes it automatically
  /// because it cannot know whether an action navigates somewhere else.
  final LdDataTableRowActions<T>? rowActions;

  /// Optional cap on the width available to the actions of a Row.
  ///
  /// In the table layout this is the content width inside the reserved actions
  /// Column, excluding the Column's horizontal padding. Without it the Column
  /// grows to the widest Row's actions. Capping it makes actions overflow into
  /// the menu instead of widening the table.
  ///
  /// Compact Rows bound their inline actions to this width as well (or to 60%
  /// of the card when it is not provided) and move the rest into the menu.
  final double? actionsColumnWidth;

  /// Wraps the content of every Row so callers can attach a context menu.
  ///
  /// The builder runs for the table layout and for Compact Rows and receives
  /// the Row, so an adapter can inject per-item context actions. The table does
  /// not provide a context menu itself and never imports such a library.
  final LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder;

  /// Whether Rows can be reordered by dragging a leading grip.
  ///
  /// Defaults to `false`. Reordering also needs [onReorder] and a controlled
  /// [sort] that is on and declares [LdSortOption.supportsReorder]; without all
  /// three a `reorderable` table renders like a plain table, because there is no
  /// reorder-owned sort to report the new order against.
  ///
  /// While enabled, a leading grip Column is added to the header, to every Row
  /// and to every Compact Row. It participates in width measurement, so the
  /// other Columns stay aligned. A drag starts on the grip only (never on the
  /// Row body), so it cannot fight [onRowPressed], selection controls or
  /// horizontal scrolling. A drop indicator shows where the Row will land and
  /// edge auto-scroll walks the loaded Rows only; a drop always targets a
  /// loaded Row, never an unloaded slot or a position outside the table.
  ///
  /// Dragging happens within the Rows the table currently shows: every loaded
  /// Row in [LdDataTablePaginationMode.scroll], the current page in
  /// [LdDataTablePaginationMode.paged]. Use [onReorder] to persist the move;
  /// the table never reorders its own rows, because the paginator owns the
  /// order.
  ///
  /// Reordering and local sorting are mutually exclusive: while reordering is
  /// enabled the table does not sort loaded Rows itself, even when the active
  /// sort Column declares an [LdDataTableColumn.comparator]. A local sort would
  /// contradict the global indices reported to [onReorder]. Sort through
  /// [onSortChange] (a server- or route-owned order) instead, which is how
  /// manual order is usually reached in the first place.
  final bool reorderable;

  /// Called when a Row was dropped at a new position.
  ///
  /// [row] is the dragged Row. [fromIndex] and [toIndex] are **global**
  /// paginator indices, so a paginated source can persist the move across
  /// pages: the index already includes the page offset (in
  /// [LdDataTablePaginationMode.paged]) and the paginator's position of the Row
  /// (in [LdDataTablePaginationMode.scroll]).
  ///
  /// [toIndex] is the index of the Row the dragged Row takes the place of. Drop
  /// the Row after the last loaded Row and [toIndex] is that last Row's index.
  /// The callback is not invoked when the Row is dropped where it started.
  final void Function(T row, int fromIndex, int toIndex)? onReorder;

  /// How many rows can be selected at once.
  ///
  /// Defaults to [LdDataTableSelectionMode.multi], which renders checkboxes and
  /// a select-all control. [LdDataTableSelectionMode.single] renders radio
  /// controls and replaces the selection instead.
  final LdDataTableSelectionMode selectionMode;

  /// Externally controlled selection, or `null` for internal selection state.
  ///
  /// A non-null set controls which rows render as selected. The table never
  /// mutates a controlled selection: [onSelectionChange] reports the requested
  /// set and the parent decides whether to provide it back. Dropping control
  /// (passing `null` again) seeds the internal selection from the last
  /// controlled set.
  final Set<IdType>? selectedIds;

  /// Called with the new selection whenever a row control, a Row body
  /// shortcut, a shift range, the marquee or the select-all control changes it.
  ///
  /// The reported set contains row [Identifiable.id]s, so callers can act on
  /// them without inspecting widgets. Providing this callback is what enables
  /// selection controls.
  final ValueChanged<Set<IdType>>? onSelectionChange;

  /// Whether the per-row selection controls are rendered.
  ///
  /// Defaults to `true`. Controls are only rendered when [onSelectionChange] is
  /// provided; set this to `false` to hide them (for example while a detail
  /// pane is open) and rebuild later to show them again.
  final bool showSelectionControls;

  /// Optional override for the empty state. The header stays visible.
  final LdDataTableEmptyBuilder? emptyBuilder;

  /// Optional override for the loading state. The header stays visible.
  final LdDataTableLoadingBuilder<T>? loadingBuilder;

  /// Optional override for the error state. The header stays visible.
  final LdDataTableErrorBuilder? errorBuilder;

  /// Retry configuration for the error state.
  final LdRetryConfig? retryConfig;

  /// How the table moves through a paginated data source.
  ///
  /// Defaults to [LdDataTablePaginationMode.scroll], which loads further pages
  /// as the user reaches the end. [LdDataTablePaginationMode.paged] shows one
  /// page at a time with a footer for navigation.
  final LdDataTablePaginationMode pagination;

  /// Page sizes offered in the paged mode footer.
  ///
  /// Only used together with [onPageSizeChanged]. The table itself never
  /// mutates [LdPaginator.pageSize]; the callback lets the caller rebuild or
  /// replace the paginator with the requested size. The table resets to the
  /// first page when the size changes.
  final List<int>? pageSizeOptions;

  /// Called when the user picks a page size from the paged mode footer.
  ///
  /// Rebuild the paginator with the new [LdPaginator.pageSize] in response. The
  /// table already reset its page index to the first page before this callback
  /// runs.
  final ValueChanged<int>? onPageSizeChanged;

  /// Number of skeleton rows rendered while no rows are available.
  final int loadingRowCount;

  /// Whether a separator is drawn between rows.
  final bool showSeparators;

  /// Whether odd Rows get a subtle neutral background, producing alternating
  /// (zebra) stripes.
  ///
  /// Defaults to `false`. The stripe is drawn under the hover, press and
  /// selection colours, so a selected odd Row keeps both the stripe and the
  /// selection tint. It applies to the table layout and to Compact Rows.
  ///
  /// Stripes follow the displayed order and are stable while pages load, so
  /// the pattern does not shift when more Rows arrive.
  final bool striped;

  /// Overrides the layout derived from the theme's platform.
  ///
  /// Defaults to [LdDataTableLayout.auto], which renders Compact Rows on mobile
  /// platforms and a table on desktop.
  final LdDataTableLayout layout;

  /// Minimum pane width at which the table is still rendered on desktop.
  ///
  /// When the available width is narrower than this value the table falls back
  /// to Compact Rows instead of squeezing Columns. Mobile platforms always
  /// render Compact Rows in [LdDataTableLayout.auto], regardless of this value.
  final double? minTableWidth;

  /// Optional cache key for the measured Column widths.
  ///
  /// Widths are cached by [LdDataTableColumn.name] and the identity of the
  /// loaded Rows, so Cells whose text comes from anything else (a locale, a
  /// currency formatter, a feature flag) would keep a stale maximum. Bump this
  /// value whenever such Cell output changes without the Column or Row identity
  /// changing and the table measures every Column again.
  ///
  /// Locale changes are already detected automatically; this key is for output
  /// that the table cannot observe.
  final Object? widthCacheKey;

  const LdDataTable({
    super.key,
    required this.paginator,
    required this.columns,
    this.sort,
    this.onSortChange,
    this.density = LdTableDensity.normal,
    this.onRowPressed,
    this.rowActions,
    this.actionsColumnWidth,
    this.rowContextMenuBuilder,
    this.reorderable = false,
    this.onReorder,
    this.selectionMode = LdDataTableSelectionMode.multi,
    this.selectedIds,
    this.onSelectionChange,
    this.showSelectionControls = true,
    this.emptyBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.retryConfig,
    this.pagination = LdDataTablePaginationMode.scroll,
    this.pageSizeOptions,
    this.onPageSizeChanged,
    this.loadingRowCount = 5,
    this.showSeparators = true,
    this.striped = false,
    this.layout = LdDataTableLayout.auto,
    this.minTableWidth,
    this.widthCacheKey,
  })  : assert(loadingRowCount >= 0, 'loadingRowCount must not be negative.'),
        assert(
          minTableWidth == null || minTableWidth > 0,
          'minTableWidth must be greater than 0 when provided.',
        ),
        assert(
          actionsColumnWidth == null || actionsColumnWidth > 0,
          'actionsColumnWidth must be greater than 0 when provided.',
        );

  /// Creates a table backed by an in-memory row list.
  ///
  /// The rows are wrapped in an [LdPaginator.fromList].
  factory LdDataTable.fromList({
    Key? key,
    required List<T> rows,
    required List<LdDataTableColumn<T>> columns,
    LdSortOption<T, IdType>? sort,
    ValueChanged<LdSortOption<T, IdType>>? onSortChange,
    LdTableDensity density = LdTableDensity.normal,
    LdDataTableRowPressed<T>? onRowPressed,
    LdDataTableRowActions<T>? rowActions,
    double? actionsColumnWidth,
    LdDataTableRowContextMenuBuilder<T>? rowContextMenuBuilder,
    bool reorderable = false,
    void Function(T row, int fromIndex, int toIndex)? onReorder,
    LdDataTableSelectionMode selectionMode = LdDataTableSelectionMode.multi,
    Set<IdType>? selectedIds,
    ValueChanged<Set<IdType>>? onSelectionChange,
    bool showSelectionControls = true,
    LdDataTableEmptyBuilder? emptyBuilder,
    LdDataTableLoadingBuilder<T>? loadingBuilder,
    LdDataTableErrorBuilder? errorBuilder,
    LdRetryConfig? retryConfig,
    LdDataTablePaginationMode pagination = LdDataTablePaginationMode.scroll,
    List<int>? pageSizeOptions,
    ValueChanged<int>? onPageSizeChanged,
    int loadingRowCount = 5,
    bool showSeparators = true,
    bool striped = false,
    LdDataTableLayout layout = LdDataTableLayout.auto,
    double? minTableWidth,
    Object? widthCacheKey,
  }) {
    return LdDataTable<T, IdType>(
      key: key,
      paginator: LdPaginator<T, IdType>.fromList(rows),
      columns: columns,
      sort: sort,
      onSortChange: onSortChange,
      density: density,
      onRowPressed: onRowPressed,
      rowActions: rowActions,
      actionsColumnWidth: actionsColumnWidth,
      rowContextMenuBuilder: rowContextMenuBuilder,
      reorderable: reorderable,
      onReorder: onReorder,
      selectionMode: selectionMode,
      selectedIds: selectedIds,
      onSelectionChange: onSelectionChange,
      showSelectionControls: showSelectionControls,
      emptyBuilder: emptyBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      retryConfig: retryConfig,
      pagination: pagination,
      pageSizeOptions: pageSizeOptions,
      onPageSizeChanged: onPageSizeChanged,
      loadingRowCount: loadingRowCount,
      showSeparators: showSeparators,
      striped: striped,
      layout: layout,
      minTableWidth: minTableWidth,
      widthCacheKey: widthCacheKey,
    );
  }

  @override
  State<LdDataTable<T, IdType>> createState() => _LdDataTableState<T, IdType>();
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

  /// Roving focus of the Rows: one node per Row id plus the focused Row id.
  late final _LdDataTableFocusController<IdType> _rowFocus =
      _LdDataTableFocusController<IdType>(onFocused: _onRowFocused);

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
  Set<IdType> get _selection => widget.selectedIds ?? _internalSelection;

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

    return {
      for (var index = math.min(start, end); index <= math.max(start, end); index++) rows[index].id,
    };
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

  GlobalKey _reorderRowKey(IdType id) => _reorderRowKeys.putIfAbsent(
        id,
        () => GlobalKey(debugLabel: 'ld_data_table_reorder_row_$id'),
      );

  // ---------------------------------------------------------------------------
  // Marquee (rectangular) selection
  // ---------------------------------------------------------------------------

  /// Key of the table Stack, used to convert marquee pointer positions into
  /// local coordinates for the translucent overlay.
  final GlobalKey _marqueeStackKey = GlobalKey(debugLabel: 'ld_data_table_marquee_stack');

  /// One key per loaded Row id, used to intersect Row bounds with the marquee.
  final Map<IdType, GlobalKey> _marqueeRowKeys = {};

  GlobalKey _marqueeRowKey(IdType id) => _marqueeRowKeys.putIfAbsent(
        id,
        () => GlobalKey(debugLabel: 'ld_data_table_marquee_row_$id'),
      );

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

  /// Whether the last build saw an error, used to re-arm page requests after
  /// the error clears.
  bool _hadError = false;

  /// Whether a controlled refresh was already observed.
  ///
  /// A refresh replaces the result set (filters, sort or manual refresh), so
  /// paging has to start over even when the total happens to stay the same.
  bool _wasControlledRefresh = false;

  /// Number of loaded Rows at the last build.
  ///
  /// A change means a page was inserted or the data set was replaced, so gap
  /// requests may target new pages and the trigger has to be re-armed.
  int? _loadedItemCount;

  int get _pageSize => widget.paginator.pageSize;

  int get _pageCount {
    final total = widget.paginator.totalItems;
    if (total <= 0) return 1;
    return math.max(1, (total + _pageSize - 1) ~/ _pageSize);
  }

  int get _pageOffset => _pageIndex * _pageSize;

  bool get _isPaged => widget.pagination == LdDataTablePaginationMode.paged;

  /// Whether the paged footer is rendered.
  ///
  /// The footer needs a known range, so it is hidden while loading the first
  /// page, in the empty state and on error — the header stays visible instead.
  bool get _showPagedFooter => _isPaged && widget.paginator.totalItems > 0 && !widget.paginator.hasError;

  @override
  void initState() {
    super.initState();
    _retryController = LdRetryController(
      onRetry: () => _onRefresh(),
      config: widget.retryConfig ?? LdRetryConfig.unlimitedManualRetries(),
    );
    _didAttemptInitialFetch = _paginatorHasData;
    _measuredTotalItems = widget.paginator.totalItems;
    _hadError = widget.paginator.hasError;
    _wasControlledRefresh = widget.paginator.isControlledRefresh;
    _loadedItemCount = widget.paginator.currentItemCount;
    _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(widget.paginator);
    widget.paginator.addListener(_onPaginatorChanged);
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
    if (!identical(oldWidget.rowActions, widget.rowActions)) {
      // A different action builder can produce different action widths.
      _invalidateMeasurements();
    }
    if ((!_reorderEnabled || !identical(oldWidget.paginator, widget.paginator)) && _reorderDragId != null) {
      // Reordering disappeared mid-drag: forget the drag instead of reporting
      // indices the new widget tree no longer supports.
      _abortReorder();
    }
    if (!_sameSort(oldWidget.sort, widget.sort)) {
      // A new sort means a new result set, so paging has to start over.
      _resetPageIndex();
    }
    if (!identical(oldWidget.paginator, widget.paginator) || oldWidget.pagination != widget.pagination) {
      _resetPageIndex();
    }
    if (!identical(oldWidget.paginator, widget.paginator)) {
      oldWidget.paginator.removeListener(_onPaginatorChanged);
      widget.paginator.addListener(_onPaginatorChanged);
      _scrollTrigger = LdPaginatorScrollTrigger<T, IdType>(widget.paginator);
      _initialFetchScheduled = false;
      _didAttemptInitialFetch = _paginatorHasData;
      _measuredTotalItems = widget.paginator.totalItems;
      _hadError = widget.paginator.hasError;
      _wasControlledRefresh = widget.paginator.isControlledRefresh;
      _loadedItemCount = widget.paginator.currentItemCount;
      _invalidateMeasurements();
      _scheduleInitialFetch();
    }
  }

  /// Whether two options represent the same sort state.
  bool _sameSort(LdSortOption<T, IdType>? a, LdSortOption<T, IdType>? b) {
    if (a == null || b == null) return a == b;
    return a.name == b.name && a.isOn == b.isOn && a.direction == b.direction;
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
    widget.paginator.removeListener(_onPaginatorChanged);
    super.dispose();
  }

  bool get _paginatorHasData {
    return widget.paginator.totalItems > 0 || widget.paginator.currentItemCount > 0 || widget.paginator.busy;
  }

  void _onPaginatorChanged() {
    if (!mounted) return;
    if (_measuredTotalItems != widget.paginator.totalItems) {
      _measuredTotalItems = widget.paginator.totalItems;
      _invalidateMeasurements();
      // A replaced or reset data set invalidates both gap memory and page math.
      _scrollTrigger.reset();
      _clampPageIndex();
    }
    if (_hadError != widget.paginator.hasError) {
      _hadError = widget.paginator.hasError;
      // Re-arm gap/page requests so a successful retry can fill them.
      _scrollTrigger.reset();
    }
    if (_loadedItemCount != widget.paginator.currentItemCount) {
      _loadedItemCount = widget.paginator.currentItemCount;
      // A page arrived or the data set was replaced: new gaps may be exposed.
      _scrollTrigger.reset();
    }
    if (widget.paginator.isControlledRefresh && !_wasControlledRefresh) {
      // A refresh replaces the result set (for example after filtering), so
      // paging has to start from the first page again.
      _pageIndex = 0;
      _scrollTrigger.reset();
    }
    _wasControlledRefresh = widget.paginator.isControlledRefresh;
    _updateRetryState();
    setState(() {});
  }

  /// The wire name a Column reports on [LdSortOption.name].
  String _sortName(LdDataTableColumn<T> column) => column.sortKey ?? column.name;

  /// The Column currently matching [sort], if it is still declared.
  LdDataTableColumn<T>? _columnForSort(LdSortOption<T, IdType> sort) {
    for (final column in widget.columns) {
      if (column.isSortable && _sortName(column) == sort.name) return column;
    }
    return null;
  }

  /// The active direction of [column], or `null` when it is not sorted.
  LdSortOptionDirection? _sortDirectionFor(LdDataTableColumn<T> column) {
    final sort = _effectiveSort;
    if (sort == null || !sort.isOn) return null;
    if (!column.isSortable || _sortName(column) != sort.name) return null;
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
      name: _sortName(column),
      label: (context) => label,
      icon: (context) => Icon(
        direction == LdSortOptionDirection.asc ? LucideIcons.arrowUp : LucideIcons.arrowDown,
      ),
      isOn: isOn,
      direction: direction,
    );
  }

  /// Cycles [column] unsorted → ascending → descending → unsorted.
  void _cycleSort(LdDataTableColumn<T> column) {
    final current = _effectiveSort;
    final isActive = current != null && current.isOn && current.name == _sortName(column);

    final next = switch ((isActive, current?.direction)) {
      (true, LdSortOptionDirection.asc) => _buildSortOption(
          column,
          direction: LdSortOptionDirection.desc,
          isOn: true,
        ),
      (true, _) => _buildSortOption(
          column,
          direction: LdSortOptionDirection.asc,
          isOn: false,
        ),
      _ => _buildSortOption(
          column,
          direction: LdSortOptionDirection.asc,
          isOn: true,
        ),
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
    final rows = widget.paginator.items.whereType<T>().toList(growable: false);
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
  List<T> _stableSort(
    List<T> rows,
    int Function(T a, T b) comparator,
    LdSortOptionDirection direction,
  ) {
    final order = List<int>.generate(rows.length, (index) => index);
    order.sort((a, b) {
      final result = comparator(rows[a], rows[b]);
      final directed = direction == LdSortOptionDirection.desc ? -result : result;
      return directed != 0 ? directed : a.compareTo(b);
    });
    return [for (final index in order) rows[index]];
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
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;
    final start = _pageOffset;
    final end = math.min(start + _pageSize, total);

    final rows = <T>[
      for (var position = start; position < end; position++)
        if (map[position]?.value != null) map[position]!.value as T,
    ];

    final sort = _effectiveSort;
    if (_sortsLocally) {
      final comparator = _columnForSort(sort!)!.comparator!;
      return _stableSort(rows, comparator, sort.direction);
    }
    return rows;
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
    return [
      for (final row in _displayRows()) widget.paginator.getItemIndexById(row.id) ?? -1,
    ];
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
  Rect _reorderDragRect(Offset globalPosition) {
    final box = _reorderScrollable?.context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) {
      return Rect.fromCenter(center: globalPosition, width: 1, height: 1);
    }

    final viewport = box.localToGlobal(Offset.zero) & box.size;
    final band = math.max(1.0, math.min(48.0, viewport.height / 4));
    return Rect.fromCenter(center: globalPosition, width: 1, height: band * 2);
  }

  /// Starts dragging [row], which sits at [localIndex] in the displayed order.
  void _startReorder(T row, int localIndex) {
    if (_reorderDragId != null) return;
    unawaited(HapticFeedback.mediumImpact());

    final scrollable = _reorderRowKey(row.id).currentContext?.findAncestorStateOfType<ScrollableState>();
    // An unbounded table (inside a scrolling page) has nothing to auto-scroll.
    final canAutoScroll = scrollable != null &&
        scrollable.position.hasContentDimensions &&
        scrollable.position.maxScrollExtent > scrollable.position.minScrollExtent;
    _reorderScrollable = canAutoScroll ? scrollable : null;
    _reorderAutoScroller?.stopAutoScroll();
    _reorderAutoScroller = canAutoScroll
        ? EdgeDraggingAutoScroller(
            scrollable,
            onScrollViewScrolled: _onReorderAutoScroll,
            velocityScalar: 50,
          )
        : null;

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

    final from = widget.paginator.getItemIndexById(id);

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
    dragged ??= widget.paginator.getItemById(id)?.value;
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
      builder: (context, candidateData, rejectedData) => KeyedSubtree(
        key: _reorderRowKey(row.id),
        child: child,
      ),
    );

    if (!showAbove && !showBelow) return target;

    return Stack(
      children: [
        target,
        if (showAbove)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _LdDataTableDropIndicator(),
          ),
        if (showBelow)
          const Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _LdDataTableDropIndicator(),
          ),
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
      final scrollable = _marqueeScrollable;
      final canAutoScroll = scrollable != null &&
          scrollable.position.hasContentDimensions &&
          scrollable.position.maxScrollExtent > scrollable.position.minScrollExtent;
      _marqueeAutoScroller?.stopAutoScroll();
      _marqueeAutoScroller = canAutoScroll
          ? EdgeDraggingAutoScroller(
              scrollable,
              onScrollViewScrolled: _onMarqueeAutoScroll,
              velocityScalar: 50,
            )
          : null;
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
  Rect _marqueeDragRect(Offset globalPosition) {
    final box = _marqueeScrollable?.context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) {
      return Rect.fromCenter(center: globalPosition, width: 1, height: 1);
    }
    final viewport = box.localToGlobal(Offset.zero) & box.size;
    final band = math.max(1.0, math.min(48.0, viewport.height / 4));
    return Rect.fromCenter(center: globalPosition, width: 1, height: band * 2);
  }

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
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;
    final start = _pageOffset;
    final end = math.min(start + _pageSize, total);

    final slots = [
      for (var position = start; position < end; position++)
        _LdDataTableSlot<T>(position: position, item: map[position]),
    ];

    if (!_sortsLocally) return slots;

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = slots.where((slot) => slot.item?.value != null).toList()
      ..sort((a, b) {
        final result = comparator(a.item!.value as T, b.item!.value as T);
        final directed = sort.direction == LdSortOptionDirection.desc ? -result : result;
        return directed != 0 ? directed : a.position.compareTo(b.position);
      });

    return [
      ...loaded,
      ...slots.where((slot) => slot.item?.value == null),
    ];
  }

  /// Slots for the whole loaded range, with a placeholder for every gap.
  ///
  /// Without a local sort the global position order is kept so a gap appears
  /// exactly where its Row will land. With a local sort the loaded Rows move to
  /// the top but keep their paginator position for pending-refresh requests;
  /// the remaining slots still map to their real position.
  List<_LdDataTableSlot<T>> _scrollSlots() {
    final map = widget.paginator.itemsMap;
    final total = widget.paginator.totalItems;

    if (!_sortsLocally) {
      return [
        for (var position = 0; position < total; position++)
          _LdDataTableSlot<T>(position: position, item: map[position]),
      ];
    }

    final sort = _effectiveSort!;
    final comparator = _columnForSort(sort)!.comparator!;
    final loaded = map.entries.where((entry) => entry.value.value != null).toList()
      ..sort((a, b) {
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
      _focusRowAt(
        _lastFocusedRowIndex.clamp(0, rows.length - 1),
        forward: true,
      );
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

  /// Handles the keys that move row focus and select every loaded Row.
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

    final focusedIndex = rows.indexWhere((row) => row.id == _rowFocus.focusedId);

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _focusRowAt(
        focusedIndex < 0 ? 0 : math.min(focusedIndex + 1, rows.length - 1),
        forward: true,
      );
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _focusRowAt(
        focusedIndex < 0 ? 0 : math.max(focusedIndex - 1, 0),
        forward: false,
      );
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

    if (_pendingFocusAttempt >= 5) {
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
      alignmentPolicy:
          forward ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  void _updateRetryState() {
    if (widget.paginator.busy) {
      _retryController.notifyOperationStarted();
    } else if (widget.paginator.hasError) {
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
    await widget.paginator.refreshList(
      context: context,
      reason: LdFetchReason.refresh,
    );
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
      Object.hashAll(
        widget.columns.map(
          (column) => Object.hash(column.name, column.maxWidth, column.maxLines),
        ),
      ),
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
      if (!alreadyMeasured) {
        _measuredRows[row.id] = row;
        _maybeCommitMeasurements();
      }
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
      if (!alreadyMeasured) {
        _measuredActionsRows[row.id] = row;
        _maybeCommitMeasurements();
      }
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
    if (_measuredRows.length < _loadedRows().length) return;
    setState(() {
      _contentWidths
        ..clear()
        ..addAll(_pendingContentWidths);
      final pendingActions = _pendingActionsContentWidth;
      if (pendingActions != null) _actionsContentWidth = pendingActions;
      _pendingContentWidths.clear();
      _reportedHeaderColumns.clear();
      _pendingActionsContentWidth = null;
      _pendingMeasurement = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.columns.isNotEmpty,
      'LdDataTable requires at least one LdDataTableColumn.',
    );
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
      child: LdAutoBackground(
        child: LayoutBuilder(builder: _buildTable),
      ),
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
      return _buildCompactLayout(
        context,
        bounded: hasBoundedHeight,
        actionsByRow: actionsByRow,
      );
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
      slivers: _buildCompactSlivers(
        context,
        actionsByRow: actionsByRow,
      ),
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

  List<Widget> _buildCompactSlivers(
    BuildContext context, {
    required Map<IdType, List<Widget>> actionsByRow,
  }) {
    final theme = LdTheme.of(context, listen: true);

    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
        return _buildCompactLoadingSlivers(theme);
      }
      return [SliverToBoxAdapter(child: _buildEmpty(context))];
    }

    final slots = _slots();
    if (slots.isEmpty) {
      return _buildCompactLoadingSlivers(theme);
    }

    final loadedCount = slots.where((slot) => slot.item?.value != null).length;
    final showEndLoader = !_isPaged && widget.paginator.busy && loadedCount < widget.paginator.totalItems;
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
        const SliverToBoxAdapter(
          child: _LdDataTableLoadingMore(
            key: ValueKey('ld-data-table-loading-more'),
          ),
        ),
    ];
  }

  /// Skeleton Compact Rows shaped like the derived cards while loading.
  List<Widget> _buildCompactLoadingSlivers(LdTheme theme) {
    if (widget.loadingBuilder != null) {
      return [
        SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns)),
      ];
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

    return [
      for (final column in widget.columns) _columnWidth(column, fallback: fallback, padding: padding),
    ];
  }

  double _columnWidth(
    LdDataTableColumn<T> column, {
    required double fallback,
    required double padding,
  }) {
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
    return <IdType, List<Widget>>{
      for (final row in rows) row.id: builder(context, row),
    };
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
                Icon(
                  LucideIcons.arrowUpDown,
                  size: _sortIconSize(theme),
                ),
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: actionSpacing,
            children: actions,
          ),
        ),
      );
    }

    return Offstage(
      offstage: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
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
    if (widget.paginator.hasError) {
      return [
        SliverToBoxAdapter(child: _buildError(context, widget.paginator.error!)),
      ];
    }

    if (widget.paginator.totalItems == 0) {
      if (widget.paginator.busy || !_didAttemptInitialFetch) {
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
    final showEndLoader = !_isPaged && widget.paginator.busy && loadedCount < widget.paginator.totalItems;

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
          return _wrapReorderTarget(
            row,
            slot,
            reorderIndexById: reorderIndexById,
            reorderRowCount: reorderRows.length,
          );
        },
      ),
      if (showEndLoader)
        const SliverToBoxAdapter(
          child: _LdDataTableLoadingMore(
            key: ValueKey('ld-data-table-loading-more'),
          ),
        ),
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
      return [
        SliverToBoxAdapter(child: widget.loadingBuilder!(context, widget.columns)),
      ];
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
    final total = widget.paginator.totalItems;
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
          LdText.ls(
            localizations.paginationRange(start, end, total),
            key: const ValueKey('ld-data-table-range'),
          ),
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
                        LdSelectItem<int>(
                          value: size,
                          child: LdText.ps('$size'),
                        ),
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
    final choices = {...options, _pageSize}.toList()..sort();
    return choices;
  }

  Widget _buildError(BuildContext context, LdException error) {
    if (widget.errorBuilder != null) {
      return widget.errorBuilder!(context, error, _onRefresh);
    }
    return Center(
      child: LdExceptionView(
        exception: error,
        direction: Axis.vertical,
        retryController: _retryController,
      ),
    ).padL();
  }
}

/// One position in the table body.
///
/// A slot either holds a paginator item whose value is loaded, or it is a gap
/// that renders a skeleton and requests the page behind [position].
class _LdDataTableSlot<T extends Identifiable> {
  final int position;
  final LdPaginatorItem<T>? item;

  const _LdDataTableSlot({required this.position, this.item});
}

/// Centered indicator appended below the Rows while another page loads.
class _LdDataTableLoadingMore extends StatelessWidget {
  const _LdDataTableLoadingMore({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: theme.pad(size: LdSize.m),
      child: Center(
        child: LdAnimatedLoadingGradient(
          height: theme.labelSize(LdSize.s),
          width: theme.labelSize(LdSize.s) * 6,
        ),
      ),
    );
  }
}

/// Icon-only previous/next button of the paged footer.
class _PaginationButton extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final String semanticsLabel;
  final bool enabled;
  final VoidCallback? onPressed;

  const _PaginationButton({
    required this.buttonKey,
    required this.icon,
    required this.semanticsLabel,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: LdButton.outline(
          key: buttonKey,
          size: LdSize.s,
          disabled: !enabled,
          onPressed: onPressed ?? () {},
          child: Icon(icon),
        ),
      ),
    );
  }
}

/// Reports the intrinsic width of its [child] laid out with unbounded main-axis
/// constraints.
class _MeasuredWidget extends StatelessWidget {
  final Widget child;
  final ValueChanged<double> onWidth;

  const _MeasuredWidget({
    super.key,
    required this.child,
    required this.onWidth,
  });

  @override
  Widget build(BuildContext context) {
    return SizeReportingWidget(
      onSizeChange: (size) => onWidth(size.width),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [child],
      ),
    );
  }
}

/// The header row of an [LdDataTable].
///
/// Rendered above the vertically scrolling body inside the table's single
/// horizontal scroll context, so it stays pinned while rows scroll and can
/// never drift horizontally from them.
class _LdDataTableHeader<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;

  /// Width of the leading reorder grip Column, or `0` when reordering is off.
  final double reorderWidth;

  /// Width of the leading selection column, or `0` when selection is hidden.
  final double selectionWidth;

  /// Width of the trailing actions Column, or `0` when no Row has actions.
  final double actionsWidth;

  /// Whether every loaded Row is selected.
  final bool allSelected;

  /// Selects or deselects all loaded Rows, or `null` when no header control is
  /// rendered (single-select mode or hidden selection).
  final ValueChanged<bool>? onSelectAllChanged;

  final bool hasFiller;

  /// Whether sortable Columns render as sort controls.
  ///
  /// Disabled while a reorder-owned sort owns the Row order, so headers do not
  /// offer a sort the table cannot apply.
  final bool sortingEnabled;

  final LdSortOptionDirection? Function(LdDataTableColumn<T> column) sortDirectionFor;
  final ValueChanged<LdDataTableColumn<T>> onSortColumn;

  const _LdDataTableHeader({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.allSelected,
    required this.onSelectAllChanged,
    required this.hasFiller,
    required this.sortingEnabled,
    required this.sortDirectionFor,
    required this.onSortColumn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final textStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s);
    final verticalPadding = _rowVerticalPadding(density) + 2;

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(color: theme.border, width: theme.borderWidth),
        ),
      ),
      // The vertical padding lives inside each header cell (below), so the whole
      // cell — not just its label or control — is the hit target and the
      // hover/focus highlight covers the padded area. `IntrinsicHeight` plus
      // `stretch` then makes every cell exactly as tall as the header, which is
      // what turns the leading selection cell into a full-height target.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (reorderWidth > 0)
              SizedBox(
                key: const ValueKey('ld-data-table-reorder-header'),
                width: reorderWidth,
                child: const SizedBox.shrink(),
              ),
            if (selectionWidth > 0) _buildSelectionCell(context, verticalPadding),
            for (var index = 0; index < columns.length; index++)
              SizedBox(
                width: widths[index],
                child: sortingEnabled && columns[index].isSortable
                    ? _LdDataTableSortHeader<T>(
                        key: ValueKey('ld-data-table-sort-${columns[index].name}'),
                        column: columns[index],
                        direction: sortDirectionFor(columns[index]),
                        textStyle: textStyle,
                        verticalPadding: verticalPadding,
                        onPressed: () => onSortColumn(columns[index]),
                      )
                    : _LdDataTableHeaderLabel<T>(
                        column: columns[index],
                        textStyle: textStyle,
                        verticalPadding: verticalPadding,
                      ),
              ),
            if (actionsWidth > 0)
              SizedBox(
                key: const ValueKey('ld-data-table-actions-header'),
                width: actionsWidth,
                child: const SizedBox.shrink(),
              ),
            if (hasFiller) const Spacer(),
          ],
        ),
      ),
    );
  }

  /// Leading header cell that hosts the select-all control.
  ///
  /// The entire padded cell toggles select-all, not only the small checkbox, so
  /// the header behaves like a full-height target. A tap on the checkbox itself
  /// still wins the gesture arena and toggles exactly once.
  Widget _buildSelectionCell(BuildContext context, double verticalPadding) {
    final selectAll = onSelectAllChanged;
    return SizedBox(
      width: selectionWidth,
      child: selectAll == null
          ? const SizedBox.shrink()
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => selectAll(!allSelected),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: verticalPadding),
                  child: _LdDataTableLeadingCell(
                    child: _LdDataTableSelectionControl(
                      controlKey: const ValueKey('ld-data-table-select-all'),
                      mode: LdDataTableSelectionMode.multi,
                      checked: allSelected,
                      semanticsLabel: LiquidLocalizations.of(context).select,
                      onChanged: selectAll,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// A non-sortable header cell, announced as a header.
///
/// A Column with an explicit [LdDataTableColumn.semanticsLabel] replaces the
/// visible label for assistive technology; otherwise the rendered header (text,
/// icon or rich label) is merged into the header node unchanged.
class _LdDataTableHeaderLabel<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final TextStyle textStyle;

  /// Vertical padding that keeps the header and the Rows optically aligned.
  final double verticalPadding;

  const _LdDataTableHeaderLabel({
    required this.column,
    required this.textStyle,
    required this.verticalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final label = column.semanticsLabel;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Semantics(
        header: true,
        container: true,
        label: label,
        excludeSemantics: label != null,
        child: _LdDataTableCell<T>(
          column: column,
          maxLines: 1,
          textStyle: textStyle,
          child: column.header(context),
        ),
      ),
    );
  }
}

/// A sortable header cell: the Column label plus a direction indicator.
///
/// The whole cell is a focusable, button-like control. Unsorted sortable
/// Columns show a muted neutral affordance; the active Column shows an
/// ascending or descending arrow.
class _LdDataTableSortHeader<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final LdSortOptionDirection? direction;
  final TextStyle textStyle;

  /// Vertical padding that keeps the header and the Rows optically aligned.
  final double verticalPadding;
  final VoidCallback onPressed;

  const _LdDataTableSortHeader({
    super.key,
    required this.column,
    required this.direction,
    required this.textStyle,
    required this.verticalPadding,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final label = column.semanticsLabel ?? column.name;
    // A screen reader has to hear the current direction even when the Column is
    // not the active sort Column, so unsorted is an explicit value instead of a
    // missing one.
    final directionValue = switch (direction) {
      LdSortOptionDirection.asc => localizations.sortAscending,
      LdSortOptionDirection.desc => localizations.sortDescending,
      null => localizations.notSorted,
    };
    final icon = switch (direction) {
      LdSortOptionDirection.asc => LucideIcons.arrowUp,
      LdSortOptionDirection.desc => LucideIcons.arrowDown,
      null => LucideIcons.arrowUpDown,
    };

    // The vertical padding is part of the content, so the touchable surface and
    // its hover/focus highlight span the whole cell instead of only the label.
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.paddingSize(size: LdSize.s),
        vertical: verticalPadding,
      ),
      child: Row(
        mainAxisAlignment: _headerMainAxisAlignment(column.alignment),
        children: [
          Flexible(
            child: DefaultTextStyle(
              style: textStyle,
              textHeightBehavior: _tableTextHeightBehavior,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: column.header(context),
            ),
          ),
          SizedBox(width: _sortIconGap(theme)),
          Icon(
            icon,
            size: _sortIconSize(theme),
            color: direction == null ? theme.textMuted : theme.text,
          ),
        ],
      ),
    );

    return LdTouchableSurface(
      onPressed: onPressed,
      child: content,
      builder: (context, status, child) {
        final highlighted = status.hovering || status.focus || status.pressed;
        return Semantics(
          container: true,
          header: true,
          button: true,
          focused: status.focus,
          label: label,
          value: directionValue,
          hint: direction == null ? localizations.sort : null,
          onTap: onPressed,
          excludeSemantics: true,
          child: Container(
            color: highlighted ? neutralGhostColor(theme, status).surface : null,
            child: child,
          ),
        );
      },
    );
  }
}

/// Main-axis alignment for a header label plus its sort indicator.
MainAxisAlignment _headerMainAxisAlignment(Alignment alignment) {
  if (alignment.x > 0.3) return MainAxisAlignment.end;
  if (alignment.x < -0.3) return MainAxisAlignment.start;
  return MainAxisAlignment.center;
}

/// Gap between a header label and its sort indicator.
double _sortIconGap(LdTheme theme) => theme.paddingSize(size: LdSize.xs);

/// Size of the header sort indicator, derived from the label size.
double _sortIconSize(LdTheme theme) => theme.labelSize(LdSize.s) * 1.2;

class _LdDataTableRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double selectionWidth;
  final double actionsWidth;
  final List<Widget> actions;
  final bool hasFiller;
  final bool isOdd;

  /// Whether this Row renders its striped (odd) background.
  final bool striped;
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Handles a tap on the Row body, including Shift and Cmd/Ctrl pathways.
  ///
  /// `null` falls back to [onRowPressed], which keeps Rows without selection
  /// behaving exactly as before.
  final VoidCallback? onRowBodyActivated;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  /// Roving focus node owned by the table, so arrow navigation can move focus
  /// between Rows and remember it across rebuilds.
  final FocusNode? focusNode;

  /// Width of the leading reorder grip cell, or `0` when reordering is off.
  final double reorderWidth;

  /// The drag grip rendered in the leading reorder cell, or `null`.
  final Widget? reorderGrip;

  const _LdDataTableRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.widths,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.actions,
    required this.hasFiller,
    required this.isOdd,
    required this.striped,
    required this.onRowPressed,
    this.onRowBodyActivated,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
    this.focusNode,
    this.reorderWidth = 0,
    this.reorderGrip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final verticalPadding = _rowVerticalPadding(density);
    final textStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);

    Widget buildRow(LdColorBundle? colors) {
      final rawBaseColor = colors?.surface ?? context.surfaceColor;
      final baseColor = striped ? _stripedRowBackground(theme, rawBaseColor) : rawBaseColor;
      final rowContainer = Container(
        color: isSelected ? _selectedRowBackground(theme, baseColor) : baseColor,
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (reorderGrip != null)
              SizedBox(
                width: reorderWidth,
                child: _LdDataTableLeadingCell(child: reorderGrip!),
              ),
            // The selection control itself lives in the full-height overlay
            // below, so a Row only reserves the Column's width here.
            if (showSelectionControl) SizedBox(width: selectionWidth),
            for (var index = 0; index < columns.length; index++)
              SizedBox(
                width: widths[index],
                child: _LdDataTableCell(
                  column: columns[index],
                  maxLines: columns[index].maxLines,
                  textStyle: textStyle,
                  child: columns[index].cell(context, row),
                ),
              ),
            if (actionsWidth > 0 && actions.isNotEmpty)
              SizedBox(
                key: ValueKey('ld-data-table-actions-${row.id}'),
                width: actionsWidth,
                child: _LdDataTableActionCell<T, IdType>(
                  row: row,
                  actions: actions,
                ),
              ),
            if (hasFiller) const Spacer(),
          ],
        ),
      );

      if (!showSelectionControl) return rowContainer;

      // The leading selection cell spans the whole Row height — including the
      // vertical padding — so the Row can be selected without hitting the small
      // checkbox exactly. A tap on the checkbox still wins the gesture arena, so
      // it never toggles twice.
      return Stack(
        children: [
          rowContainer,
          PositionedDirectional(
            start: reorderGrip != null ? reorderWidth : 0,
            top: 0,
            bottom: 0,
            width: selectionWidth,
            child: _LdDataTableRowSelectionCell(
              onTap: () => onSelectionChanged(!isSelected),
              child: _LdDataTableSelectionControl(
                controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                mode: selectionMode,
                checked: isSelected,
                semanticsLabel: LiquidLocalizations.of(context).select,
                onChanged: onSelectionChanged,
              ),
            ),
          ),
        ],
      );
    }

    final onPressed = onRowPressed;
    final onBodyTap = onRowBodyActivated ?? (onPressed == null ? null : () => onPressed(context, row));
    final rowKey = ValueKey('ld-data-table-row-${row.id}');
    final indicatorKey = ValueKey('ld-data-table-row-focus-${row.id}');

    if (onPressed == null) {
      Widget content = buildRow(null);
      if (onBodyTap != null) {
        // Selection-only Rows are still tappable; without a primary action a
        // plain tap toggles the Row (see `_onRowBodyActivated`).
        content = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onBodyTap,
          child: content,
        );
      }
      return _wrapRowSemantics(
        context,
        _LdDataTableRowFocus(
          key: rowKey,
          focusNode: focusNode,
          indicatorKey: indicatorKey,
          child: content,
        ),
      );
    }

    return _wrapRowSemantics(
      context,
      LdTouchableSurface(
        key: rowKey,
        focusNode: focusNode,
        isOdd: isOdd,
        // Roving focus survives taps on other Rows' controls and on the header;
        // a tap on an actual focusable widget still moves focus by itself.
        allowTapOutside: true,
        onPressedKeys: _rowActivationKeys,
        onPressed: onBodyTap ?? () => onPressed(context, row),
        builder: (context, status, child) {
          return _LdDataTableFocusRingProbe(
            focusNode: focusNode,
            indicatorKey: indicatorKey,
            child: buildRow(neutralGhostColor(theme, status)),
          );
        },
      ),
    );
  }

  /// Exposes the Row's selected state and primary action to assistive
  /// technology without replacing the semantics of the Cells and controls it
  /// contains.
  Widget _wrapRowSemantics(BuildContext context, Widget child) {
    final onPressed = onRowPressed;
    return Semantics(
      key: ValueKey('ld-data-table-row-semantics-${row.id}'),
      container: true,
      selected: showSelectionControl ? isSelected : null,
      button: onPressed != null,
      onTap: onPressed == null ? null : () => onPressed(context, row),
      child: child,
    );
  }
}

class _LdDataTableCell<T> extends StatelessWidget {
  final LdDataTableColumn<T> column;
  final Widget child;
  final int maxLines;
  final TextStyle textStyle;

  const _LdDataTableCell({
    required this.column,
    required this.child,
    required this.maxLines,
    required this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final content = DefaultTextStyle(
      style: textStyle,
      textHeightBehavior: _tableTextHeightBehavior,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      softWrap: maxLines > 1,
      child: child,
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(
        alignment: column.alignment,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: column.maxWidth ?? double.infinity),
          child: content,
        ),
      ),
    );
  }
}

/// Pads and aligns a Row's actions inside the reserved trailing Column.
class _LdDataTableActionCell<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<Widget> actions;

  const _LdDataTableActionCell({
    required this.row,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(
        alignment: Alignment.centerRight,
        child: _LdDataTableActions<T, IdType>(row: row, actions: actions),
      ),
    );
  }
}

/// Lays a Row's actions out on one line, moving the ones that do not fit into
/// an ellipsis menu.
///
/// [LdOverflowView] keeps every action on the same line and reports which ones
/// were moved off stage, so the Row height stays the height of a single action
/// whether or not the menu is shown.
class _LdDataTableActions<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<Widget> actions;

  const _LdDataTableActions({
    required this.row,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final spacing = theme.paddingSize(size: LdSize.xs);

    return LdOverflowView(
      spacing: spacing,
      crossAxisAlignment: CrossAxisAlignment.center,
      builder: (context, overflowedChildIndices) {
        if (overflowedChildIndices.isEmpty) return const SizedBox.shrink();
        return _LdDataTableActionOverflowMenu<T, IdType>(
          key: ValueKey('ld-data-table-actions-overflow-${row.id}'),
          actions: [for (final index in overflowedChildIndices) actions[index]],
        );
      },
      children: actions,
    );
  }
}

/// The ellipsis trigger and menu that holds the actions that did not fit.
class _LdDataTableActionOverflowMenu<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final List<Widget> actions;

  const _LdDataTableActionOverflowMenu({
    super.key,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return LdContextMenu(
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: true,
      // The menu is a route above the table, so it needs the surface context
      // that every Liquid control reads (buttons would throw without it).
      menuProviders: (context) => [
        Provider<LdSurfaceInfo>.value(value: LdSurfaceInfo.of(context)),
      ],
      builder: (context, isShuttle, open, isOpen, child) => LdButton.ghost(
        size: LdSize.s,
        active: isOpen,
        onPressed: open,
        child: const Icon(LucideIcons.ellipsis),
      ),
      menuBuilder: (context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: LdButtonConfigProvider(
          config: const LdButtonConfig(
            mode: LdButtonMode.ghost,
            disableSqueeze: true,
            alignment: MainAxisAlignment.start,
            width: double.infinity,
            borderRadius: BorderRadius.zero,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: actions,
          ),
        ),
      ),
    );
  }
}

class _LdDataTableLoading<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double reorderWidth;
  final double selectionWidth;
  final double actionsWidth;
  final int rowCount;
  final bool showSeparators;

  const _LdDataTableLoading({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
    required this.rowCount,
    required this.showSeparators,
  });

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: rowCount,
      itemBuilder: (context, index) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showSeparators && index > 0) const LdDivider(),
            _LdDataTableSkeletonRow<T>(
              columns: columns,
              density: density,
              widths: widths,
              reorderWidth: reorderWidth,
              selectionWidth: selectionWidth,
              actionsWidth: actionsWidth,
            ),
          ],
        );
      },
    );
  }
}

class _LdDataTableSkeletonRow<T> extends StatelessWidget {
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final List<double> widths;
  final double reorderWidth;
  final double selectionWidth;
  final double actionsWidth;

  const _LdDataTableSkeletonRow({
    required this.columns,
    required this.density,
    required this.widths,
    required this.reorderWidth,
    required this.selectionWidth,
    required this.actionsWidth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final barHeight = theme.labelSize(LdSize.s);
    final padding = theme.paddingSize(size: LdSize.s);

    return Container(
      padding: EdgeInsets.symmetric(vertical: _rowVerticalPadding(density)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (reorderWidth > 0)
            SizedBox(
              width: reorderWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
          if (selectionWidth > 0)
            SizedBox(
              width: selectionWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
          for (var index = 0; index < columns.length; index++)
            SizedBox(
              width: widths[index],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: columns[index].alignment,
                  child: LdAnimatedLoadingGradient(
                    height: barHeight,
                    width: math.min(barHeight * 6, math.max(0, widths[index] - padding * 2)),
                  ),
                ),
              ),
            ),
          if (actionsWidth > 0)
            SizedBox(
              width: actionsWidth,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: LdAnimatedLoadingGradient(
                    height: _selectionControlSize(theme),
                    width: _selectionControlSize(theme),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

double _rowVerticalPadding(LdTableDensity density) {
  return switch (density) {
    LdTableDensity.squeezed => 2,
    LdTableDensity.compact => 4,
    LdTableDensity.normal => 6,
    LdTableDensity.relaxed => 8,
  };
}

/// The Columns that participate in Compact Rows, in declaration order.
List<LdDataTableColumn<T>> _compactColumns<T>(List<LdDataTableColumn<T>> columns) {
  return [
    for (final column in columns)
      if (!column.hideInCompact) column,
  ];
}

/// Spacing between the title and the label/value lines of a Compact Row.
LdSize _compactSpacing(LdTableDensity density) {
  return switch (density) {
    LdTableDensity.squeezed => LdSize.xs,
    LdTableDensity.compact => LdSize.s,
    LdTableDensity.normal => LdSize.s,
    LdTableDensity.relaxed => LdSize.m,
  };
}

/// Inner padding of a Compact Row, derived from [density].
EdgeInsets _compactPadding(LdTheme theme, LdTableDensity density) {
  return theme.pad(
    size: switch (density) {
      LdTableDensity.squeezed => LdSize.xs,
      LdTableDensity.compact => LdSize.s,
      LdTableDensity.normal => LdSize.m,
      LdTableDensity.relaxed => LdSize.l,
    },
  );
}

/// One Compact Row: a card derived from the same Columns as the table.
///
/// The first non-hidden Column provides the title. Every remaining non-hidden
/// Column renders a label/value line, using the Column's [compactLabel]
/// override (falling back to its header) and [compactCell] override (falling
/// back to its cell).
class _LdDataTableCompactRow<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final List<LdDataTableColumn<T>> columns;
  final LdTableDensity density;
  final bool isOdd;

  /// Whether this Row renders its striped (odd) card background.
  final bool striped;
  final LdDataTableRowPressed<T>? onRowPressed;

  /// Handles a tap on the card body, including Shift and Cmd/Ctrl pathways.
  final VoidCallback? onRowBodyActivated;
  final List<Widget> actions;
  final double? actionsWidthCap;
  final bool showSelectionControl;
  final LdDataTableSelectionMode selectionMode;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;

  /// Roving focus node owned by the table, shared with the table layout.
  final FocusNode? focusNode;

  /// The drag grip rendered at the start of the title line, or `null`.
  final Widget? reorderGrip;

  const _LdDataTableCompactRow({
    super.key,
    required this.row,
    required this.columns,
    required this.density,
    required this.isOdd,
    required this.striped,
    required this.onRowPressed,
    this.onRowBodyActivated,
    required this.actions,
    required this.actionsWidthCap,
    required this.showSelectionControl,
    required this.selectionMode,
    required this.isSelected,
    required this.onSelectionChanged,
    this.focusNode,
    this.reorderGrip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final visibleColumns = _compactColumns(columns);
    if (visibleColumns.isEmpty) return const SizedBox.shrink();

    final titleColumn = visibleColumns.first;
    final detailColumns = visibleColumns.skip(1);
    final spacing = _compactSpacing(density);
    final padding = _compactPadding(theme, density);
    final titleStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.m);
    final labelStyle = ldBuildTextStyle(theme, LdTextType.label, LdSize.s, color: theme.textMuted);
    final valueStyle = ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.s);
    final controlSize = _selectionControlSize(theme);
    final selectionGap = theme.paddingSize(size: spacing);
    final gripGap = reorderGrip == null ? 0.0 : controlSize + selectionGap;

    // The title keeps its own line so a leading selection control (#215) and
    // trailing actions (#217) can join it later. The touchable surface below
    // owns the card's roving focus node (#219).
    final content = LdAutoSpace(
      defaultSpacing: spacing,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Reserve room for the trailing actions on the title line. Without
            // an explicit cap actions get at most 60% of the card so the title
            // stays readable; the rest overflows into the ellipsis menu.
            final maxActions = constraints.maxWidth * 0.6;
            final reserved = actions.isEmpty ? 0.0 : math.min(actionsWidthCap ?? maxActions, maxActions);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (reorderGrip != null) ...[
                  reorderGrip!,
                  SizedBox(width: selectionGap),
                ],
                // The control itself lives in the full-height overlay below, so
                // the title line only reserves the leading cell's width here.
                if (showSelectionControl) ...[
                  SizedBox(width: controlSize + selectionGap),
                ],
                Expanded(
                  child: DefaultTextStyle(
                    style: titleStyle,
                    textHeightBehavior: _tableTextHeightBehavior,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    child: (titleColumn.compactCell ?? titleColumn.cell)(context, row),
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  SizedBox(width: theme.paddingSize(size: spacing)),
                  SizedBox(
                    key: ValueKey('ld-data-table-actions-${row.id}'),
                    width: reserved,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _LdDataTableActions<T, IdType>(
                        row: row,
                        actions: actions,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        for (final column in detailColumns)
          _LdDataTableCompactLine(
            label: (column.compactLabel ?? column.header)(context),
            value: (column.compactCell ?? column.cell)(context, row),
            alignment: column.alignment,
            maxLines: column.maxLines,
            labelStyle: labelStyle,
            valueStyle: valueStyle,
            spacing: theme.paddingSize(size: spacing),
          ),
      ],
    );

    final onPressed = onRowPressed;
    final onBodyTap = onRowBodyActivated ?? (onPressed == null ? null : () => onPressed(context, row));
    final rowKey = ValueKey('ld-data-table-row-${row.id}');
    final indicatorKey = ValueKey('ld-data-table-row-focus-${row.id}');
    final stripeColor = striped ? _stripedRowBackground(theme, context.surfaceColor) : null;
    final cardColor = isSelected ? _selectedRowBackground(theme, stripeColor ?? context.surfaceColor) : stripeColor;

    Widget cardBody() {
      final padded = cardColor == null
          ? Padding(padding: padding, child: content)
          : Container(color: cardColor, padding: padding, child: content);

      // The leading selection cell spans the whole card height — including the
      // card padding — so the Row can be selected without hitting the small
      // checkbox exactly. A tap on the checkbox still wins the gesture arena,
      // so it never toggles twice.
      final body = !showSelectionControl
          ? padded
          : Stack(
              children: [
                padded,
                PositionedDirectional(
                  start: padding.left + gripGap,
                  top: 0,
                  bottom: 0,
                  width: controlSize + selectionGap,
                  child: _LdDataTableCompactSelectionCell(
                    topPadding: padding.top,
                    onTap: () => onSelectionChanged(!isSelected),
                    child: _LdDataTableSelectionControl(
                      controlKey: ValueKey<String>('ld-data-table-select-${row.id}'),
                      mode: selectionMode,
                      checked: isSelected,
                      semanticsLabel: LiquidLocalizations.of(context).select,
                      onChanged: onSelectionChanged,
                    ),
                  ),
                ),
              ],
            );

      if (onBodyTap == null) return body;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBodyTap,
        child: body,
      );
    }

    return Semantics(
      key: ValueKey('ld-data-table-row-semantics-${row.id}'),
      container: true,
      selected: showSelectionControl ? isSelected : null,
      button: onPressed != null,
      onTap: onPressed == null ? null : () => onPressed(context, row),
      child: LdCard(
        padding: EdgeInsets.zero,
        child: onPressed == null
            ? _LdDataTableRowFocus(
                key: rowKey,
                focusNode: focusNode,
                indicatorKey: indicatorKey,
                borderRadius: theme.radius(LdSize.m),
                child: cardBody(),
              )
            : LdTouchableSurface(
                key: rowKey,
                focusNode: focusNode,
                isOdd: isOdd,
                allowTapOutside: true,
                onPressedKeys: _rowActivationKeys,
                onPressed: onBodyTap ?? () => onPressed(context, row),
                builder: (context, status, child) {
                  final base = neutralGhostColor(theme, status).surface;
                  final baseColor = striped ? _stripedRowBackground(theme, base) : base;
                  final card = Container(
                    color: isSelected ? _selectedRowBackground(theme, baseColor) : baseColor,
                    padding: padding,
                    child: content,
                  );
                  return _LdDataTableFocusRingProbe(
                    focusNode: focusNode,
                    indicatorKey: indicatorKey,
                    borderRadius: theme.radius(LdSize.m),
                    child: card,
                  );
                },
              ),
      ),
    );
  }
}

/// A label/value line of a Compact Row.
class _LdDataTableCompactLine extends StatelessWidget {
  final Widget label;
  final Widget value;
  final Alignment alignment;
  final int maxLines;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final double spacing;

  const _LdDataTableCompactLine({
    required this.label,
    required this.value,
    required this.alignment,
    required this.maxLines,
    required this.labelStyle,
    required this.valueStyle,
    required this.spacing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DefaultTextStyle(
            style: labelStyle,
            textHeightBehavior: _tableTextHeightBehavior,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: label,
          ),
        ),
        SizedBox(width: spacing),
        Flexible(
          flex: 2,
          child: Align(
            alignment: alignment,
            child: DefaultTextStyle(
              style: valueStyle,
              textHeightBehavior: _tableTextHeightBehavior,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              softWrap: maxLines > 1,
              child: value,
            ),
          ),
        ),
      ],
    );
  }
}

/// Skeleton Compact Row shown while rows are loading.
class _LdDataTableCompactSkeleton extends StatelessWidget {
  final LdTableDensity density;
  final int lineCount;

  const _LdDataTableCompactSkeleton({
    required this.density,
    required this.lineCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final spacing = _compactSpacing(density);
    final padding = _compactPadding(theme, density);
    final titleHeight = theme.labelSize(LdSize.m);
    final lineHeight = theme.paragraphSize(LdSize.s);

    return LdCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: LdAutoSpace(
          defaultSpacing: spacing,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: LdAnimatedLoadingGradient(height: titleHeight, width: 140),
            ),
            for (var index = 0; index < lineCount; index++)
              Row(
                children: [
                  LdAnimatedLoadingGradient(height: lineHeight, width: 60),
                  const Spacer(),
                  LdAnimatedLoadingGradient(height: lineHeight, width: 40),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Size of the checkbox or radio used to select a Row.
double _selectionControlSize(LdTheme theme) => theme.labelSize(LdSize.s) * 1.5;

/// Fallback width of a single action before the measurement pass ran.
///
/// A leading control and an action slot are both square at this size, so this
/// reuses [_selectionControlSize] instead of duplicating the formula.
double _actionSlotWidth(LdTheme theme) => _selectionControlSize(theme);

/// Keys that activate the focused Row, matching [LdTouchableSurface]'s default.
final Set<LogicalKeyboardKey> _rowActivationKeys = {
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.space,
};

/// Paints a primary-coloured ring around the focused Row.
///
/// The ring is a foreground decoration so it never changes Row heights, and it
/// matches the focus surface that [neutralGhostColor] applies, which keeps the
/// indication visible in light and dark themes.
class _LdDataTableFocusRing extends StatelessWidget {
  const _LdDataTableFocusRing({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(
          color: theme.primaryColor,
          width: math.max(theme.borderWidth, 1) * 2,
        ),
      ),
      child: child,
    );
  }
}

/// Makes a Row focusable and visibly focused when it has no row action.
///
/// Rows with an [LdTouchableSurface] get their focus handling from the surface;
/// this wrapper gives action-less Rows the same roving focus and ring so
/// keyboard navigation works for browsing-only tables too.
class _LdDataTableRowFocus extends StatefulWidget {
  const _LdDataTableRowFocus({
    super.key,
    required this.focusNode,
    required this.indicatorKey,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  final FocusNode? focusNode;
  final Key indicatorKey;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<_LdDataTableRowFocus> createState() => _LdDataTableRowFocusState();
}

class _LdDataTableRowFocusState extends State<_LdDataTableRowFocus> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
    widget.focusNode?.addListener(_onFocusChanged);
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _LdDataTableRowFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      widget.focusNode?.addListener(_onFocusChanged);
    }
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChanged);
    FocusManager.instance.removeListener(_onFocusChanged);
    super.dispose();
  }

  /// Rebuilds only when the Row itself gained or lost primary focus.
  ///
  /// `hasFocus` would also flip when a descendant control takes focus, which
  /// would light the whole Row up just because its checkbox was checked.
  void _onFocusChanged() {
    if (!mounted) return;
    final focused = widget.focusNode?.hasPrimaryFocus ?? false;
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.focusNode;
    if (node == null) return widget.child;

    return Focus(
      focusNode: node,
      onFocusChange: (_) => setState(() {}),
      child: _focused
          ? _LdDataTableFocusRing(
              key: widget.indicatorKey,
              borderRadius: widget.borderRadius,
              child: widget.child,
            )
          : widget.child,
    );
  }
}

/// Paints the Row focus ring only while the Row itself holds primary focus.
///
/// A Row's [FocusNode.hasFocus] is also true when a descendant (for example its
/// checkbox) is focused, which would light the whole Row up on every check.
/// [FocusNode.hasPrimaryFocus] narrows it to keyboard navigation of the Row, and
/// listening to [FocusManager] keeps the ring in sync when a descendant takes
/// primary focus without the Row losing `hasFocus`.
class _LdDataTableFocusRingProbe extends StatefulWidget {
  const _LdDataTableFocusRingProbe({
    required this.focusNode,
    required this.indicatorKey,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  final FocusNode? focusNode;
  final Key indicatorKey;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<_LdDataTableFocusRingProbe> createState() => _LdDataTableFocusRingProbeState();
}

class _LdDataTableFocusRingProbeState extends State<_LdDataTableFocusRingProbe> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
    widget.focusNode?.addListener(_onFocusChanged);
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _LdDataTableFocusRingProbe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      widget.focusNode?.addListener(_onFocusChanged);
    }
    _focused = widget.focusNode?.hasPrimaryFocus ?? false;
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChanged);
    FocusManager.instance.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) return;
    final focused = widget.focusNode?.hasPrimaryFocus ?? false;
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    if (!_focused) return widget.child;
    return _LdDataTableFocusRing(
      key: widget.indicatorKey,
      borderRadius: widget.borderRadius,
      child: widget.child,
    );
  }
}

/// The leading selection cell of a table Row, tappable over the whole Row height.
class _LdDataTableRowSelectionCell extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  const _LdDataTableRowSelectionCell({
    required this.child,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _LdDataTableLeadingCell(child: child),
      ),
    );
  }
}

/// The leading selection cell of a Compact Row, tappable over the card height.
class _LdDataTableCompactSelectionCell extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  /// Distance from the top of the card to the title line's content.
  final double topPadding;

  const _LdDataTableCompactSelectionCell({
    required this.child,
    required this.onTap,
    required this.topPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final size = _selectionControlSize(theme);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: size, height: size, child: child),
          ),
        ),
      ),
    );
  }
}

/// Base colour of a selected Row: a subtle primary tint over [base].
///
/// It keeps the hover and press colours from [neutralGhostColor] visible while
/// making the selection readable in light and dark themes.
Color _selectedRowBackground(LdTheme theme, Color base) {
  final tint = theme.primaryColor.withAlpha(theme.isDark ? 46 : 20);
  return Color.alphaBlend(tint, base);
}

/// Background of a striped (odd) Row: a barely-there neutral wash over [base].
///
/// The wash is a low-alpha black in light themes and white in dark themes, so
/// it reads on both surfaces while staying under the hover, press and selection
/// colours that are blended on top of it.
Color _stripedRowBackground(LdTheme theme, Color base) {
  final tint = (theme.isDark ? Colors.white : Colors.black).withAlpha(theme.isDark ? 16 : 8);
  return Color.alphaBlend(tint, base);
}

/// Pads a leading control (selection control or reorder grip) inside its cell.
class _LdDataTableLeadingCell extends StatelessWidget {
  final Widget child;

  const _LdDataTableLeadingCell({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: theme.paddingSize(size: LdSize.s)),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
  }
}

/// The line that shows where a dragged Row will land.
///
/// It is painted on top of the edge of the Row at the insertion point, so it
/// never changes Row heights (and therefore never moves the Rows under the
/// pointer while a drag is in progress).
class _LdDataTableDropIndicator extends StatelessWidget {
  const _LdDataTableDropIndicator();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      key: const ValueKey('ld-data-table-drop-indicator'),
      height: 2,
      color: theme.primaryColor,
    );
  }
}

/// The grip that starts a Row reorder drag.
///
/// Only the grip is draggable, never the Row body, so a drag cannot be
/// confused with a Row tap, a selection control or horizontal scrolling.
class _LdDataTableReorderGrip<T extends Identifiable<IdType>, IdType> extends StatelessWidget {
  final T row;
  final int fromIndex;
  final void Function(T row, int fromIndex) onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnd;

  const _LdDataTableReorderGrip({
    super.key,
    required this.row,
    required this.fromIndex,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final iconSize = _selectionControlSize(theme);
    final grip = Icon(LucideIcons.gripVertical, size: iconSize, color: theme.textMuted);

    return Draggable<int>(
      data: fromIndex,
      maxSimultaneousDrags: 1,
      // The ghost follows the pointer, so the pointer (not the ghost's
      // top-left corner) decides the drop position.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: _LdDataTableDragFeedback(iconSize: iconSize),
      childWhenDragging: Opacity(opacity: 0.4, child: grip),
      onDragStarted: () => onDragStarted(row, fromIndex),
      onDragUpdate: onDragUpdate,
      onDragEnd: (_) => onDragEnd(),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Semantics(
          container: true,
          button: true,
          label: LiquidLocalizations.of(context).reorderRow,
          child: ExcludeSemantics(child: grip),
        ),
      ),
    );
  }
}

/// The small grip ghost that follows the pointer while a Row is dragged.
class _LdDataTableDragFeedback extends StatelessWidget {
  final double iconSize;

  const _LdDataTableDragFeedback({required this.iconSize});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: theme.pad(size: LdSize.xs),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: theme.radius(LdSize.xs),
          border: Border.all(color: theme.border, width: theme.borderWidth),
          boxShadow: [
            BoxShadow(
              color: theme.neutralShade(2),
              blurRadius: theme.paddingSize(size: LdSize.s),
            ),
          ],
        ),
        child: Icon(LucideIcons.gripVertical, size: iconSize, color: theme.text),
      ),
    );
  }
}

/// The control that toggles one Row (or every loaded Row) in or out of the
/// selection.
///
/// Multi-select renders a checkbox, single-select a radio. The control only
/// reports through [onChanged]; it has no internal state, so a controlled
/// selection is always reflected exactly as the parent provides it.
class _LdDataTableSelectionControl extends StatelessWidget {
  final LdDataTableSelectionMode mode;
  final bool checked;
  final String semanticsLabel;
  final ValueChanged<bool> onChanged;

  /// Key applied to the public checkbox/radio widget, so callers can target a
  /// Row's control without reaching into private widgets.
  final Key? controlKey;

  const _LdDataTableSelectionControl({
    required this.mode,
    required this.checked,
    required this.semanticsLabel,
    required this.onChanged,
    this.controlKey,
  });

  @override
  Widget build(BuildContext context) {
    final control = mode == LdDataTableSelectionMode.single
        ? LdRadio(
            key: controlKey,
            checked: checked,
            size: LdSize.s,
            onChanged: (_) => onChanged(true),
          )
        : LdCheckbox(
            key: controlKey,
            checked: checked,
            size: LdSize.s,
            onChanged: onChanged,
          );

    return Semantics(
      container: true,
      label: semanticsLabel,
      checked: checked,
      child: ExcludeSemantics(child: control),
    );
  }
}
