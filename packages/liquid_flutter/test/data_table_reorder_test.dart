import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name);

  @override
  final int id;
  final String name;
}

/// 12 Rows, so a five-Row page has a second page at global offset 5.
final List<_Person> _people = [
  for (var index = 0; index < 12; index++) _Person(index + 1, 'Person ${index + 1}'),
];

List<LdDataTableColumn<_Person>> _columns() {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
    ),
    LdDataTableColumn<_Person>(
      name: 'quantity',
      header: (context) => const Text('Quantity'),
      cell: (context, row) => Text('${row.id * 3}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap(
  Widget child, {
  double width = 800,
  double height = 420,
  double appBarPadding = 0,
}) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    theme: LdTheme()..platform = LdPlatform.macos,
    size: LdThemeSize.m,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            padding: EdgeInsets.only(top: appBarPadding),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Padding(
              padding: EdgeInsets.only(top: appBarPadding),
              child: SizedBox(
                width: width,
                height: height - appBarPadding,
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A controlled sort that owns the manual order, which is what enables grips.
LdSortOption<_Person, int> _reorderSort({
  String name = 'manual',
  bool isOn = true,
  LdSortOptionDirection direction = LdSortOptionDirection.asc,
  bool supportsReorder = true,
}) {
  return LdSortOption<_Person, int>(
    name: name,
    label: (context) => name,
    icon: (context) => const SizedBox.shrink(),
    isOn: isOn,
    direction: direction,
    supportsReorder: supportsReorder,
  );
}

/// A paginator that serves [rows] page by page and records fetched offsets.
LdPaginator<_Person, int> _paginator({
  List<_Person>? rows,
  int pageSize = 5,
  List<int>? requestedOffsets,
}) {
  final items = rows ?? _people;
  return LdPaginator<_Person, int>(
    pageSize: pageSize,
    debounceTime: Duration.zero,
    fetchListFunction: (parameters) async {
      requestedOffsets?.add(parameters.offset);
      final end = math.min(parameters.offset + parameters.pageSize, items.length);
      return LdListPage<_Person>(
        newItems: items.sublist(parameters.offset, end),
        hasMore: end < items.length,
        total: items.length,
      );
    },
  );
}

Finder _grip(int id) => find.byKey(ValueKey('ld-data-table-reorder-grip-$id'));

Finder get _nextPage => find.byKey(const ValueKey('ld-data-table-next-page'));

/// Drags the grip of [fromId] so the pointer ends at [target] and releases it.
Future<void> _dragGripTo(WidgetTester tester, int fromId, Offset target) async {
  final gesture = await tester.startGesture(tester.getCenter(_grip(fromId)));
  await tester.pump();
  await gesture.moveTo(target);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

/// Drops just inside the top edge of the grip of [overId], which is the
/// insertion point directly above that Row.
Offset _aboveRow(WidgetTester tester, int overId) {
  final rect = tester.getRect(_grip(overId));
  return Offset(rect.center.dx, rect.top + 2);
}

void main() {
  group('LdDataTable reorder availability', () {
    testWidgets('grips and the header cell appear only while a reorderable sort is active', (tester) async {
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
      await tester.pumpAndSettle();

      expect(_grip(1), findsNothing);
      expect(find.byKey(const ValueKey('ld-data-table-reorder-header')), findsNothing);

      // `reorderable` without a callback stays a plain table: there is nowhere
      // to report an order to.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _reorderSort(),
            reorderable: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsNothing);

      // A callback alone is not enough: the spec injects the grip only while a
      // reorderable sort is active, so an uncontrolled/absent sort stays plain.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsNothing);

      // A controlled sort that does not own the order (no supportsReorder) is
      // not a reorderable sort either.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _reorderSort(supportsReorder: false),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsNothing);

      // An explicitly unsorted reorderable option hides the grips too.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _reorderSort(isOn: false),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsNothing);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_grip(1), findsOneWidget);
      expect(_grip(2), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-data-table-reorder-header')), findsOneWidget);
    });

    testWidgets('compact rows show the same grip', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            layout: LdDataTableLayout.cards,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsNothing);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            layout: LdDataTableLayout.cards,
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_grip(1), findsOneWidget);
    });

    testWidgets('the grip Column is part of the header and shifts the Columns', (tester) async {
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
      await tester.pumpAndSettle();
      final withoutGrip = tester.getTopLeft(find.text('Name')).dx;

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerCell = find.byKey(const ValueKey('ld-data-table-reorder-header'));
      expect(headerCell, findsOneWidget);
      expect(tester.getSize(headerCell).width, greaterThan(0));
      expect(tester.getTopLeft(find.text('Name')).dx, greaterThan(withoutGrip));
    });
  });

  group('LdDataTable reorder', () {
    testWidgets('reports the Row with GLOBAL from and to indices on a later page', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final paginator = _paginator();

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) => calls.add((row.id, from, to)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();
      expect(find.text('Person 6'), findsOneWidget);

      // Page two holds positions 5–9; dragging its first Row below the third
      // Row must report the global target (5 + 3), not the local one.
      await _dragGripTo(tester, 6, _aboveRow(tester, 9));

      expect(calls, [(6, 5, 8)]);
    });

    testWidgets('does not report a reorder when the Row is dropped where it started', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final paginator = _paginator();

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) => calls.add((row.id, from, to)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();

      await _dragGripTo(tester, 7, tester.getCenter(_grip(7)));

      expect(calls, isEmpty);
    });

    testWidgets('a drag towards the edge stays within the loaded Rows', (tester) async {
      final calls = <(int id, int from, int to)>[];
      // Twenty Rows in pages of four: while dragging, the table spans far more
      // Rows than it has loaded, so the drop must not address an unloaded slot.
      final rows = [for (var index = 0; index < 20; index++) _Person(index + 1, 'Person ${index + 1}')];
      final paginator = _paginator(rows: rows, pageSize: 4);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) => calls.add((row.id, from, to)),
          ),
          height: 200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Person 1'), findsOneWidget);

      final body = tester.state<ScrollableState>(
        find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
      );

      final gesture = await tester.startGesture(tester.getCenter(_grip(1)));
      await tester.pump();
      // Hold the pointer at the bottom edge: the body auto-scrolls towards the
      // unloaded region, but the drop still has to land on a loaded Row.
      await gesture.moveTo(const Offset(200, 190));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.moveTo(const Offset(200, 195));
      await tester.pump(const Duration(milliseconds: 200));
      expect(body.position.pixels, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(calls, hasLength(1));
      final (_, from, to) = calls.single;
      expect(from, 0);
      expect(to, isNot(0));
      // The drop always lands on a Row that is actually loaded.
      expect(paginator.isItemLoaded(to), isTrue);
      expect(to, lessThan(paginator.totalItems));
      expect(to, lessThan(20));
    });

    testWidgets('edge auto-scroll follows the body viewport, not app-bar chrome', (tester) async {
      final rows = [for (var index = 0; index < 20; index++) _Person(index + 1, 'Person ${index + 1}')];
      final paginator = _paginator(rows: rows, pageSize: 6);

      // A tall app bar shrinks the body below the padding-derived band the old
      // implementation used. The drag rect must follow the body viewport, or the
      // auto-scroller would assert and scroll from the middle of the body.
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
          height: 380,
          appBarPadding: 220,
        ),
      );
      await tester.pumpAndSettle();

      final body = tester.state<ScrollableState>(
        find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
      );
      final bodyRect = tester.getRect(
        find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
      );
      expect(
        bodyRect.height,
        lessThan(200),
        reason: 'the body viewport is shorter than the old MediaQuery-derived drag rect',
      );

      final gesture = await tester.startGesture(tester.getCenter(_grip(1)));
      await tester.pump();

      // Near the bottom edge of the body: scroll down.
      await gesture.moveTo(Offset(bodyRect.center.dx, bodyRect.bottom - 4));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.moveTo(Offset(bodyRect.center.dx, bodyRect.bottom - 2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(body.position.pixels, greaterThan(0));
      final scrolled = body.position.pixels;

      // Near the top edge of the body: scroll back up.
      await gesture.moveTo(Offset(bodyRect.center.dx, bodyRect.top + 4));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.moveTo(Offset(bodyRect.center.dx, bodyRect.top + 2));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(body.position.pixels, lessThan(scrolled));
      expect(tester.takeException(), isNull);
      expect(body.position.pixels, lessThan(scrolled));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('compact rows report the same global indices', (tester) async {
      final calls = <(int id, int from, int to)>[];
      final paginator = _paginator();

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            layout: LdDataTableLayout.cards,
            pagination: LdDataTablePaginationMode.paged,
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) => calls.add((row.id, from, to)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_nextPage);
      await tester.pumpAndSettle();

      await _dragGripTo(tester, 6, _aboveRow(tester, 9));

      expect(calls, [(6, 5, 8)]);
    });

    testWidgets('does not sort locally while reordering is enabled', (tester) async {
      // The paginator order is deliberately not alphabetical, so a local sort
      // would be observable.
      final rows = [_Person(3, 'Person 3'), _Person(1, 'Person 1'), _Person(2, 'Person 2')];
      List<LdDataTableColumn<_Person>> sortableColumns() => [
            LdDataTableColumn<_Person>(
              name: 'name',
              header: (context) => const Text('Name'),
              cell: (context, row) => Text(row.name),
              sortKey: 'person_name',
              comparator: (a, b) => a.name.compareTo(b.name),
              semanticsLabel: 'Name',
            ),
          ];

      double top(String label) => tester.getTopLeft(find.text(label)).dy;

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: rows,
            columns: sortableColumns(),
            sort: _reorderSort(name: 'person_name'),
            reorderable: true,
            onReorder: (row, from, to) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // A reorder-owned sort renders headers as plain labels: there is no
      // column sort the table could apply without contradicting the manual
      // order it reports to `onReorder`.
      expect(find.byKey(const ValueKey('ld-data-table-sort-name')), findsNothing);

      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();

      // The Rows keep the paginator order, so the global indices used by
      // reordering stay truthful.
      expect(top('Person 3'), lessThan(top('Person 1')));
      expect(top('Person 1'), lessThan(top('Person 2')));
    });
  });
}
