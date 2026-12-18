import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/loading_animation.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name, this.quantity);

  @override
  final int id;
  final String name;
  final int quantity;
}

/// 42 rows, so a ten-row page leaves a partial last page.
final List<_Person> _people = [
  for (var index = 0; index < 42; index++) _Person(index + 1, 'Person ${index + 1}', index),
];

List<LdDataTableColumn<_Person>> _columns({bool sortable = false}) {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      sortKey: sortable ? 'person_name' : null,
      comparator: sortable ? (a, b) => a.name.compareTo(b.name) : null,
      semanticsLabel: sortable ? 'Name' : null,
    ),
    LdDataTableColumn<_Person>(
      name: 'quantity',
      header: (context) => const Text('Quantity'),
      cell: (context, row) => Text('${row.quantity}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap(Widget child, {double width = 800, double height = 320}) {
  ldDisableAnimations = true;
  // The theme provider sits above MaterialApp so routes opened by the table
  // (for example the page-size menu) inherit it too.
  return LdThemeProvider(
    theme: LdTheme()..platform = LdPlatform.macos,
    size: LdThemeSize.m,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: MediaQuery(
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

/// A paginator whose fetch calls are recorded so tests can assert which
/// offsets the table requested.
LdPaginator<_Person, int> _paginator({required List<int> requestedOffsets, int pageSize = 10, int total = 42}) {
  return LdPaginator<_Person, int>(
    pageSize: pageSize,
    debounceTime: Duration.zero,
    fetchListFunction: (parameters) async {
      requestedOffsets.add(parameters.offset);
      final end = math.min(parameters.offset + parameters.pageSize, total);
      return LdListPage<_Person>(newItems: _people.sublist(parameters.offset, end), hasMore: end < total, total: total);
    },
  );
}

/// The vertical body scroll view (the table also has a horizontal one).
Finder get _verticalScrollView => find.byType(CustomScrollView);

Future<void> _scrollDown(WidgetTester tester, {int times = 1}) async {
  for (var index = 0; index < times; index++) {
    await tester.drag(_verticalScrollView, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
}

Finder get _previousPage => find.byKey(const ValueKey('ld-data-table-previous-page'));
Finder get _nextPage => find.byKey(const ValueKey('ld-data-table-next-page'));

bool _isDisabled(WidgetTester tester, Finder finder) {
  return tester.widget<LdButton>(finder).disabled ?? false;
}

/// Hosts a paged table and rebuilds its paginator when the page size changes,
/// mirroring how a caller owns the paginator.
class _PagedHost extends StatefulWidget {
  final List<int> requestedOffsets;

  const _PagedHost({required this.requestedOffsets});

  @override
  State<_PagedHost> createState() => _PagedHostState();
}

class _PagedHostState extends State<_PagedHost> {
  late LdPaginator<_Person, int> _paginatorInstance = _paginator(requestedOffsets: widget.requestedOffsets);

  @override
  Widget build(BuildContext context) {
    return LdDataTable<_Person, int>(
      paginator: _paginatorInstance,
      columns: _columns(),
      pagination: LdDataTablePaginationMode.paged,
      pageSizeOptions: const [10, 20, 50],
      onPageSizeChanged: (size) {
        setState(() {
          widget.requestedOffsets.clear();
          _paginatorInstance = _paginator(requestedOffsets: widget.requestedOffsets, pageSize: size);
        });
      },
    );
  }
}

void main() {
  group('LdDataTable pagination', () {
    testWidgets('requests the next page as rows become visible and stops at the total', (tester) async {
      final requested = <int>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();

      expect(requested.first, 0);
      expect(find.text('Person 1'), findsOneWidget);

      await _scrollDown(tester, times: 10);

      expect(requested, [0, 10, 20, 30, 40], reason: 'scroll mode must fetch every page up to the authoritative total');
      expect(requested, isNot(contains(50)), reason: 'the table must not fetch beyond totalItems');
      expect(find.text('Person 42'), findsOneWidget);
    });

    testWidgets('shows an end loader while a further page is loading', (tester) async {
      final gated = Completer<void>();
      final requested = <int>[];
      final paginator = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          requested.add(parameters.offset);
          if (parameters.offset > 0) {
            await gated.future;
          }
          final end = math.min(parameters.offset + parameters.pageSize, _people.length);
          return LdListPage<_Person>(
            newItems: _people.sublist(parameters.offset, end),
            hasMore: end < _people.length,
            total: _people.length,
          );
        },
      );

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();

      for (var index = 0; index < 4; index++) {
        await tester.drag(_verticalScrollView, const Offset(0, -250));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 10));

      expect(requested, contains(10));
      expect(
        find.byKey(const ValueKey('ld-data-table-loading-more')),
        findsOneWidget,
        reason: 'an end loader communicates that more Rows are on the way',
      );

      gated.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ld-data-table-loading-more')), findsNothing);
    });

    testWidgets('paged mode requests offsets, replaces the page and reports the range', (tester) async {
      final requested = <int>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(requested, [0]);
      expect(find.text('Person 1'), findsOneWidget);
      expect(find.text('Person 11'), findsNothing);
      expect(find.text('1–10 of 42'), findsOneWidget);
      expect(_isDisabled(tester, _previousPage), isTrue);
      expect(_isDisabled(tester, _nextPage), isFalse);

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();

      expect(requested, contains(10));
      expect(find.text('Person 1'), findsNothing, reason: 'the visible page is replaced');
      expect(find.text('Person 11'), findsOneWidget);
      expect(find.text('11–20 of 42'), findsOneWidget);
      expect(_isDisabled(tester, _previousPage), isFalse);

      // Walk to the partial last page.
      for (var index = 0; index < 4; index++) {
        await tester.tap(_nextPage);
        await tester.pumpAndSettle();
      }

      expect(find.text('41–42 of 42'), findsOneWidget);
      expect(find.text('Person 42'), findsOneWidget);
      expect(_isDisabled(tester, _nextPage), isTrue);

      await tester.tap(_previousPage);
      await tester.pumpAndSettle();
      expect(find.text('31–40 of 42'), findsOneWidget);
    });

    testWidgets('changing the page size resets to the first page', (tester) async {
      final requested = <int>[];
      await tester.pumpWidget(_wrap(_PagedHost(requestedOffsets: requested)));
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('21–30 of 42'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ld-data-table-page-size')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('20', skipOffstage: false).last);
      await tester.pumpAndSettle();

      expect(find.text('1–20 of 42'), findsOneWidget, reason: 'changing the page size returns to the first page');
      expect(find.text('Person 1'), findsOneWidget);
      expect(find.text('Person 21'), findsNothing);
      expect(requested.first, 0);
    });

    testWidgets('reports the chosen page size without mutating the paginator', (tester) async {
      final requested = <int>[];
      final reportedSizes = <int>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            pageSizeOptions: const [10, 20],
            onPageSizeChanged: reportedSizes.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('11–20 of 42'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ld-data-table-page-size')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20', skipOffstage: false).last);
      await tester.pumpAndSettle();

      expect(reportedSizes, [20]);
      expect(paginator.pageSize, 10, reason: 'the caller owns the paginator');
      expect(find.text('1–10 of 42'), findsOneWidget, reason: 'picking a size returns to the first page');
    });

    testWidgets('clamps the page when the result set shrinks', (tester) async {
      final requested = <int>[];
      var total = 42;
      final paginator = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          requested.add(parameters.offset);
          if (parameters.offset >= 30) {
            total = 12;
            return LdListPage<_Person>(newItems: const [], hasMore: false, total: 12);
          }
          final end = math.min(parameters.offset + parameters.pageSize, total);
          return LdListPage<_Person>(
            newItems: _people.sublist(parameters.offset, end),
            hasMore: end < total,
            total: total,
          );
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var index = 0; index < 3; index++) {
        await tester.tap(_nextPage);
        await tester.pumpAndSettle();
      }

      expect(
        find.text('11–12 of 12'),
        findsOneWidget,
        reason: 'the page index is clamped to the last page of the new result set',
      );
      expect(find.text('Person 11'), findsOneWidget);
      expect(find.text('Person 12'), findsOneWidget);
    });

    testWidgets('sorting resets paging to the first page', (tester) async {
      final requested = <int>[];
      final reported = <LdSortOption<_Person, int>>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(sortable: true),
            pagination: LdDataTablePaginationMode.paged,
            onSortChange: reported.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('21–30 of 42'), findsOneWidget);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      expect(reported, hasLength(1));
      expect(
        find.text('1–10 of 42'),
        findsOneWidget,
        reason: 'a new sort must not leave the user on an out-of-context page',
      );
      expect(find.text('Person 1'), findsOneWidget);
    });

    testWidgets('controlled sort metadata changes do not reset paging', (tester) async {
      final requested = <int>[];
      final paginator = _paginator(requestedOffsets: requested);
      bool firstPredicate(_Person? before, _Person? after) => true;
      bool secondPredicate(_Person? before, _Person? after) => true;
      var sort = LdSortOption<_Person, int>(
        name: 'person_name',
        label: (context) => 'Name',
        icon: (context) => const Icon(Icons.sort),
        isOn: true,
        direction: LdSortOptionDirection.asc,
        affectedByUpdate: firstPredicate,
      );
      late StateSetter rebuild;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return LdDataTable<_Person, int>(
                paginator: paginator,
                columns: _columns(sortable: true),
                pagination: LdDataTablePaginationMode.paged,
                sort: sort,
                onSortChange: (_) {},
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('11–20 of 42'), findsOneWidget);

      rebuild(
        () => sort = LdSortOption<_Person, int>(
          name: 'person_name',
          label: (context) => 'Name',
          icon: (context) => const Icon(Icons.sort),
          isOn: true,
          direction: LdSortOptionDirection.asc,
          affectedByUpdate: secondPredicate,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('11–20 of 42'),
        findsOneWidget,
        reason: 'only a change of the active sort state starts paging over',
      );
    });

    testWidgets('a controlled refresh such as a filter resets paging', (tester) async {
      final requested = <int>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('21–30 of 42'), findsOneWidget);

      final context = tester.element(find.byType(LdDataTable<_Person, int>));
      await paginator.refreshList(context: context, reason: LdFetchReason.filter);
      await tester.pumpAndSettle();

      expect(
        find.text('1–10 of 42'),
        findsOneWidget,
        reason: 'a refresh replaces the result set, so paging restarts at the top',
      );
    });

    testWidgets('fills a gap that was requested while a controlled refresh was running', (tester) async {
      final requested = <int>[];
      final refreshGate = Completer<void>();
      final paginator = LdPaginator<_Person, int>(
        pageSize: 20,
        debounceTime: Duration.zero,
        initialItems: _people.sublist(0, 20),
        fetchListFunction: (parameters) async {
          requested.add(parameters.offset);
          if (parameters.reason == LdFetchReason.filter) {
            await refreshGate.future;
          }
          final end = math.min(parameters.offset + parameters.pageSize, _people.length);
          return LdListPage<_Person>(
            newItems: _people.sublist(parameters.offset, end),
            hasMore: end < _people.length,
            total: _people.length,
          );
        },
      )..totalItems = _people.length;

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns()), height: 240));
      await tester.pumpAndSettle();
      expect(requested, isEmpty, reason: 'the preloaded page needs no fetch');

      // Start a controlled refresh that stays in flight. Meanwhile scroll so a
      // gap becomes visible: the paginator drops that page request, but the
      // table has to request it again once the refresh commits. The refresh
      // re-fetches the same 20 items, so the loaded count and total do not
      // change — the trigger must not rely on those changes to re-arm.
      final context = tester.element(find.byType(LdDataTable<_Person, int>));
      unawaited(paginator.refreshList(context: context, reason: LdFetchReason.filter));
      await tester.pump();

      await tester.drag(_verticalScrollView, const Offset(0, -1200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(requested, isNot(contains(20)), reason: 'gap fetches are deferred during a controlled refresh');

      refreshGate.complete();
      await tester.pumpAndSettle();

      expect(
        requested,
        contains(20),
        reason: 'a gap rendered during a controlled refresh has to be fetched after it commits',
      );
    });

    testWidgets('selection ids survive page changes', (tester) async {
      final requested = <int>[];
      final reported = <Set<int>>[];
      final paginator = _paginator(requestedOffsets: requested);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            onSelectionChange: reported.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('ld-data-table-select-1')));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ld-data-table-select-1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('ld-data-table-select-11')));
      await tester.pumpAndSettle();
      expect(reported.last, {1, 11}, reason: 'the id from the previous page is still selected');

      await tester.tap(_previousPage);
      await tester.pumpAndSettle();

      final first = tester.widget<LdCheckbox>(find.byKey(const ValueKey('ld-data-table-select-1')));
      expect(first.checked, isTrue);
    });

    testWidgets('keeps the header visible while a paged load and when empty', (tester) async {
      final gated = Completer<void>();
      final paginator = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          await gated.future;
          return LdListPage<_Person>(newItems: _people.sublist(0, 10), hasMore: true, total: _people.length);
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdAnimatedLoadingGradient), findsWidgets);
      expect(find.byKey(const ValueKey('ld-data-table-range')), findsNothing);

      gated.complete();
      await tester.pumpAndSettle();
      expect(find.text('Person 1'), findsOneWidget);

      final empty = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => LdListPage<_Person>(newItems: const [], hasMore: false, total: 0),
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: empty, columns: _columns(), pagination: LdDataTablePaginationMode.paged),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdListEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-data-table-range')), findsNothing);
    });

    testWidgets('keeps the header visible while a page loads and when empty', (tester) async {
      final gated = Completer<void>();
      final paginator = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          await gated.future;
          final end = math.min(parameters.offset + parameters.pageSize, _people.length);
          return LdListPage<_Person>(
            newItems: _people.sublist(parameters.offset, end),
            hasMore: end < _people.length,
            total: _people.length,
          );
        },
      );

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pump();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdAnimatedLoadingGradient), findsWidgets);

      gated.complete();
      await tester.pumpAndSettle();
      expect(find.text('Person 1'), findsOneWidget);

      final empty = LdPaginator<_Person, int>(
        pageSize: 10,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => LdListPage<_Person>(newItems: const [], hasMore: false, total: 0),
      );

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: empty, columns: _columns())));
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdListEmpty), findsOneWidget);
    });
  });
}
