# Migrating from `LdTable` to `LdDataTable`

`LdTable` and `LdCol` are deprecated. `LdDataTable` is the single Data Table
component for Liquid Flutter: it renders `Identifiable` rows from declarative
`LdDataTableColumn`s, pins the header, measures column widths from their content,
falls back to Compact Rows on mobile, and supports sorting, selection,
pagination, drag reordering and per-row actions. `LdMonkeyDataTable` connects it
to the Monkey master pane.

Removal of the legacy table is planned for a later major release, so there is no
rush — but new code should use `LdDataTable`.

- `LdTable` → `LdDataTable`
- `LdCol` → `LdDataTableColumn`
- `LdTableDensity` is **not** deprecated: `LdDataTable` reuses it.
- `LdTableRow` is **not** part of this change and keeps working unchanged.

## Quick mapping

| `LdTable` / `LdCol` | `LdDataTable` / `LdDataTableColumn` |
| --- | --- |
| `LdTable<T>` | `LdDataTable<T, IdType>` (with an `LdPaginator`), or `LdDataTable<T, IdType>.fromList(rows: …)` |
| `rows:` + `rowCount:` | `paginator:` (for example `LdPaginator.fromList(rows)`) or `.fromList(rows:)`. `rowCount` is derived from `paginator.totalItems` |
| `columns: [LdCol(title: …)]` | `columns: [LdDataTableColumn(name: …, header: …, cell: …)]` |
| `LdCol.title` | `LdDataTableColumn.header: (context) => Text(…)` |
| `buildRow: (row) => [w1, w2, …]` | one `cell: (context, row) => …` per column |
| `LdCol.sort: (a, b) => …` | `comparator: (a, b) => …` (local sorting) and/or `sortKey: '…'` with `onSortChange` (server sorting) |
| `LdCol.weight` | Columns are content-measured; cap a wide column with `maxWidth:` |
| `selectedRows: Set<T>` | `selectedIds: Set<IdType>` |
| `onSelectionChanged: (row, selected)` | `onSelectionChange: (Set<IdType> selectedIds)` |
| `allowSort: false` | omit `sortKey`/`comparator` (and `onSortChange`) |
| `header: Widget` | no header slot; render the widget above the table (for example in the surrounding `LdCard`) |
| `density: LdTableDensity.normal` | unchanged |
| (none) | `selectionMode:` (`multi`/`single`), `pagination:` (`scroll`/`paged`), `layout:` (`auto`/`table`/`cards`), `minTableWidth:`, `reorderable:`, `onReorder:`, `rowActions:`, `rowContextMenuBuilder:` |

## Step by step

### 1. Make the row type identifiable

`LdTable` accepted any `T`. `LdDataTable` requires `Identifiable<IdType>` rows so
selection, reordering and Monkey can address rows by id.

```dart
class Person with Identifiable<String> {
  Person(this.name, this.age, this.email);

  final String name;
  final int age;
  final String email;

  @override
  String get id => email; // any stable, unique id works
}
```

If the legacy code selected whole objects (`Set<Person> selectedRows`), keep the
same values but store ids instead (`Set<String> selectedIds`).

### 2. Replace `LdCol` with `LdDataTableColumn`

Each legacy column becomes a declaration with a stable `name` (identity and width
cache key), a widget-based `header` and a typed `cell` builder.

```dart
// Before
LdTable<Person>(
  rows: people,
  rowCount: people.length,
  columns: [
    LdCol(title: 'Name', sort: (a, b) => a.name.compareTo(b.name)),
    LdCol(title: 'Age'),
  ],
  buildRow: (row) => [Text(row.name), Text(row.age.toString())],
)

// After
LdDataTable<Person, String>.fromList(
  rows: people,
  columns: [
    LdDataTableColumn<Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      comparator: (a, b) => a.name.compareTo(b.name),
      semanticsLabel: 'Name',
    ),
    LdDataTableColumn<Person>(
      name: 'age',
      header: (context) => const Text('Age'),
      cell: (context, row) => Text(row.age.toString()),
      alignment: Alignment.centerRight,
    ),
  ],
)
```

Useful `LdDataTableColumn` options:

- `alignment:` — for numbers, currency and dates.
- `maxLines:` — default `1` with an ellipsis; opt into more lines for long text.
- `maxWidth:` — clamp the measured width of a pathological column.
- `hideInCompact:` / `compactLabel:` / `compactCell:` — tailor the mobile card.
- `sortKey:` / `comparator:` / `semanticsLabel:` — sorting (see below).

Cells are measured at unbounded width, so avoid `Expanded`/`Flexible` inside a
cell's `Row`.

### 3. Sorting

`LdCol.sort` both described the comparator and drove one client-side sort. The
Data Table separates the two:

- `comparator:` sorts the loaded rows locally in scroll mode (or the current
  page in paged mode); this matches the old behaviour.
- `sortKey:` identifies a server sort; pass `onSortChange` to let the server sort.

A column is sortable when it declares `sortKey` and/or `comparator`, and sortable
columns must also declare a localized `semanticsLabel`. Clicking a header cycles
unsorted → ascending → descending → unsorted; only one column sorts at a time.
When `onSortChange` is provided the table reports the new `LdSortOption` and does
not reorder loaded rows. To control the active sort externally, pass `sort:`; to
render a non-sortable table, simply omit both `sortKey` and `comparator`.

### 4. Selection

`onSelectionChanged(item, selected)` becomes `onSelectionChange(Set<IdType>)`.
Selection controls render when the callback is provided; use
`selectionMode: LdDataTableSelectionMode.single` for radio controls, or
`showSelectionControls: false` to hide the controls while keeping the callback.
Pass `selectedIds:` to keep selection under your own control (the old
`selectedRows:` equivalent). Ids are preserved across page changes.

### 5. Rows, pagination and states

- `rows:` + `rowCount:` → a paginator. `LdPaginator.fromList(rows)` (or the
  `.fromList` constructor) is the direct replacement for in-memory data; an
  existing `LdListController` already is an `LdPaginator` and can be passed
  directly.
- `pagination: LdDataTablePaginationMode.paged` shows one page at a time with
  previous/next and the visible range; the default `scroll` mode loads further
  pages as the user scrolls.
- In the table layout, empty, loading and error states keep the header visible
  (Compact Rows render their states directly); override them with `emptyBuilder:`,
  `loadingBuilder:` and `errorBuilder:`.

### 6. Header widget

`LdTable` had an optional `header` row above the columns. `LdDataTable` does not;
put the header in the surrounding layout instead (usually inside the same card):

```dart
LdCard(
  padding: EdgeInsets.zero,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MyTableHeader(), // filter button, title, …
      LdDataTable<Person, String>.fromList(rows: people, columns: columns),
    ],
  ),
)
```

### 7. Responsive layout

`LdDataTable` renders Compact Rows automatically on mobile platforms. Force a
layout with `layout: LdDataTableLayout.table` or `LdDataTableLayout.cards`, and
use `minTableWidth:` to degrade a narrow desktop pane (for example a Monkey
master pane) to Compact Rows.

### 8. Reordering and row actions

New capabilities, opt-in:

- `reorderable: true` with `onReorder: (row, fromIndex, toIndex)` adds a drag grip
  and reports global paginator indices when combined with a controlled `sort:`
  that is active and declares `supportsReorder: true`; without that sort the
  grips stay hidden because there is no reorder-owned order to report against.
- `rowActions: (context, row) => [ … ]` renders actions in a trailing column,
  overflowing into a menu when space is tight.
- `rowContextMenuBuilder:` wraps a row so callers can attach a context menu.

### 9. Density

`LdTableDensity` is unchanged and reused verbatim. `LdTableDensity.squeezed` is a
legacy value; prefer `compact` or `normal` for new tables.

## Monkey

In a Monkey master pane, replace the list with `LdMonkeyDataTable` through
`LdMonkeyMasterPage.buildList`:

```dart
LdMonkeyMasterPage<Task, int>(
  buildList: (context, repository) => LdMonkeyDataTable<Task, int>(
    columns: taskColumns,
  ),
)
```

The adapter keeps Monkey selection, sort and filters in the URL, routes row taps
to the viewing item, and preserves context menus, shortcuts, the forward
affordance and reorder. Pagination is always continuous scrolling because the
Monkey URL contract has no page number.

## Migration checklist

- [ ] Row type implements `Identifiable<IdType>`.
- [ ] Every `LdCol` became an `LdDataTableColumn` with a unique `name`.
- [ ] `buildRow` cells moved into the matching column `cell` builders.
- [ ] `sort:` became `comparator:` (local) and/or `sortKey:` + `onSortChange` (server), with a `semanticsLabel`.
- [ ] `selectedRows`/`onSelectionChanged` became `selectedIds`/`onSelectionChange`.
- [ ] `rows`/`rowCount` became a paginator or `.fromList`.
- [ ] The legacy `header` widget moved above the table.
- [ ] Analyzer no longer reports `deprecated_member_use` for `LdTable`/`LdCol`.
