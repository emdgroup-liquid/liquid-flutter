import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _Person with Identifiable<String> {
  final String name;
  final int age;
  final String email;
  const _Person({required this.name, required this.age, required this.email});

  @override
  String get id => email;
}

const people = [
  _Person(name: "John", age: 20, email: "john.appleseed@example.com"),
  _Person(name: "Amy", age: 30, email: "amy.pear@example.com"),
  _Person(name: "Charles", age: 50, email: "charles.orange@example.com"),
  _Person(name: "Diana", age: 38, email: "diana.lemon@example.com"),
  _Person(name: "Edward", age: 44, email: "edward.kiwi@example.com"),
];

class TableDemo extends StatefulWidget {
  const TableDemo({super.key});

  @override
  State<TableDemo> createState() => _TableDemoState();
}

class _TableDemoState extends State<TableDemo> {
  final TextEditingController _searchController = TextEditingController();

  LdTableDensity _density = LdTableDensity.normal;

  Set<String> _selectedIds = {};

  /// The demo owns a mutable copy of the rows so manual reordering can persist.
  List<_Person> _people = List.of(people);

  String _query = "";

  bool _manualOrder = false;

  bool _striped = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(_Person person) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return person.name.toLowerCase().contains(query) || person.email.toLowerCase().contains(query);
  }

  List<_Person> get _visiblePeople => _people.where(_matchesQuery).toList(growable: false);

  Future<void> _clearFilters() async {
    _searchController.clear();
    setState(() {
      _query = "";
    });
  }

  /// Applies a reorder reported against the filtered list to the full list.
  ///
  /// [fromIndex] and [toIndex] are positions in the visible rows, so the moved
  /// row and the row it takes the place of are resolved by id before the full
  /// list is rewritten. That keeps hidden rows in place while a filter is
  /// active.
  void _onReorder(_Person row, int fromIndex, int toIndex) {
    final visible = _visiblePeople.toList();
    if (fromIndex < 0 || fromIndex >= visible.length || visible[fromIndex].id != row.id) return;

    setState(() {
      final moved = visible.removeAt(fromIndex);
      visible.insert(toIndex.clamp(0, visible.length), moved);

      final visibleIds = {for (final person in visible) person.id};
      var cursor = 0;
      _people = [for (final person in _people) visibleIds.contains(person.id) ? visible[cursor++] : person];
    });
  }

  /// The reorder-owned sort that turns the drag grips on.
  LdSortOption<_Person, String> get _manualSort => LdSortOption<_Person, String>(
    name: "manual",
    label: (_) => "Manual order",
    icon: (_) => const Icon(LucideIcons.gripVertical),
    isOn: true,
    supportsReorder: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final visiblePeople = _visiblePeople;
    final selectedPeople = _people.where((person) => _selectedIds.contains(person.id)).toList();

    return ComponentPage(
      path: "lib/components/data_display/table.dart",
      title: "LdDataTable",
      demo: LdAutoSpace(
        children: [
          LdCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: theme.pad(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LdInput(
                        controller: _searchController,
                        hint: "Filter by name or email",
                        leading: const Icon(LucideIcons.search),
                        showClear: true,
                        onChanged: (value) {
                          setState(() {
                            _query = value;
                          });
                        },
                      ),
                      ldSpacerM,
                      Row(
                        children: [
                          LdToggle(
                            label: "Manual order",
                            checked: _manualOrder,
                            onChanged: (value) {
                              setState(() {
                                _manualOrder = value;
                              });
                            },
                          ),
                          ldSpacerM,
                          LdToggle(
                            label: "Striped",
                            checked: _striped,
                            onChanged: (value) {
                              setState(() {
                                _striped = value;
                              });
                            },
                          ),
                          const Spacer(),
                          LdText.p("${visiblePeople.length} of ${_people.length} rows", color: theme.textMuted),
                        ],
                      ),
                      if (_manualOrder) ...[
                        ldSpacerS,
                        LdText.p(
                          "Drag the grip at the start of a row to reorder it. "
                          "Column sorting is off while manual order is active.",
                          color: theme.textMuted,
                        ),
                      ],
                    ],
                  ),
                ),
                LdDataTable<_Person, String>.fromList(
                  selectedIds: _selectedIds,
                  density: _density,
                  striped: _striped,
                  rows: visiblePeople,
                  sort: _manualOrder ? _manualSort : null,
                  reorderable: _manualOrder,
                  onReorder: _manualOrder ? _onReorder : null,
                  onSelectionChange: (selectedIds) {
                    setState(() {
                      _selectedIds = selectedIds;
                    });
                  },
                  emptyBuilder: (context, onRefresh) => LdListEmpty(
                    hasActiveFilters: _query.trim().isNotEmpty,
                    onClearFilters: _clearFilters,
                    onRefresh: onRefresh,
                  ),
                  columns: [
                    LdDataTableColumn<_Person>(
                      name: "name",
                      header: (context) => const Text("Name"),
                      cell: (context, row) => LdText.ps(row.name),
                      comparator: (a, b) => a.name.compareTo(b.name),
                      semanticsLabel: "Name",
                    ),
                    LdDataTableColumn<_Person>(
                      name: "age",
                      header: (context) => const Text("Age"),
                      cell: (context, row) => LdText.ps(row.age.toString()),
                      comparator: (a, b) => a.age.compareTo(b.age),
                      semanticsLabel: "Age",
                    ),
                    LdDataTableColumn<_Person>(
                      name: "email",
                      header: (context) => const Text("Email"),
                      cell: (context, row) => LdText.ps(row.email),
                      comparator: (a, b) => a.email.compareTo(b.email),
                      semanticsLabel: "Email",
                    ),
                  ],
                ),
              ],
            ),
          ),
          LdText.h("Visual density"),
          ldSpacerM,
          LdSwitch<LdTableDensity>(
            children: const {
              LdTableDensity.relaxed: Text("Relaxed"),
              LdTableDensity.normal: Text("Normal"),
              LdTableDensity.compact: Text("Compact"),
              LdTableDensity.squeezed: Text("Squeezed"),
            },
            value: _density,
            onChanged: (p0) {
              setState(() {
                _density = p0;
              });
            },
          ),
          ldSpacerM,
          LdText.h("Selected items:"),
          ldSpacerM,
          Wrap(spacing: 8, children: selectedPeople.map((person) => LdTag(child: Text(person.name))).toList()),
        ],
      ),
    );
  }
}
