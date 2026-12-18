import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name, this.quantity);

  @override
  final int id;
  final String name;
  final int quantity;
}

/// Deliberately not in alphabetical or numeric order, so a local sort has an
/// observable effect.
const _people = [_Person(1, 'Christina', 7), _Person(2, 'Alice', 3), _Person(3, 'Bob', 12)];

const _loadedOrder = ['Christina', 'Alice', 'Bob'];

List<LdDataTableColumn<_Person>> _columns({
  bool sortableName = true,
  bool sortableQuantity = true,
  int Function(_Person a, _Person b)? nameComparator,
}) {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      sortKey: sortableName ? 'person_name' : null,
      comparator: sortableName ? nameComparator ?? (a, b) => a.name.compareTo(b.name) : null,
      semanticsLabel: sortableName ? 'Name' : null,
    ),
    LdDataTableColumn<_Person>(
      name: 'quantity',
      header: (context) => const Text('Quantity'),
      cell: (context, row) => Text('${row.quantity}'),
      sortKey: sortableQuantity ? 'quantity' : null,
      comparator: sortableQuantity ? (a, b) => a.quantity.compareTo(b.quantity) : null,
      semanticsLabel: sortableQuantity ? 'Quantity' : null,
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap(Widget child, {LdPlatform platform = LdPlatform.macos, double width = 800, double height = 420}) {
  ldDisableAnimations = true;
  return MaterialApp(
    localizationsDelegates: const [LiquidLocalizations.delegate],
    home: Scaffold(
      body: LdThemeProvider(
        theme: LdTheme()..platform = platform,
        size: LdThemeSize.m,
        child: MediaQuery(
          data: MediaQueryData(size: Size(width, height)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      ),
    ),
  );
}

LdPaginator<_Person, int> _paginator() {
  return LdPaginator<_Person, int>.fromList(_people);
}

/// The names of the loaded rows ordered by their vertical position.
List<String> _visibleOrder(WidgetTester tester) {
  final entries = [for (final name in _loadedOrder) MapEntry(name, tester.getTopLeft(find.text(name)).dy)]
    ..sort((a, b) => a.value.compareTo(b.value));
  return [for (final entry in entries) entry.key];
}

LdSortOption<_Person, int> _sortOption({
  required LdSortOptionDirection direction,
  bool isOn = true,
  String name = 'person_name',
}) {
  return LdSortOption<_Person, int>(
    name: name,
    label: (context) => 'Name',
    icon: (context) => const Icon(LucideIcons.arrowUpDown),
    isOn: isOn,
    direction: direction,
  );
}

Finder _sortControl(String columnName) {
  return find.byKey(ValueKey('ld-data-table-sort-$columnName'));
}

void main() {
  group('LdDataTable sorting', () {
    testWidgets('cycles unsorted, ascending, descending and unsorted', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSortChange: reported.add)),
      );
      await tester.pumpAndSettle();

      Future<void> tapNameHeader() async {
        await tester.tap(find.text('Name'));
        await tester.pumpAndSettle();
      }

      await tapNameHeader();
      expect(reported, hasLength(1));
      expect(reported.last.isOn, isTrue);
      expect(reported.last.direction, LdSortOptionDirection.asc);
      expect(reported.last.name, 'person_name', reason: 'the wire name prefers the sortKey over the column name');

      await tapNameHeader();
      expect(reported, hasLength(2));
      expect(reported.last.isOn, isTrue);
      expect(reported.last.direction, LdSortOptionDirection.desc);

      await tapNameHeader();
      expect(reported, hasLength(3));
      expect(reported.last.isOn, isFalse, reason: 'the third activation returns to the unsorted state');

      await tapNameHeader();
      expect(reported, hasLength(4));
      expect(reported.last.isOn, isTrue);
      expect(reported.last.direction, LdSortOptionDirection.asc);
    });

    testWidgets('comparator-only columns report their column name as the sort name', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      final columns = [
        LdDataTableColumn<_Person>(
          name: 'person_name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
          comparator: (a, b) => a.name.compareTo(b.name),
          semanticsLabel: 'Name',
        ),
      ];

      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: columns, onSortChange: reported.add)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      expect(reported.single.name, 'person_name');
      expect(columns.single.sortName, 'person_name');
    });

    testWidgets('releasing a controlled sort keeps the last controlled state internally', (tester) async {
      final paginator = _paginator();
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.asc),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();

      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);
      expect(find.byIcon(LucideIcons.arrowUp), findsOneWidget);
    });

    testWidgets('only one column is active at a time', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSortChange: reported.add)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.arrowUp), findsOneWidget);
      expect(find.byIcon(LucideIcons.arrowUpDown), findsOneWidget);

      await tester.tap(find.text('Quantity'));
      await tester.pumpAndSettle();

      expect(reported.last.name, 'quantity');
      expect(reported.last.direction, LdSortOptionDirection.asc);
      // The previously active name column returned to its neutral affordance,
      // so exactly one ascending indicator remains, on Quantity.
      expect(find.byIcon(LucideIcons.arrowUp), findsOneWidget);
      expect(find.byIcon(LucideIcons.arrowUpDown), findsOneWidget);

      final quantityControl = _sortControl('quantity');
      final nameControl = _sortControl('name');
      expect(find.descendant(of: quantityControl, matching: find.byIcon(LucideIcons.arrowUp)), findsOneWidget);
      expect(find.descendant(of: nameControl, matching: find.byIcon(LucideIcons.arrowUpDown)), findsOneWidget);
    });

    testWidgets('reports the sort without sorting loaded rows when a callback is present', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSortChange: reported.add)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      expect(reported, hasLength(1));
      expect(
        _visibleOrder(tester),
        _loadedOrder,
        reason: 'a callback owns sorting, so loaded rows must keep their order',
      );
    });

    testWidgets('sorts loaded rows locally and restores the loaded order when unsorted', (tester) async {
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
      await tester.pumpAndSettle();

      expect(_visibleOrder(tester), _loadedOrder);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Christina', 'Bob', 'Alice']);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), _loadedOrder);
    });

    testWidgets('local sorting keeps equal rows in their loaded order', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(nameComparator: (a, b) => 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      expect(_visibleOrder(tester), _loadedOrder);
    });

    testWidgets('reflects a controlled sort and falls back to internal state', (tester) async {
      final paginator = _paginator();
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.asc),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);
      expect(find.byIcon(LucideIcons.arrowUp), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.desc),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Christina', 'Bob', 'Alice']);
      expect(find.byIcon(LucideIcons.arrowDown), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.asc, isOn: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), _loadedOrder, reason: 'a controlled option with isOn false is explicitly unsorted');

      // Dropping the controlled option makes the table own its sort state again.
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), _loadedOrder);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);
    });

    testWidgets('announces the active column and direction', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(label: 'Name', hint: 'Sort', isButton: true, hasTapAction: true),
        );

        await tester.tap(find.text('Name'));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(label: 'Name', value: 'ascending', isButton: true, hasTapAction: true),
        );

        await tester.tap(find.text('Name'));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(label: 'Name', value: 'descending', isButton: true, hasTapAction: true),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('header sort controls are keyboard activatable', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSortChange: reported.add)),
      );
      await tester.pumpAndSettle();

      // Tapping focuses the surface; Enter then activates it like a button.
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(reported, hasLength(2));
      expect(reported.last.direction, LdSortOptionDirection.desc);
    });

    testWidgets('non-sortable columns show no sort affordance', (tester) async {
      final reported = <LdSortOption<_Person, int>>[];
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(sortableName: false),
            onSortChange: reported.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_sortControl('name'), findsNothing);
      expect(_sortControl('quantity'), findsOneWidget);
      expect(find.byIcon(LucideIcons.arrowUp), findsNothing);
      expect(find.byIcon(LucideIcons.arrowUpDown), findsOneWidget);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(reported, isEmpty);

      // Nothing is sortable when no column declares a sort key or comparator.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(sortableName: false, sortableQuantity: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.arrowUpDown), findsNothing);
    });

    testWidgets('compact rows reflect the active sort', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.asc),
          ),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _sortOption(direction: LdSortOptionDirection.desc),
          ),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Christina', 'Bob', 'Alice']);
    });
  });
}
