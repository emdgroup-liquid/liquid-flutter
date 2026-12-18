import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/semantics.dart' show Assertiveness, SemanticsService;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/loading_animation.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

part 'ld_data_table_build.dart';
part 'ld_data_table_controllers.dart';
part 'ld_data_table_focus.dart';
part 'ld_data_table_marquee.dart';
part 'ld_data_table_measurement.dart';
part 'ld_data_table_paging.dart';
part 'ld_data_table_reorder.dart';
part 'ld_data_table_selection.dart';
part 'ld_data_table_sort.dart';
part 'ld_data_table_state.dart';
part 'ld_data_table_widgets.dart';

/// Width given to a Column that has not been measured yet.
///
/// Column widths are content-driven and measured after the first frame. Until a
/// Column's content is known it shares the viewport equally, with this value as
/// a floor, so the very first frame already looks like a table.
const double _minimumUnmeasuredColumnWidth = 96;

/// Maximum half-height of the edge auto-scroll band around a drag pointer.
const double _dragEdgeBandMaxHeight = 48;

/// Fraction of the body viewport the edge auto-scroll band can cover.
const double _dragEdgeBandViewportFraction = 4;

/// Scroll velocity used by drag edge auto-scrolling.
const double _autoScrollVelocityScalar = 50;

/// Minimum pointer travel before an armed Shift press becomes a marquee.
const double _marqueeDragThreshold = 4;

/// Number of frames focus retries to build a not-yet-laid-out Row.
const int _maxFocusRetryAttempts = 5;

/// Horizontal alignment tolerance for mapping column alignment to a Row.
const double _headerAlignmentTolerance = 0.3;

/// Hard ceiling of the card width Compact Row actions may occupy.
const double _compactActionsWidthFraction = 0.6;

/// Maximum width of the row-actions overflow menu.
const double _actionOverflowMenuMaxWidth = 240;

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
  /// visible Rows (all loaded Rows in scroll mode, the current page in paged
  /// mode).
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
typedef LdDataTableEmptyBuilder = Widget Function(BuildContext context, Future<void> Function() onRefresh);

/// Builds the loading state of an `LdDataTable`.
typedef LdDataTableLoadingBuilder<T> = Widget Function(BuildContext context, List<LdDataTableColumn<T>> columns);

/// Builds the error state of an `LdDataTable`.
typedef LdDataTableErrorBuilder = Widget Function(BuildContext context, Object error, VoidCallback onRetry);

/// Called when the body of a row is activated (tapped, Enter or Space).
typedef LdDataTableRowPressed<T> = void Function(BuildContext context, T row);

/// Builds the trailing action widgets of a Row.
///
/// The returned widgets render inside the reserved actions Column. Actions
/// must be intrinsically sized interactive widgets (icon buttons, menu
/// triggers): the table measures them at unbounded width and never wraps them.
typedef LdDataTableRowActions<T> = List<Widget> Function(BuildContext context, T row);

/// Wraps the content of a Row so callers can attach a context menu.
///
/// [child] is the tappable Row content. Returning it unchanged is a no-op;
/// returning a wrapper (for example `LdMonkeyContextMenu(item: ..., child:
/// child)` in the Monkey adapter) lets the wrapper observe right-click and
/// long-press gestures without the table depending on that library.
typedef LdDataTableRowContextMenuBuilder<T> = Widget Function(BuildContext context, T row, Widget child);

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
/// a server or route can own ordering. Without a callback, loaded rows in scroll
/// mode (or the current page in paged mode) are sorted locally with the
/// Column's comparator. Pass [sort] to control the active sort externally;
/// leave it `null` to let the table keep its own state.
///
/// In the table layout the header is rendered above the body in every state
/// (rows, empty, loading, error). Header and body share one horizontal scroll
/// context and the header stays pinned while the body scrolls vertically.
/// Compact Rows do not render the Column header; their states render directly.
///
/// Selection is opt-in through [onSelectionChange]: when it is provided every
/// Row renders a leading selection control (a checkbox in
/// [LdDataTableSelectionMode.multi], a radio in
/// [LdDataTableSelectionMode.single]) and a leading selection column is added
/// to the header and the body, including Compact Rows. The whole leading cell —
/// the full Row height and its horizontal padding, not only the small control —
/// toggles that Row, and the matching header cell toggles select-all. The header
/// control selects or deselects all *visible* Rows (all loaded Rows in scroll
/// mode, the current page in paged mode), and selected Rows are tinted so the
/// selection is visible next to the checked control.
///
/// The Row body keeps [onRowPressed] as its primary action, and adds the
/// selection shortcuts users expect: Shift+click extends the range from the
/// selection anchor, Cmd/Ctrl+click toggles that one Row, and with no
/// [onRowPressed] a plain body click toggles the Row instead. In
/// [LdDataTableSelectionMode.multi] on desktop, holding Shift and dragging over
/// the visible Rows draws a rectangular marquee that adds every intersecting
/// Row to the selection it started with. Single-select never marquees and always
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
/// focused Row through [onRowPressed] (or toggles its selection when no primary
/// action is set). Cmd+A (macOS) or Ctrl+A selects every visible Row when
/// selection is enabled, reusing the header select-all behaviour. The focused
/// Row is highlighted with the theme's focus surface and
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
  /// is absent and a matching Column declares a comparator, the local row
  /// order. Local sorting is disabled while reordering is enabled. An option
  /// with [LdSortOption.isOn] `false` represents a controlled, explicitly
  /// unsorted table. Passing `null` lets the table keep its own sort state,
  /// seeded from the previous controlled option when a parent releases control.
  final LdSortOption<T, IdType>? sort;

  /// Called whenever a sortable header is activated.
  ///
  /// The reported option is synthesized from the Column: its [LdSortOption.name]
  /// is the Column's [LdDataTableColumn.sortKey] when declared, otherwise the
  /// Column's [LdDataTableColumn.name]; its label is the Column's
  /// [LdDataTableColumn.semanticsLabel] (falling back to the Column name when
  /// absent) and its direction is the new direction.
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
  /// Compact Rows bound their inline actions to this width as well and move the
  /// rest into the menu. The card's 60% width is a hard ceiling: a larger cap is
  /// clamped to 60% of the card so the title remains readable.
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

  /// Optional override for the empty state. In the table layout the header
  /// stays visible.
  final LdDataTableEmptyBuilder? emptyBuilder;

  /// Optional override for the loading state. In the table layout the header
  /// stays visible.
  final LdDataTableLoadingBuilder<T>? loadingBuilder;

  /// Optional override for the error state. In the table layout the header
  /// stays visible.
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
  /// the pattern does not shift when more Rows arrive. With local sorting, a
  /// newly loaded page can insert Rows earlier in the order and renumber the
  /// stripes.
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
  }) : assert(loadingRowCount >= 0, 'loadingRowCount must not be negative.'),
       assert(minTableWidth == null || minTableWidth > 0, 'minTableWidth must be greater than 0 when provided.'),
       assert(
         actionsColumnWidth == null || actionsColumnWidth > 0,
         'actionsColumnWidth must be greater than 0 when provided.',
       ),
       assert(
         selectionMode != LdDataTableSelectionMode.single || selectedIds == null || selectedIds.length <= 1,
         'selectedIds must contain at most one id in single-select mode.',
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
      paginator: _LdDataTableListPaginator<T, IdType>(rows),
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
