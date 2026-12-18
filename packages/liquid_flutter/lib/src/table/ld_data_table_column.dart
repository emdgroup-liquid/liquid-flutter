import 'package:material_ui/material_ui.dart';

/// Builds the header label of an [LdDataTableColumn].
typedef LdDataTableHeaderBuilder = Widget Function(BuildContext context);

/// Builds the cell content for a row of type [T].
typedef LdDataTableCellBuilder<T> = Widget Function(BuildContext context, T row);

/// A declarative column of an `LdDataTable`.
///
/// The [name] is the stable identity of the column and is also used as the
/// width cache key. Header and cell content are supplied as widget builders so
/// callers can render rich content (icons, badges, links) without the table
/// having to know about it.
///
/// A column is sortable when it declares a server [sortKey] and/or a local
/// [comparator]. Sortable columns must declare a localized [semanticsLabel] so
/// that sort controls and screen readers can announce something meaningful.
class LdDataTableColumn<T> {
  /// Stable identity of the column, also used as the width cache key.
  final String name;

  /// The name reported on [LdSortOption.name]: [sortKey] when declared,
  /// otherwise [name].
  String get sortName => sortKey ?? name;

  /// Builds the header label shown above the column.
  final LdDataTableHeaderBuilder header;

  /// Builds the cell content for [row].
  ///
  /// Cells are measured at unbounded width to derive the Column width, so cell
  /// content must be intrinsically sized. Avoid `Expanded` or `Flexible` inside
  /// a Cell's `Row`.
  final LdDataTableCellBuilder<T> cell;

  /// Server-side sort key used when the data source performs sorting.
  final String? sortKey;

  /// Local comparator used when the data source is in memory.
  final int Function(T a, T b)? comparator;

  /// Localized label used for the sort control and for the header semantics.
  ///
  /// Required for sortable columns; also overrides the header accessibility
  /// label of non-sortable columns when provided.
  final String? semanticsLabel;

  /// Alignment of the header and cell content. Defaults to
  /// [Alignment.centerLeft].
  ///
  /// In Compact Rows the title cell is left-aligned and ignores this value;
  /// detail lines honor it.
  final Alignment alignment;

  /// Maximum number of lines a cell may occupy. Defaults to one line with an
  /// ellipsis overflow policy.
  ///
  /// In Compact Rows the title cell is limited to two lines and ignores this
  /// value; detail lines honor it.
  final int maxLines;

  /// Optional maximum measured width of the column content.
  ///
  /// A Column is normally as wide as its widest header label or Cell. Setting
  /// [maxWidth] clamps the measured content width, and Cells in the clamped
  /// Column ellipsize instead of widening the Column further.
  final double? maxWidth;

  /// Whether the column is omitted from Compact Rows (mobile or narrow panes).
  final bool hideInCompact;

  /// Optional compact-row label override.
  ///
  /// Defaults to [header].
  final LdDataTableHeaderBuilder? compactLabel;

  /// Optional compact-row cell override.
  ///
  /// Defaults to [cell]. When this Column provides the Compact Row title, the
  /// override supplies the title content too.
  final LdDataTableCellBuilder<T>? compactCell;

  const LdDataTableColumn({
    required this.name,
    required this.header,
    required this.cell,
    this.sortKey,
    this.comparator,
    this.semanticsLabel,
    this.alignment = Alignment.centerLeft,
    this.maxLines = 1,
    this.maxWidth,
    this.hideInCompact = false,
    this.compactLabel,
    this.compactCell,
  }) : assert(maxLines > 0, 'maxLines must be at least 1.'),
       assert(maxWidth == null || maxWidth > 0, 'maxWidth must be greater than 0 when provided.'),
       assert(
         (sortKey == null && comparator == null) || semanticsLabel != null,
         'A sortable LdDataTableColumn must declare a semanticsLabel.',
       );

  /// Whether the column can participate in sorting.
  bool get isSortable => sortKey != null || comparator != null;
}
