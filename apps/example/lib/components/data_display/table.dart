import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_emd_theme/liquid_flutter_emd_theme.dart';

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
];

class TableDemo extends StatefulWidget {
  const TableDemo({super.key});

  @override
  State<TableDemo> createState() => _TableDemoState();
}

class _TableDemoState extends State<TableDemo> {
  LdTableDensity _density = LdTableDensity.normal;

  Set<String> _selectedIds = {};

  @override
  Widget build(BuildContext context) {
    final selectedPeople =
        people.where((person) => _selectedIds.contains(person.id)).toList();

    return ComponentPage(
      path: "lib/components/data_display/table.dart",
      title: "LdDataTable",
      demo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LdCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      LdButton(
                        leading: const Icon(LdIcons.filter),
                        size: LdSize.m,
                        onPressed: () {},
                        child: const Text("Filter"),
                      ),
                    ],
                  ),
                ),
                LdDataTable<_Person, String>.fromList(
                  selectedIds: _selectedIds,
                  density: _density,
                  rows: people,
                  onSelectionChange: (selectedIds) {
                    setState(() {
                      _selectedIds = selectedIds;
                    });
                  },
                  columns: [
                    LdDataTableColumn<_Person>(
                      name: "name",
                      header: (context) => const Text("Name"),
                      cell: (context, row) => Text(row.name),
                      comparator: (a, b) => a.name.compareTo(b.name),
                      semanticsLabel: "Name",
                    ),
                    LdDataTableColumn<_Person>(
                      name: "age",
                      header: (context) => const Text("Age"),
                      cell: (context, row) => Text(row.age.toString()),
                      comparator: (a, b) => a.age.compareTo(b.age),
                      semanticsLabel: "Age",
                    ),
                    LdDataTableColumn<_Person>(
                      name: "email",
                      header: (context) => const Text("Email"),
                      cell: (context, row) => Text(row.email),
                      comparator: (a, b) => a.email.compareTo(b.email),
                      semanticsLabel: "Email",
                    ),
                  ],
                ),
              ],
            ),
          ),
          ldSpacerL,
          LdText.h(
            "Visual density",
          ),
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
          LdText.h(
            "Selected items:",
          ),
          ldSpacerM,
          Wrap(
            spacing: 8,
            children: selectedPeople
                .map((person) => LdTag(child: Text(person.name)))
                .toList(),
          )
        ],
      ),
    );
  }
}
