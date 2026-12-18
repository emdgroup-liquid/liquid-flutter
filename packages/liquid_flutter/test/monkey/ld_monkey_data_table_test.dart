import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

List<LdDataTableColumn<TestItem>> _columns() {
  return [
    LdDataTableColumn<TestItem>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      sortKey: 'name',
      semanticsLabel: 'Name',
    ),
    LdDataTableColumn<TestItem>(
      name: 'value',
      header: (context) => const Text('Value'),
      cell: (context, row) => Text('${row.value}'),
      sortKey: 'value',
      semanticsLabel: 'Value',
    ),
  ];
}

LdSortOption<TestItem, int> _sortOption(
  String name, {
  bool isOn = false,
  LdSortOptionDirection direction = LdSortOptionDirection.asc,
  bool supportsReorder = false,
  LdAffectedByUpdate<TestItem>? affectedByUpdate,
}) {
  return LdSortOption<TestItem, int>(
    name: name,
    label: (context) => name,
    icon: (context) => const Icon(Icons.sort),
    isOn: isOn,
    direction: direction,
    supportsReorder: supportsReorder,
    affectedByUpdate: affectedByUpdate,
  );
}

List<TestItem> _items([int count = 3]) {
  return [for (var index = 1; index <= count; index++) createTestItem(index)];
}

Widget _masterPage({
  required LdListController<TestItem, int> repository,
  required TestSortAndFilterState<TestItem, int> shellState,
  LdDataTableLayout layout = LdDataTableLayout.table,
  LdMonkeyInteractionMode? interactionMode,
}) {
  Widget page = LdMonkeyMasterPage<TestItem, int>(
    buildList: (context, repository) => LdMonkeyDataTable<TestItem, int>(columns: _columns(), layout: layout),
  );

  if (interactionMode != null) {
    page = Provider<LdMonkeyInteractionMode>.value(value: interactionMode, child: page);
  }

  return wrapMonkeyMasterPage(repository: repository, shellState: shellState, child: page);
}

/// Whether the selection control of [id] is checked.
bool _rowSelected(WidgetTester tester, int id) {
  return tester.widget<LdCheckbox>(find.byKey(ValueKey('ld-data-table-select-$id'))).checked ?? false;
}

/// The icon rendered by the sortable header of [column].
IconData? _sortIcon(WidgetTester tester, String column) {
  final icon = tester.widget<Icon>(
    find.descendant(of: find.byKey(ValueKey('ld-data-table-sort-$column')), matching: find.byType(Icon)).first,
  );
  return icon.icon;
}

void main() {
  group('LdMonkeyDataTable', () {
    testWidgets('renders the declared columns and the controller rows', (tester) async {
      final repository = createTestListController(
        initialItems: [
          createTestItem(1, name: 'Alice'),
          createTestItem(2, name: 'Bob'),
        ],
      );

      await tester.pumpWidget(_masterPage(repository: repository, shellState: TestSortAndFilterState<TestItem, int>()));
      await tester.pumpAndSettle();

      expect(find.byType(LdDataTable<TestItem, int>), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Value'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
    });

    testWidgets('renders compact rows when the layout is auto on mobile', (tester) async {
      final repository = createTestListController(initialItems: _items(2));

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: TestSortAndFilterState<TestItem, int>(),
          layout: LdDataTableLayout.cards,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdDataTable<TestItem, int>), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-data-table-row-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-data-table-row-2')), findsOneWidget);
    });

    group('selection', () {
      testWidgets('reflects the Monkey selection', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>()
          ..updateSelection(MockBuildContext(), {1})
          ..updateShowSelectionControls(MockBuildContext(), true);

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        expect(_rowSelected(tester, 1), isTrue);
        expect(_rowSelected(tester, 2), isFalse);
        expect(_rowSelected(tester, 3), isFalse);
      });

      testWidgets('reports a toggled row back to Monkey selection', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>()
          ..updateSelection(MockBuildContext(), {1})
          ..updateShowSelectionControls(MockBuildContext(), true);

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-select-2')));
        await tester.pumpAndSettle();

        expect(shellState.currentSelection, {1, 2});
        expect(shellState.currentShowSelectionControls, isTrue);
        expect(_rowSelected(tester, 2), isTrue);
      });

      testWidgets('a deselection removes the row from Monkey selection', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>()
          ..updateSelection(MockBuildContext(), {1, 2})
          ..updateShowSelectionControls(MockBuildContext(), true);

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-select-2')));
        await tester.pumpAndSettle();

        expect(shellState.currentSelection, {1});
        expect(_rowSelected(tester, 2), isFalse);
      });

      testWidgets('select-all selects every loaded row', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>()
          ..updateShowSelectionControls(MockBuildContext(), true);

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-select-all')));
        await tester.pumpAndSettle();

        expect(shellState.currentSelection, {1, 2, 3});
        expect(shellState.currentShowSelectionControls, isTrue);
        expect(_rowSelected(tester, 1), isTrue);
        expect(_rowSelected(tester, 3), isTrue);
      });
    });

    group('sort', () {
      testWidgets('reflects the active Monkey sort and maps changes back to the declared option', (tester) async {
        final repository = createTestListController(initialItems: _items());
        bool predicate(TestItem? before, TestItem? after) => true;
        final shellState = TestSortAndFilterState<TestItem, int>(
          sortOptions: [
            _sortOption('name', supportsReorder: true, affectedByUpdate: predicate),
            _sortOption('value', isOn: true, direction: LdSortOptionDirection.desc),
          ],
        );

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        // The declared active sort drives the controlled header indicators.
        expect(_sortIcon(tester, 'value'), LucideIcons.arrowDown);
        expect(_sortIcon(tester, 'name'), LucideIcons.arrowUpDown);

        await tester.tap(find.byKey(const ValueKey('ld-data-table-sort-name')));
        await tester.pumpAndSettle();

        final updated = shellState.state.sortOptions;
        final name = updated.firstWhere((option) => option.name == 'name');
        final value = updated.firstWhere((option) => option.name == 'value');

        expect(name.isOn, isTrue);
        expect(name.direction, LdSortOptionDirection.asc);
        // Declared metadata survives the mapping.
        expect(name.supportsReorder, isTrue);
        expect(identical(name.affectedByUpdate, predicate), isTrue);
        expect(value.isOn, isFalse);

        expect(_sortIcon(tester, 'name'), LucideIcons.arrowUp);
      });

      testWidgets('the third header activation clears the declared Monkey sort', (tester) async {
        final repository = createTestListController(initialItems: _items());
        bool predicate(TestItem? before, TestItem? after) => true;
        final shellState = TestSortAndFilterState<TestItem, int>(
          sortOptions: [
            _sortOption('name'),
            _sortOption(
              'value',
              isOn: true,
              direction: LdSortOptionDirection.desc,
              supportsReorder: true,
              affectedByUpdate: predicate,
            ),
          ],
        );

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();
        expect(_sortIcon(tester, 'value'), LucideIcons.arrowDown);

        // The table cycles active -> unsorted, which must clear the declared
        // option rather than collide with a column name.
        await tester.tap(find.byKey(const ValueKey('ld-data-table-sort-value')));
        await tester.pumpAndSettle();

        final updated = shellState.state.sortOptions;
        expect(updated.every((option) => !option.isOn), isTrue);
        final value = updated.firstWhere((option) => option.name == 'value');
        expect(value.supportsReorder, isTrue);
        expect(identical(value.affectedByUpdate, predicate), isTrue);
        expect(_sortIcon(tester, 'value'), LucideIcons.arrowUpDown);
      });

      testWidgets('restores the controlled sort after a remount', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>(
          sortOptions: [
            _sortOption('name', isOn: true, direction: LdSortOptionDirection.desc),
            _sortOption('value'),
          ],
        );

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();
        expect(_sortIcon(tester, 'name'), LucideIcons.arrowDown);

        // A remount (reload / navigation) keeps the Monkey sort state.
        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        expect(_sortIcon(tester, 'name'), LucideIcons.arrowDown);
        expect(_sortIcon(tester, 'value'), LucideIcons.arrowUpDown);
      });
    });

    group('row taps', () {
      testWidgets('browse mode updates viewing instead of selection', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>();

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-row-1')));
        await tester.pumpAndSettle();

        expect(shellState.currentViewing, {1});
        expect(shellState.currentSelection, isEmpty);
        expect(shellState.currentShowSelectionControls, isFalse);
      });

      testWidgets('pick mode updates selection and shows selection controls', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>();

        await tester.pumpWidget(
          _masterPage(repository: repository, shellState: shellState, interactionMode: LdMonkeyInteractionMode.pick),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-row-2')));
        await tester.pumpAndSettle();

        expect(shellState.currentSelection, {2});
        expect(shellState.currentShowSelectionControls, isTrue);
        expect(shellState.currentViewing, isEmpty);
      });

      testWidgets('a visible selection control makes a row tap select', (tester) async {
        final repository = createTestListController(initialItems: _items());
        final shellState = TestSortAndFilterState<TestItem, int>()
          ..updateShowSelectionControls(MockBuildContext(), true);

        await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ld-data-table-row-3')));
        await tester.pumpAndSettle();

        expect(shellState.currentSelection, {3});
        expect(shellState.currentViewing, isEmpty);
      });
    });

    group('pagination', () {
      testWidgets('forces scroll pagination and never puts a page in the URL', (tester) async {
        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');
        final routes = buildMonkeyRoutes<TestItem, int>(
          masterPath: '/t',
          routeConfig: routeConfig,
          masterPage: LdMonkeyMasterPage<TestItem, int>(
            buildList: (context, repository) =>
                LdMonkeyDataTable<TestItem, int>(columns: _columns(), layout: LdDataTableLayout.table),
          ),
          detailPage: const Text('Detail'),
          modelBuilder: (context, state) => createTestModel(initialItems: _items(12)),
          filtersBuilder: (_) async => [],
          sortOptionsBuilder: (_) async => [_sortOption('name')],
          actions: const [],
          layoutMode: LdMonkeyLayoutMode.neverSideBySide,
        );

        final router = GoRouter(routes: routes, initialLocation: '/t');

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(localizationsDelegates: liquidLocalizationsDelegates, routerConfig: router),
          ),
        );
        await pumpPastSubmitMountDelay(tester);

        Uri uri() => router.routeInformationProvider.value.uri;

        expect(find.byType(LdDataTable<TestItem, int>), findsOneWidget);
        expect(uri().queryParameters.containsKey('page'), isFalse);
        expect(find.byKey(const ValueKey('ld-data-table-next-page')), findsNothing);

        // Sorting updates the Monkey URL and still never introduces a page.
        await tester.tap(find.byKey(const ValueKey('ld-data-table-sort-name')));
        await tester.pumpAndSettle();

        expect(uri().queryParameters[routeConfig.sortQueryKey], 'name-asc');
        expect(uri().queryParameters.containsKey('page'), isFalse);
        expect(find.byKey(const ValueKey('ld-data-table-next-page')), findsNothing);

        // Flush the list filter adapter's deferred sort refresh timers.
        for (var index = 0; index < 5; index++) {
          await tester.pump(Duration.zero);
        }
        await tester.pumpAndSettle();
      });
    });

    test('the pure Data Table library has no Monkey imports', () {
      final directory = Directory('lib/src/table');
      expect(directory.existsSync(), isTrue);

      for (final entity in directory.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        expect(source.contains('src/monkey'), isFalse, reason: '${entity.path} must not import the Monkey library.');
      }
    });
  });
}
