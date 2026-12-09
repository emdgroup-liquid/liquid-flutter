import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/list/loading_animation.dart';

class _Person with Identifiable<int> {
  _Person(this.id, this.name, this.quantity);

  @override
  final int id;
  final String name;
  final int quantity;
}

final _people = [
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
      maxLines: 2,
    ),
  ];
}

Widget _wrap(Widget child) {
  ldDisableAnimations = true;
  return MaterialApp(
    localizationsDelegates: const [LiquidLocalizations.delegate],
    home: Scaffold(
      body: LdThemeProvider(
        // These tests exercise the table layout, which is the desktop default.
        theme: LdTheme()..platform = LdPlatform.macos,
        size: LdThemeSize.m,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

LdPaginator<_Person, int> _emptyPaginator() {
  return LdPaginator<_Person, int>(
    pageSize: 5,
    debounceTime: Duration.zero,
    fetchListFunction: (parameters) async => LdListPage<_Person>(
      newItems: const [],
      hasMore: false,
      total: 0,
    ),
  );
}

void main() {
  group('LdDataTable', () {
    testWidgets('renders rows from an in-memory list', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Quantity'), findsOneWidget);
      for (final person in _people) {
        expect(find.text(person.name), findsOneWidget);
        expect(find.text('${person.quantity}'), findsOneWidget);
      }
    });

    testWidgets('renders rows from an LdPaginator', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        initialItems: _people,
        fetchListFunction: (parameters) async => LdListPage<_Person>.fromList(_people),
      );

      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Christina'), findsOneWidget);
    });

    testWidgets('honours column alignment, max lines and ellipsis', (tester) async {
      const longText = 'A value that is much too long to fit inside a single table cell';
      final columns = [
        LdDataTableColumn<_Person>(
          name: 'name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
        ),
        LdDataTableColumn<_Person>(
          name: 'note',
          header: (context) => const Text('Note'),
          cell: (context, row) => const Text(longText),
          alignment: Alignment.centerRight,
          maxLines: 2,
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(rows: _people, columns: columns),
        ),
      );
      await tester.pumpAndSettle();

      final text = find.text(longText).first;
      final defaultTextStyle = tester.widget<DefaultTextStyle>(
        find.ancestor(of: text, matching: find.byType(DefaultTextStyle)).first,
      );
      expect(defaultTextStyle.maxLines, 2);
      expect(defaultTextStyle.overflow, TextOverflow.ellipsis);

      final align = tester.widget<Align>(
        find.ancestor(of: text, matching: find.byType(Align)).first,
      );
      expect(align.alignment, Alignment.centerRight);
    });

    test('requires a semantics label on sortable columns', () {
      expect(
        () => LdDataTableColumn<_Person>(
          name: 'name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
          comparator: (a, b) => a.name.compareTo(b.name),
        ),
        throwsAssertionError,
      );

      expect(
        () => LdDataTableColumn<_Person>(
          name: 'name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
          sortKey: 'name',
          semanticsLabel: 'Name',
        ),
        returnsNormally,
      );
    });

    testWidgets('empty state keeps the header visible', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: _emptyPaginator(), columns: _columns()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdListEmpty), findsOneWidget);
    });

    testWidgets('empty builder override keeps the header visible', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: _emptyPaginator(),
            columns: _columns(),
            emptyBuilder: (context, onRefresh) => const Text('Nothing here'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('loading state shows skeleton rows and keeps the header visible', (tester) async {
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
        _wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())),
      );
      await tester.pump();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdAnimatedLoadingGradient), findsWidgets);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Alice'), findsOneWidget);
      expect(find.byType(LdAnimatedLoadingGradient), findsNothing);
    });

    testWidgets('loading builder override keeps the header visible', (tester) async {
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
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            loadingBuilder: (context, columns) => const Text('Custom loading'),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Custom loading'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('error state keeps the header visible and offers a retry', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => throw Exception('Boom'),
      );

      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdExceptionView), findsOneWidget);
      expect(find.byKey(const Key('retry-button')), findsOneWidget);
    });

    testWidgets('error builder override keeps the header visible', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => throw Exception('Boom'),
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            errorBuilder: (context, error, retry) => const Text('Custom error'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Custom error'), findsOneWidget);
    });

    testWidgets('fires the row pressed callback with the row', (tester) async {
      _Person? pressed;
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            onRowPressed: (context, row) => pressed = row,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();

      expect(pressed?.id, 2);
    });

    testWidgets('trims line-height leading around cell and header text', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns()),
        ),
      );
      await tester.pumpAndSettle();

      const trimmed = TextHeightBehavior(
        applyHeightToFirstAscent: false,
        applyHeightToLastDescent: false,
      );

      final cellStyle = tester.widget<DefaultTextStyle>(
        find.ancestor(of: find.text('Alice'), matching: find.byType(DefaultTextStyle)).first,
      );
      final headerStyle = tester.widget<DefaultTextStyle>(
        find.ancestor(of: find.text('Name'), matching: find.byType(DefaultTextStyle)).first,
      );

      // Leading above the first ascent makes glyphs sit low inside a centred
      // Row, so table text trims it like LdText does.
      expect(cellStyle.textHeightBehavior, trimmed);
      expect(headerStyle.textHeightBehavior, trimmed);
    });

    testWidgets('density drives the row spacing', (tester) async {
      Future<double> rowHeight(LdTableDensity density) async {
        await tester.pumpWidget(
          _wrap(
            LdDataTable<_Person, int>.fromList(
              rows: [_people.first],
              columns: _columns(),
              density: density,
              showSeparators: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byKey(const ValueKey<int>(1))).height;
      }

      final compact = await rowHeight(LdTableDensity.compact);
      final relaxed = await rowHeight(LdTableDensity.relaxed);

      expect(relaxed, greaterThan(compact));
    });
  });
}
