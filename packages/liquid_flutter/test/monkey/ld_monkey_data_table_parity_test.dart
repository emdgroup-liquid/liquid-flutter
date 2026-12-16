import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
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
}) {
  return LdSortOption<TestItem, int>(
    name: name,
    label: (context) => name,
    icon: (context) => const Icon(Icons.sort),
    isOn: isOn,
    direction: direction,
    supportsReorder: supportsReorder,
  );
}

List<TestItem> _items([int count = 3]) {
  return [for (var index = 1; index <= count; index++) createTestItem(index)];
}

/// A bare action that renders a labelled ghost button, so a test can press it.
LdMonkeyBareChildAction<TestItem, int> _action({
  required String label,
  required LdMonkeyActionLocation location,
  int minSelectionCount = 0,
  Set<ShortcutActivator> shortcuts = const {},
  required void Function(LdMonkeyActionContext<TestItem, int> ctx) onTrigger,
}) {
  return LdMonkeyBareChildAction<TestItem, int>(
    visibility: {LdMonkeyActionVisibility(location: location, minSelectionCount: minSelectionCount)},
    shortcutActivators: shortcuts,
    builder: (ctx, trigger) => LdButton.ghost(onPressed: trigger, child: Text(label)),
    onTrigger: (ctx) async => onTrigger(ctx),
  );
}

Widget _masterPage({
  required LdListController<TestItem, int> repository,
  required TestSortAndFilterState<TestItem, int> shellState,
  LdMonkeyEffectiveLayoutMode layoutMode = LdMonkeyEffectiveLayoutMode.master,
  List<LdMonkeyAction<TestItem, int>> actions = const [],
  LdDataTableRowActions<TestItem>? rowActions,
  LdDataTableRowContextMenuBuilder<TestItem>? contextMenuBuilder,
}) {
  return wrapMonkeyMasterPage(
    repository: repository,
    shellState: shellState,
    layoutMode: layoutMode,
    actions: actions,
    child: LdMonkeyMasterPage<TestItem, int>(
      buildList: (context, repository) => LdMonkeyDataTable<TestItem, int>(
        columns: _columns(),
        layout: LdDataTableLayout.table,
        rowActions: rowActions,
        rowContextMenuBuilder: contextMenuBuilder,
      ),
    ),
  );
}

/// The focus node of the row's touchable surface, the way clicking would focus it.
FocusNode _rowNode(WidgetTester tester, int id) {
  final surface = tester.widget<LdTouchableSurface>(find.byKey(ValueKey('ld-data-table-row-$id')));
  return surface.focusNode!;
}

Future<void> _focusRow(WidgetTester tester, int id) async {
  _rowNode(tester, id).requestFocus();
  await tester.pumpAndSettle();
}

Future<void> _pressModifierWith(WidgetTester tester, LogicalKeyboardKey modifier, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

/// A model whose list fetches are counted, to observe a shell-driven refresh.
class _FetchSpy {
  _FetchSpy(this.items);

  final List<TestItem> items;
  int calls = 0;

  late final LdCallbackModel<TestItem, int, TestItem, TestItem> model =
      LdCallbackModel<TestItem, int, TestItem, TestItem>(
        fetchListWithParameters: (parameters) async {
          calls++;
          final end = parameters.offset + parameters.pageSize;
          final cappedEnd = end < items.length ? end : items.length;
          return LdListPage<TestItem>(
            newItems: items.sublist(parameters.offset, cappedEnd),
            hasMore: cappedEnd < items.length,
            total: items.length,
          );
        },
        getById: (context, id) async => items.firstWhere((item) => item.id == id),
        initialItems: items,
      );
}

/// A master page for a full Monkey route mount.
///
/// Optionally mounts a focus target wired to the shell's search focus node, so
/// a test can observe Cmd+F reaching the shell handler.
Widget _routedMasterPage({Key? searchFocusKey}) {
  return Builder(
    builder: (context) {
      final search = context.read<LdMonkeySearchFocusNode>();
      return Column(
        children: [
          if (searchFocusKey != null)
            Focus(key: searchFocusKey, focusNode: search.focusNode, child: const SizedBox(height: 1)),
          Expanded(
            child: LdMonkeyMasterPage<TestItem, int>(
              buildList: (context, repository) =>
                  LdMonkeyDataTable<TestItem, int>(columns: _columns(), layout: LdDataTableLayout.table),
            ),
          ),
        ],
      );
    },
  );
}

/// Mounts a full Monkey route tree (shell included) with [masterPage].
Future<void> _pumpRoutedTable(
  WidgetTester tester, {
  required LdModel<TestItem, int, Object?, Object?> model,
  required Widget masterPage,
}) async {
  final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');
  final router = GoRouter(
    routes: buildMonkeyRoutes<TestItem, int>(
      masterPath: '/t',
      routeConfig: routeConfig,
      masterPage: masterPage,
      detailPage: const Text('Detail'),
      modelBuilder: (context, state) => model,
      filtersBuilder: (_) async => [],
      sortOptionsBuilder: (_) async => [_sortOption('name')],
      actions: const [],
      layoutMode: LdMonkeyLayoutMode.neverSideBySide,
    ),
    initialLocation: '/t',
  );

  await tester.pumpWidget(
    LdThemeProvider(
      child: MaterialApp.router(localizationsDelegates: liquidLocalizationsDelegates, routerConfig: router),
    ),
  );
  await pumpPastSubmitMountDelay(tester);
}

void main() {
  group('LdMonkeyDataTable context menu', () {
    testWidgets('rows attach the Monkey context menu scoped to the clicked row', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>();
      final reported = <Set<int>>[];
      final actions = [
        _action(
          label: 'Archive',
          location: LdMonkeyActionLocation.context,
          onTrigger: (ctx) => reported.add(ctx.selectedIds),
        ),
      ];

      await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState, actions: actions));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('ld-data-table-row-2')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      expect(find.text('Archive'), findsOneWidget);

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      // The action ran against the clicked row, not against the (empty) list
      // selection, and it did not write a selection to the URL state.
      expect(reported, [
        {2},
      ]);
      expect(shellState.currentSelection, isEmpty);
    });

    testWidgets('a multi-selection keeps the whole selection as the action scope', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>()
        ..updateSelection(MockBuildContext(), {1, 2})
        ..updateShowSelectionControls(MockBuildContext(), true);
      final reported = <Set<int>>[];
      final actions = [
        _action(
          label: 'Archive',
          location: LdMonkeyActionLocation.context,
          onTrigger: (ctx) => reported.add(ctx.selectedIds),
        ),
      ];

      await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState, actions: actions));
      await tester.pumpAndSettle();

      // Clicking a row that is part of the selection keeps the multi-selection.
      await tester.tap(find.byKey(const ValueKey('ld-data-table-row-2')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      expect(reported, [
        {1, 2},
      ]);
    });

    testWidgets('a row outside a multi-selection has no context menu', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>()
        ..updateSelection(MockBuildContext(), {1, 2})
        ..updateShowSelectionControls(MockBuildContext(), true);
      final actions = [_action(label: 'Archive', location: LdMonkeyActionLocation.context, onTrigger: (ctx) {})];

      await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState, actions: actions));
      await tester.pumpAndSettle();

      // Row three is not part of the selection, so its menu stays disabled.
      await tester.tap(find.byKey(const ValueKey('ld-data-table-row-3')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      expect(find.text('Archive'), findsNothing);
    });
    testWidgets('a caller-provided row wrapper is kept inside the Monkey menu', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>();
      final reported = <Set<int>>[];

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: shellState,
          actions: [
            _action(
              label: 'Archive',
              location: LdMonkeyActionLocation.context,
              onTrigger: (ctx) => reported.add(ctx.selectedIds),
            ),
          ],
          contextMenuBuilder: (context, row, child) =>
              KeyedSubtree(key: ValueKey('caller-wrapper-${row.id}'), child: child),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('caller-wrapper-2')), findsOneWidget);

      // The Monkey menu keeps the trigger even with a caller wrapper present.
      await tester.tap(find.byKey(const ValueKey('ld-data-table-row-2')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      expect(reported, [
        {2},
      ]);
    });
  });

  group('LdMonkeyDataTable shortcuts', () {
    testWidgets('per-item action shortcuts fire while a table row has focus', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>();
      var fired = 0;

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: shellState,
          actions: [
            _action(
              label: 'Edit',
              location: LdMonkeyActionLocation.masterAppBar,
              shortcuts: const {SingleActivator(LogicalKeyboardKey.keyE, meta: true)},
              onTrigger: (ctx) => fired++,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // The shortcut only applies while a row is focused, like the list.
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyE);
      expect(fired, 0);

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyE);
      await tester.pumpAndSettle();

      expect(fired, 1);
    });

    testWidgets('Cmd+A selects every loaded row into Monkey selection', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>()..updateShowSelectionControls(MockBuildContext(), true);

      await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();

      expect(shellState.currentSelection, {1, 2, 3});
      expect(shellState.currentShowSelectionControls, isTrue);
      expect(_rowNode(tester, 2).hasPrimaryFocus, isTrue);
    });

    testWidgets('Ctrl+A selects every loaded row as well', (tester) async {
      final repository = createTestListController(initialItems: _items());
      final shellState = TestSortAndFilterState<TestItem, int>()..updateShowSelectionControls(MockBuildContext(), true);

      await tester.pumpWidget(_masterPage(repository: repository, shellState: shellState));
      await tester.pumpAndSettle();

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();

      expect(shellState.currentSelection, {1, 2, 3});
    });

    testWidgets('Cmd+R refreshes through the shell while a table row has focus', (tester) async {
      final fetchSpy = _FetchSpy(_items(12));

      await _pumpRoutedTable(tester, model: fetchSpy.model, masterPage: _routedMasterPage());
      final before = fetchSpy.calls;

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyR);
      await tester.pumpAndSettle();

      expect(fetchSpy.calls, greaterThan(before));
    });

    testWidgets('Cmd+F focuses the shell search target while a table row has focus', (tester) async {
      const searchKey = ValueKey('parity-search-target');

      await _pumpRoutedTable(
        tester,
        model: _FetchSpy(_items()).model,
        masterPage: _routedMasterPage(searchFocusKey: searchKey),
      );

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyF);
      await tester.pump();

      final searchTarget = tester.widget<Focus>(find.byKey(searchKey));
      expect(searchTarget.focusNode!.hasPrimaryFocus, isTrue);
    });
  });

  group('LdMonkeyDataTable forward affordance', () {
    testWidgets('master layout shows it on every row next to caller actions', (tester) async {
      final repository = createTestListController(initialItems: _items());

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: TestSortAndFilterState<TestItem, int>(),
          layoutMode: LdMonkeyEffectiveLayoutMode.master,
          rowActions: (context, row) => [Icon(LucideIcons.star, key: ValueKey('caller-action-${row.id}'))],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdListDefaultTrailingForward), findsNWidgets(3));
      expect(find.byKey(const ValueKey('caller-action-1')), findsOneWidget);
    });

    testWidgets('detail layout shows it as well', (tester) async {
      final repository = createTestListController(initialItems: _items());

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: TestSortAndFilterState<TestItem, int>(),
          layoutMode: LdMonkeyEffectiveLayoutMode.detail,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdListDefaultTrailingForward), findsNWidgets(3));
    });

    testWidgets('side-by-side layout does not show it', (tester) async {
      final repository = createTestListController(initialItems: _items());

      await tester.pumpWidget(
        _masterPage(
          repository: repository,
          shellState: TestSortAndFilterState<TestItem, int>(),
          layoutMode: LdMonkeyEffectiveLayoutMode.sideBySide,
          rowActions: (context, row) => [Icon(LucideIcons.star, key: ValueKey('caller-action-${row.id}'))],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdListDefaultTrailingForward), findsNothing);
      // Caller actions survive the composition either way.
      expect(find.byKey(const ValueKey('caller-action-1')), findsOneWidget);
    });
  });

  group('LdMonkeyDataTable reorder', () {
    Finder grip(int id) => find.byKey(ValueKey('ld-data-table-reorder-grip-$id'));

    /// Drops just inside the top edge of the grip of [overId], which is the
    /// insertion point directly above that Row.
    Offset aboveRow(WidgetTester tester, int overId) {
      final rect = tester.getRect(grip(overId));
      return Offset(rect.center.dx, rect.top + 2);
    }

    LdListController<TestItem, int> reorderableController(List<(int id, int from, int to)> calls) {
      return createTestListController(
        initialItems: _items(),
        reorderItem: (context, item, from, to, sortOption) async {
          calls.add((item.id, from, to));
          return item;
        },
      );
    }

    TestSortAndFilterState<TestItem, int> reorderState({bool supportsReorder = true}) {
      return TestSortAndFilterState<TestItem, int>(
        sortOptions: [_sortOption('name', isOn: true, supportsReorder: supportsReorder)],
      )..updateShowSelectionControls(MockBuildContext(), true);
    }

    testWidgets('the grip appears when the active sort and model support reordering', (tester) async {
      final calls = <(int id, int from, int to)>[];

      await tester.pumpWidget(_masterPage(repository: reorderableController(calls), shellState: reorderState()));
      await tester.pumpAndSettle();

      expect(grip(1), findsOneWidget);
      expect(grip(2), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-data-table-reorder-header')), findsOneWidget);
    });

    testWidgets('a drag forwards global from and to indices to the controller', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final repository = reorderableController(calls);

      await tester.pumpWidget(_masterPage(repository: repository, shellState: reorderState()));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(tester.getCenter(grip(1)));
      await tester.pump();
      await gesture.moveTo(aboveRow(tester, 3));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // Flush the controller's reveal timer for the moved row.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(calls, [(1, 0, 2)]);
      expect(repository.getItemIndexById(1), 2);
    });

    testWidgets('a failed reorder rolls back the optimistic order', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final repository = createTestListController(
        initialItems: _items(),
        reorderItem: (context, item, from, to, sortOption) async {
          calls.add((item.id, from, to));
          throw Exception('Reorder rejected');
        },
      );

      await tester.pumpWidget(_masterPage(repository: repository, shellState: reorderState()));
      await tester.pumpAndSettle();
      expect(repository.getItemIndexById(1), 0);

      final gesture = await tester.startGesture(tester.getCenter(grip(1)));
      await tester.pump();
      await gesture.moveTo(aboveRow(tester, 3));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // Flush the controller's reveal timer for the moved row.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(calls, [(1, 0, 2)]);
      expect(repository.getItemIndexById(1), 0, reason: 'a rejected persist must undo the optimistic move');

      // Let the error notification expire so no test timer stays pending.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });

    testWidgets('no grip without an active sort', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final shellState = TestSortAndFilterState<TestItem, int>(
        sortOptions: [_sortOption('name', supportsReorder: true)],
      )..updateShowSelectionControls(MockBuildContext(), true);

      await tester.pumpWidget(_masterPage(repository: reorderableController(calls), shellState: shellState));
      await tester.pumpAndSettle();

      expect(grip(1), findsNothing);
    });

    testWidgets('no grip when the active sort does not support reordering', (tester) async {
      final calls = <(int id, int from, int to)>[];

      await tester.pumpWidget(
        _masterPage(repository: reorderableController(calls), shellState: reorderState(supportsReorder: false)),
      );
      await tester.pumpAndSettle();

      expect(grip(1), findsNothing);
    });

    testWidgets('no grip when the model does not support reordering', (tester) async {
      await tester.pumpWidget(
        _masterPage(
          repository: createTestListController(initialItems: _items()),
          shellState: reorderState(),
        ),
      );
      await tester.pumpAndSettle();

      expect(grip(1), findsNothing);
    });

    testWidgets('no grip while more than one row is selected', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final shellState = reorderState()
        ..updateSelection(MockBuildContext(), {1, 2})
        ..updateShowSelectionControls(MockBuildContext(), true);

      await tester.pumpWidget(_masterPage(repository: reorderableController(calls), shellState: shellState));
      await tester.pumpAndSettle();

      expect(grip(1), findsNothing);
    });
  });
}
