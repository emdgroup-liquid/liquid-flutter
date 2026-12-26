import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });
  tearDown(() {
    ldDisableAnimations = false;
  });

  group('LdMonkeyShell Tests', () {
    group('Repository Initialization', () {
      testWidgets('initializes repository via modelBuilder', (WidgetTester tester) async {
        var modelCreated = false;
        final model = createTestModel();
        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) {
              modelCreated = true;
              return model;
            },
            filtersBuilder: (_) async => [],
            sortOptionsBuilder: (_) async => [],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        // Use bounded pumps to avoid timeout from continuous list-refresh scheduling.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(modelCreated, isTrue);
      });

      testWidgets('applies query parameters to repository filters', (WidgetTester tester) async {
        final filter = LdFilterBool<TestItem, int>(
          name: 'active',
          label: (context) => 'Active',
          icon: (context) => const Icon(Icons.check),
        );

        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) => createTestModel(),
            filtersBuilder: (_) async => [filter],
            sortOptionsBuilder: (_) async => [],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        // Navigate with filter query param
        router.go('/test?active-item=true');

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        await pumpPastSubmitMountDelay(tester);

        // The filter state should reflect the query parameter
        final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
        final sortAndFilterState = ctx.read<LdMonkeySortAndFilterState<TestItem, int>>();
        final activeFilter = sortAndFilterState.filters.firstWhere((f) => f.name == 'active');
        expect(activeFilter.isOn, isTrue);
      });

      testWidgets('seeds initially-on filters into query when absent', (WidgetTester tester) async {
        final filter = LdFilterBool<TestItem, int>(
          name: 'active',
          label: (context) => 'Active',
          icon: (context) => const Icon(Icons.check),
          isOn: true,
        );

        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) => createTestModel(),
            filtersBuilder: (_) async => [filter],
            sortOptionsBuilder: (_) async => [],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        await pumpPastSubmitMountDelay(tester);

        final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
        final sortAndFilterState = ctx.read<LdMonkeySortAndFilterState<TestItem, int>>();
        final activeFilter = sortAndFilterState.filters.firstWhere((f) => f.name == 'active');
        expect(activeFilter.isOn, isTrue);
        expect(
          router.state.uri.queryParameters[routeConfig.filterQueryKey('active')],
          isNotNull,
        );
      });

      testWidgets('cleared default filter stays off', (WidgetTester tester) async {
        final filter = LdFilterBool<TestItem, int>(
          name: 'active',
          label: (context) => 'Active',
          icon: (context) => const Icon(Icons.check),
          isOn: true,
        );

        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) => createTestModel(),
            filtersBuilder: (_) async => [filter],
            sortOptionsBuilder: (_) async => [],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        await pumpPastSubmitMountDelay(tester);

        final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
        final active = ctx
            .read<LdMonkeySortAndFilterState<TestItem, int>>()
            .filters
            .firstWhere((f) => f.name == 'active');
        expect(active.isOn, isTrue);

        LdMonkeySortAndFilterState.updateFilter(
          ctx,
          active.copyWith(isOn: false),
        );
        await tester.pumpAndSettle();
        // Filter changes are applied through zero-duration timers, which
        // pumpAndSettle does not flush on its own.
        await tester.pump(Duration.zero);

        final afterClear = ctx
            .read<LdMonkeySortAndFilterState<TestItem, int>>()
            .filters
            .firstWhere((f) => f.name == 'active');
        expect(afterClear.isOn, isFalse);
        expect(
          router.state.uri.queryParameters.containsKey(routeConfig.filterQueryKey('active')),
          isFalse,
        );
      });

      testWidgets('seeds initially-on sort into query when absent', (WidgetTester tester) async {
        final sort = LdSortOption<TestItem, int>(
          name: 'name',
          label: (context) => 'Name',
          icon: (context) => const Icon(Icons.sort),
          isOn: true,
        );

        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) => createTestModel(),
            filtersBuilder: (_) async => [],
            sortOptionsBuilder: (_) async => [sort],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        await pumpPastSubmitMountDelay(tester);

        final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
        final sortAndFilterState = ctx.read<LdMonkeySortAndFilterState<TestItem, int>>();
        expect(sortAndFilterState.activeSortOptions.single.name, equals('name'));
        expect(
          router.state.uri.queryParameters[routeConfig.sortQueryKey],
          equals('name-asc'),
        );
      });

      testWidgets('calls initWithSelection when selected items exist', (WidgetTester tester) async {
        var initWithSelectionCalled = false;

        final itemRouteConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');
        final router = GoRouter(
          initialLocation: '/test/1',
          routes: [
            ...buildMonkeyRoutes<TestItem, int>(
              masterPath: '/test',
              routeConfig: itemRouteConfig,
              modelBuilder: (context, state) => createTestModel(
                getOffsetById: (id, {filters, sortOptions}) async {
                  initWithSelectionCalled = true;
                  return 0;
                },
              ),
              filtersBuilder: (_) async => [],
              sortOptionsBuilder: (_) async => [],
              actions: const [],
              detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
                builder: (context, items) =>
                    items.map((item) => Text(item.value.toString())).toList(),
              ),
              masterPage: const SizedBox(),
            ),
          ],
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        // Use pump with duration instead of pumpAndSettle to avoid timeout
        // from continuous list-refresh scheduling.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(initWithSelectionCalled, isTrue);
      });

      testWidgets('fetches list page when no selected items', (WidgetTester tester) async {
        var fetchListCalled = 0;

        final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');
        final router = GoRouter(
          initialLocation: '/test',
          routes: buildMonkeyRoutes<TestItem, int>(
            masterPath: '/test',
            routeConfig: routeConfig,
            modelBuilder: (context, state) {
              final items = [
                TestItem(1, 'Item 1', 10),
                TestItem(2, 'Item 2', 20),
              ];
              return LdCallbackModel<TestItem, int, TestItem, TestItem>(
                fetchListWithParameters: (parameters) async {
                  fetchListCalled++;
                  final paginated = items.skip(parameters.offset).take(parameters.pageSize).toList();
                  return LdListPage<TestItem>(
                    newItems: paginated,
                    hasMore: parameters.offset + parameters.pageSize < items.length,
                    total: items.length,
                  );
                },
                getById: (context, id) async => items.firstWhere((item) => item.id == id),
              );
            },
            filtersBuilder: (_) async => [],
            sortOptionsBuilder: (_) async => [],
            actions: const [],
            masterPage: const SizedBox(),
            detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
              builder: (context, items) =>
                  items.map((item) => Text(item.value.toString())).toList(),
            ),
          ),
        );

        await tester.pumpWidget(
          LdThemeProvider(
            child: MaterialApp.router(
              localizationsDelegates: const [
                ...liquidLocalizationsDelegates,
              ],
              routerConfig: router,
            ),
          ),
        );

        // Use pump with duration instead of pumpAndSettle to avoid timeout
        // from continuous list-refresh scheduling.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        // The list controller should have fetched a page and exposed its items.
        final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
        final controller = LdListController.of<TestItem, int>(ctx);
        expect(fetchListCalled, greaterThan(0));
        expect(controller.itemsMap, isNotEmpty);
      });
    });
  });
}
