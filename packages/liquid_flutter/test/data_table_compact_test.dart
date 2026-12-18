import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/loading_animation.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name, this.quantity);

  @override
  final int id;
  final String name;
  final int quantity;
}

const _people = [
  _Person(1, 'Alice', 3),
  _Person(2, 'Bob', 12),
  _Person(3, 'Christina', 7),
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
      cell: (context, row) => Text('${row.quantity}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap(
  Widget child, {
  LdPlatform platform = LdPlatform.macos,
  double width = 800,
  double height = 480,
}) {
  ldDisableAnimations = true;
  return MaterialApp(
    localizationsDelegates: const [LiquidLocalizations.delegate],
    home: Scaffold(
      body: LdThemeProvider(
        theme: LdTheme(),
        platform: platform,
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

LdDataTable<_Person, int> _table({
  LdDataTableLayout layout = LdDataTableLayout.auto,
  double? minTableWidth,
  List<LdDataTableColumn<_Person>>? columns,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: _people,
    columns: columns ?? _columns(),
    layout: layout,
    minTableWidth: minTableWidth,
  );
}

void main() {
  group('LdDataTable compact rows', () {
    testWidgets('mobile platform renders compact rows', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(), platform: LdPlatform.ios),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      for (final person in _people) {
        expect(find.text(person.name), findsOneWidget);
      }
      // The first Column becomes the card title, so its header label is not
      // rendered as a label line.
      expect(find.text('Name'), findsNothing);
      expect(find.text('Quantity'), findsNWidgets(_people.length));
    });

    testWidgets('desktop platform renders the table', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(), platform: LdPlatform.macos),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNothing);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Quantity'), findsOneWidget);
      for (final person in _people) {
        expect(find.text(person.name), findsOneWidget);
      }
    });

    testWidgets('layout override forces the table on mobile', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _table(layout: LdDataTableLayout.table),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNothing);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Quantity'), findsOneWidget);
    });

    testWidgets('layout override forces compact rows on desktop', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _table(layout: LdDataTableLayout.cards),
          platform: LdPlatform.macos,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(find.text('Name'), findsNothing);
    });

    testWidgets('a desktop pane narrower than minTableWidth falls back to compact rows', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          _table(minTableWidth: 600),
          platform: LdPlatform.macos,
          width: 320,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(find.text('Name'), findsNothing);
      expect(find.text('Quantity'), findsNWidgets(_people.length));
    });

    testWidgets('a desktop pane at least as wide as minTableWidth renders the table', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          _table(minTableWidth: 600),
          platform: LdPlatform.macos,
          width: 800,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNothing);
      expect(find.text('Name'), findsOneWidget);
    });

    testWidgets('ampleness does not force a table on mobile', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _table(minTableWidth: 600),
          platform: LdPlatform.ios,
          width: 1000,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
    });

    testWidgets('the first non-hidden column is the card title', (tester) async {
      final columns = [
        LdDataTableColumn<_Person>(
          name: 'id',
          header: (context) => const Text('ID'),
          cell: (context, row) => Text('id=${row.id}'),
          hideInCompact: true,
        ),
        ..._columns(),
      ];

      await tester.pumpWidget(
        _wrap(
          _table(columns: columns),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      // Hidden columns disappear from the card entirely.
      expect(find.text('ID'), findsNothing);
      expect(find.text('id=1'), findsNothing);

      // The second, non-hidden column provides the title, not a label line.
      expect(find.text('Name'), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Quantity'), findsNWidgets(_people.length));

      // The title sits above its label/value lines.
      expect(
        tester.getTopLeft(find.text('Alice')).dy,
        lessThan(tester.getTopLeft(find.text('Quantity').first).dy),
      );
    });

    testWidgets('compact label and cell overrides are applied', (tester) async {
      final columns = [
        _columns().first,
        LdDataTableColumn<_Person>(
          name: 'quantity',
          header: (context) => const Text('Quantity'),
          cell: (context, row) => Text('${row.quantity}'),
          compactLabel: (context) => const Text('In stock'),
          compactCell: (context, row) => Text('${row.quantity} pcs'),
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          _table(columns: columns),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quantity'), findsNothing);
      expect(find.text('In stock'), findsNWidgets(_people.length));
      expect(find.text('3 pcs'), findsOneWidget);
      expect(find.text('12 pcs'), findsOneWidget);
    });

    testWidgets('fires the row pressed callback from a compact row', (tester) async {
      _Person? pressed;
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            onRowPressed: (context, row) => pressed = row,
          ),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();

      expect(pressed?.id, 2);
    });

    testWidgets('compact rows show the empty state', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => LdListPage<_Person>(
          newItems: const [],
          hasMore: false,
          total: 0,
        ),
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: paginator, columns: _columns()),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdListEmpty), findsOneWidget);
      expect(find.byType(LdCard), findsNothing);
    });

    testWidgets('compact rows show skeleton cards while loading', (tester) async {
      final gate = Completer<void>();
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          await gate.future;
          return LdListPage<_Person>.fromList(_people);
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: paginator, columns: _columns()),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pump();

      expect(find.byType(LdAnimatedLoadingGradient), findsWidgets);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Alice'), findsOneWidget);
      expect(find.byType(LdAnimatedLoadingGradient), findsNothing);
    });

    testWidgets('compact rows show the error state with a retry', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => throw Exception('Boom'),
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: paginator, columns: _columns()),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdExceptionView), findsOneWidget);
      expect(find.byKey(const Key('retry-button')), findsOneWidget);
    });

    testWidgets('density drives the compact row spacing', (tester) async {
      Future<double> cardHeight(LdTableDensity density) async {
        await tester.pumpWidget(
          _wrap(
            LdDataTable<_Person, int>.fromList(
              rows: [_people.first],
              columns: _columns(),
              density: density,
            ),
            platform: LdPlatform.ios,
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byKey(const ValueKey<int>(1))).height;
      }

      final compact = await cardHeight(LdTableDensity.compact);
      final relaxed = await cardHeight(LdTableDensity.relaxed);

      expect(relaxed, greaterThan(compact));
    });
  });
}
