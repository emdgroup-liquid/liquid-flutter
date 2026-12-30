import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

class _SearchItem with Identifiable<int> {
  _SearchItem(this.id, this.label);

  @override
  final int id;
  final String label;
}

final _searchItems = [
  _SearchItem(1, 'Apple pie'),
  _SearchItem(2, 'Banana bread'),
];

class _SearchRequest {
  _SearchRequest.fromParameters(FetchPageParameters<_SearchItem, int> parameters)
      : filters = parameters.filters,
        sortOptions = parameters.sortOptions,
        offset = parameters.offset,
        pageSize = parameters.pageSize,
        reason = parameters.reason;

  final Set<LdFilterOption<_SearchItem, int>> filters;
  final List<LdSortOption<_SearchItem, int>> sortOptions;
  final int offset;
  final int pageSize;
  final LdFetchReason reason;

  Set<String> get filterValues => filters.map((filter) => filter.serialize()).toSet();
  List<String> get sortValues => sortOptions.map((sort) => sort.serialize()).toList();
}

LdListPage<_SearchItem> _pageForRequest(List<_SearchItem> items, _SearchRequest request) {
  var filtered = items.toList();
  if (request.filters.isNotEmpty) {
    filtered = ldFuzzySearchFromFilters<_SearchItem, int>(
      items: filtered,
      filters: request.filters,
      searchText: (item) => item.label,
    );
  }
  if (request.sortOptions.isNotEmpty) {
    final descending = request.sortOptions.first.direction == LdSortOptionDirection.desc;
    filtered.sort((a, b) {
      final comparison = a.label.compareTo(b.label);
      return descending ? -comparison : comparison;
    });
  }
  final end = (request.offset + request.pageSize).clamp(0, filtered.length);
  return LdListPage<_SearchItem>(
    newItems: request.offset < filtered.length ? filtered.sublist(request.offset, end) : [],
    hasMore: end < filtered.length,
    total: filtered.length,
  );
}

Future<LdListPage<_SearchItem>> _defaultSearchFetch(
  List<_SearchItem> items,
  FetchPageParameters<_SearchItem, int> parameters,
) async {
  return _pageForRequest(items, _SearchRequest.fromParameters(parameters));
}

LdCallbackModel<_SearchItem, int, _SearchItem, _SearchItem> _createSearchModel({
  List<_SearchItem>? items,
  int pageSize = 10,
  Future<LdListPage<_SearchItem>> Function(
    List<_SearchItem> items,
    FetchPageParameters<_SearchItem, int> parameters,
  )? fetchList,
}) {
  final sourceItems = items ?? _searchItems;
  final itemsById = {for (final item in sourceItems) item.id: item};
  return LdCallbackModel.greedy<_SearchItem, int, _SearchItem, _SearchItem>(
    pageSize: pageSize,
    getById: (context, id) async => itemsById[id]!,
    fetchListWithParameters: (parameters) async {
      if (fetchList != null) {
        return fetchList(sourceItems, parameters);
      }
      return _defaultSearchFetch(sourceItems, parameters);
    },
  );
}

LdListController<_SearchItem, int> _createRepository({
  List<_SearchItem>? items,
  int pageSize = 10,
  Future<LdListPage<_SearchItem>> Function(
    List<_SearchItem> items,
    FetchPageParameters<_SearchItem, int> parameters,
  )? fetchList,
}) {
  return LdListController(
    _createSearchModel(items: items, pageSize: pageSize, fetchList: fetchList),
  );
}

LdFilterSearch<_SearchItem, int, String> _searchFilter({
  String searchText = '',
  bool isOn = false,
}) {
  return LdFilterSearch<_SearchItem, int, String>(
    name: 'search',
    label: (context) => 'Search',
    icon: (context) => const Icon(Icons.search),
    searchText: searchText,
    isOn: isOn,
  );
}

LdSortOption<_SearchItem, int> _nameSort({
  bool isOn = false,
  LdSortOptionDirection direction = LdSortOptionDirection.asc,
}) {
  return LdSortOption<_SearchItem, int>(
    name: 'name',
    label: (context) => 'Name',
    icon: (context) => const Icon(Icons.sort),
    isOn: isOn,
    direction: direction,
  );
}

LdEphemeralMonkeyController<_SearchItem, int> _createController({
  Set<LdFilterOption<_SearchItem, int>>? filters,
  List<LdSortOption<_SearchItem, int>>? sortOptions,
}) {
  return LdEphemeralMonkeyController<_SearchItem, int>(
    filters: filters ?? {_searchFilter()},
    sortOptions: sortOptions ?? [_nameSort()],
  );
}

void _setSearch(LdEphemeralMonkeyController<_SearchItem, int> controller, String text) {
  final filter = controller.filters.first as LdFilterSearch<_SearchItem, int, String>;
  controller.updateFilter(filter.copyWith(searchText: text, isOn: text.trim().isNotEmpty));
}

void _setSort(
  LdEphemeralMonkeyController<_SearchItem, int> controller, {
  bool isOn = true,
  LdSortOptionDirection direction = LdSortOptionDirection.asc,
}) {
  controller.updateSortOptions([
    controller.sortOptions.first.copyWith(isOn: isOn, direction: direction),
  ]);
}

Future<void> _pumpEphemeralAdapter(
  WidgetTester tester, {
  required LdListController<_SearchItem, int> repository,
  required LdEphemeralMonkeyController<_SearchItem, int> controller,
  bool showList = true,
}) async {
  await tester.pumpWidget(
    LdThemeProvider(
      child: MaterialApp(
        localizationsDelegates: liquidLocalizationsDelegates,
        home: ListenableProvider<LdListController<_SearchItem, int>>.value(
          value: repository,
          child: LdEphemeralMonkeyAdapter<_SearchItem, int>(
            controller: controller,
            child: showList
                ? Builder(
                    builder: (context) {
                      return LdListConfigProvider<_SearchItem, int>(
                        config: LdListConfig<_SearchItem, int>(
                          paginator: repository,
                          itemBuilder: (context, item, index) {
                            return LdListItem(title: Text(item.value.label));
                          },
                        ),
                        child: LdSelectableList<_SearchItem, int>(
                          listController: repository,
                          showSelectionControls: true,
                          child: LdList<_SearchItem, int>(),
                        ),
                      );
                    },
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
}

class _FailingOnceListController extends LdListController<_SearchItem, int> {
  _FailingOnceListController(super.model);

  int refreshAttempts = 0;

  @override
  Future<void> refreshList({
    required BuildContext context,
    LdFetchReason reason = LdFetchReason.refresh,
    int? anchorId,
  }) {
    refreshAttempts++;
    if (refreshAttempts == 1) {
      return Future.error(StateError('refresh failed'));
    }
    return super.refreshList(context: context, reason: reason, anchorId: anchorId);
  }
}

void main() {
  testWidgets('ephemeral search filters greedy repository list', (tester) async {
    final repository = _createRepository();
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();

    expect(find.text('Apple pie'), findsOneWidget);
    expect(find.text('Banana bread'), findsOneWidget);

    _setSearch(controller, 'Apple');
    await tester.pumpAndSettle();

    expect(find.text('Apple pie'), findsOneWidget);
    expect(find.text('Banana bread'), findsNothing);
  });

  testWidgets('async repository fetch applies updated filters', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        await Future.delayed(const Duration(milliseconds: 50));
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();

    expect(requests, hasLength(1));
    expect(requests.single.filterValues, isEmpty);

    _setSearch(controller, 'Apple');
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'Apple'}));
    expect(find.text('Apple pie'), findsOneWidget);
    expect(find.text('Banana bread'), findsNothing);
  });

  testWidgets('filter change during in-flight initial fetch is applied', (tester) async {
    final requests = <_SearchRequest>[];
    final initialFetchGate = Completer<void>();
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        if (requests.length == 1) {
          await initialFetchGate.future;
        }
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pump();
    expect(requests, hasLength(1));

    _setSearch(controller, 'Apple');
    await tester.pump();
    expect(requests, hasLength(1), reason: 'refresh must wait while the initial fetch is busy');

    initialFetchGate.complete();
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.first.filterValues, isEmpty);
    expect(requests.last.filterValues, equals({'Apple'}));
    expect(requests.last.reason, equals(LdFetchReason.filter));
    expect(requests.last.offset, equals(0));
    expect(find.text('Apple pie'), findsOneWidget);
    expect(find.text('Banana bread'), findsNothing);
  });

  testWidgets('filter updates during an in-flight refresh are serialized and coalesced', (tester) async {
    final requests = <_SearchRequest>[];
    final firstRefreshGate = Completer<void>();
    var activeFetches = 0;
    var maxConcurrentFetches = 0;
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        activeFetches++;
        if (activeFetches > maxConcurrentFetches) {
          maxConcurrentFetches = activeFetches;
        }
        try {
          if (requests.length == 2) {
            await firstRefreshGate.future;
          }
          return _pageForRequest(items, request);
        } finally {
          activeFetches--;
        }
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    _setSearch(controller, 'Apple');
    await tester.pump();
    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'Apple'}));

    _setSearch(controller, 'Banana');
    await tester.pump();
    expect(requests, hasLength(2), reason: 'new filter change must wait for the in-flight refresh');

    firstRefreshGate.complete();
    await tester.pumpAndSettle();

    expect(maxConcurrentFetches, equals(1));
    expect(requests, hasLength(3));
    expect(requests[1].filterValues, equals({'Apple'}));
    expect(requests[2].filterValues, equals({'Banana'}));
    expect(find.text('Apple pie'), findsNothing);
    expect(find.text('Banana bread'), findsOneWidget);
  });

  testWidgets('multiple filter changes before pump coalesce into one refresh', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    _setSearch(controller, 'Apple');
    _setSearch(controller, 'Banana');
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'Banana'}));
  });

  testWidgets('filter change during in-flight repository fetch is applied', (tester) async {
    final requests = <_SearchRequest>[];
    final fetchGate = Completer<void>();
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        if (requests.length == 1) {
          await fetchGate.future;
        }
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(
      tester,
      repository: repository,
      controller: controller,
      showList: false,
    );
    await tester.pump();

    final context = tester.element(find.byType(LdEphemeralMonkeyAdapter<_SearchItem, int>));
    final fetch = repository.fetchPageAtOffset(
      context,
      0,
      reason: LdFetchReason.initial,
    );
    await tester.pump();
    expect(requests, hasLength(1));

    _setSearch(controller, 'Apple');
    await tester.pump();
    expect(requests, hasLength(1));

    fetchGate.complete();
    await fetch;
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'Apple'}));
    expect(requests.last.reason, equals(LdFetchReason.filter));
  });

  testWidgets('simultaneous filter and sort changes use one filter refresh', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    _setSearch(controller, 'a');
    _setSort(controller, direction: LdSortOptionDirection.desc);
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'a'}));
    expect(requests.last.sortValues, equals(['name-desc']));
    expect(requests.last.reason, equals(LdFetchReason.filter));
    expect(requests.last.offset, equals(0));
    expect(
      tester.getTopLeft(find.text('Banana bread')).dy,
      lessThan(tester.getTopLeft(find.text('Apple pie')).dy),
    );
  });

  testWidgets('sort-only change refreshes with sort reason and resets offset', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    repository.initialOffset = 1;
    _setSort(controller, direction: LdSortOptionDirection.desc);
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.reason, equals(LdFetchReason.sort));
    expect(requests.last.offset, equals(0));
    expect(requests.last.sortValues, equals(['name-desc']));
    expect(
      tester.getTopLeft(find.text('Banana bread')).dy,
      lessThan(tester.getTopLeft(find.text('Apple pie')).dy),
    );
  });

  testWidgets('initially active filter and sort are fetched on mount', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController(
      filters: {_searchFilter(searchText: 'Banana', isOn: true)},
      sortOptions: [
        _nameSort(isOn: true, direction: LdSortOptionDirection.desc),
      ],
    );

    await _pumpEphemeralAdapter(
      tester,
      repository: repository,
      controller: controller,
      showList: false,
    );
    await tester.pumpAndSettle();

    expect(requests, hasLength(1));
    expect(requests.single.filterValues, equals({'Banana'}));
    expect(requests.single.sortValues, equals(['name-desc']));
    expect(requests.single.reason, equals(LdFetchReason.filter));
  });

  testWidgets('inactive and empty-serialized filters do not refresh', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    final filter = controller.filters.first as LdFilterSearch<_SearchItem, int, String>;
    controller.updateFilter(filter.copyWith(searchText: 'Apple', isOn: false));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    controller.updateFilter(filter.copyWith(searchText: '', isOn: true));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    controller.updateFilter(filter.copyWith(searchText: 'Apple', isOn: true));
    await tester.pumpAndSettle();
    expect(requests, hasLength(2));
    expect(requests.last.filterValues, equals({'Apple'}));
  });

  testWidgets('unmounting during an in-flight refresh does not throw or refresh again', (tester) async {
    final requests = <_SearchRequest>[];
    final refreshGate = Completer<void>();
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        if (requests.length == 2) {
          await refreshGate.future;
        }
        return _pageForRequest(items, request);
      },
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(tester, repository: repository, controller: controller);
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));

    _setSearch(controller, 'Apple');
    await tester.pump();
    expect(requests, hasLength(2));

    await tester.pumpWidget(const SizedBox.shrink());
    refreshGate.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(requests, hasLength(2));
  });

  testWidgets('refresh failure is reported and later filter changes still refresh', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _FailingOnceListController(
      _createSearchModel(
        fetchList: (items, parameters) async {
          final request = _SearchRequest.fromParameters(parameters);
          requests.add(request);
          return _pageForRequest(items, request);
        },
      ),
    );
    final controller = _createController();

    await _pumpEphemeralAdapter(
      tester,
      repository: repository,
      controller: controller,
      showList: false,
    );
    await tester.pump();

    _setSearch(controller, 'Apple');
    await tester.pumpAndSettle();
    expect(repository.refreshAttempts, equals(1));
    expect(tester.takeException(), isA<StateError>());
    expect(requests, isEmpty);

    _setSearch(controller, 'Banana');
    await tester.pumpAndSettle();
    expect(repository.refreshAttempts, equals(2));
    expect(requests, hasLength(1));
    expect(requests.single.filterValues, equals({'Banana'}));
  });

  testWidgets('LdChoose submitting search filters async repository', (tester) async {
    final requests = <_SearchRequest>[];
    final repository = _createRepository(
      fetchList: (items, parameters) async {
        final request = _SearchRequest.fromParameters(parameters);
        requests.add(request);
        await Future.delayed(const Duration(milliseconds: 50));
        return _pageForRequest(items, request);
      },
    );

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose<_SearchItem, int>(
              label: 'Pie',
              hint: const Text('Choose a pie'),
              repository: repository,
              itemBuilder: (context, item, index) => LdListItem(
                title: Text(item.value!.label),
              ),
              selectedItemBuilder: (context, item) => Text(item.label),
              filtersBuilder: (_) async => [_searchFilter()],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    // Advance past LdSubmit's mount delay before interacting with the trigger.
    await tester.pump(Durations.medium1);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Banana');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    final list = find.byType(LdSelectableList<_SearchItem, int>);
    expect(
      find.descendant(of: list, matching: find.text('Apple pie')),
      findsNothing,
    );
    expect(
      find.descendant(of: list, matching: find.text('Banana bread')),
      findsOneWidget,
    );
    final bananaIndex = requests.indexWhere((request) => request.filterValues.contains('Banana'));
    expect(bananaIndex, isNonNegative);
    expect(
      requests.skip(bananaIndex + 1).where((request) => request.filterValues.isEmpty),
      isEmpty,
      reason: 'no empty-filter refresh may follow the submitted search',
    );
  });
}
