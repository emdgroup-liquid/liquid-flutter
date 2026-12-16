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

final _people = [_Person(1, 'Alice', 3), _Person(2, 'Bob', 12), _Person(3, 'Christina', 7)];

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
    fetchListFunction: (parameters) async => LdListPage<_Person>(newItems: const [], hasMore: false, total: 0),
  );
}

/// A paginator whose refresh can throw before recording an error itself.
class _ThrowingRefreshPaginator extends LdPaginator<_Person, int> {
  _ThrowingRefreshPaginator()
    : super(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => LdListPage<_Person>.fromList(_people),
      );

  bool failRefresh = true;

  @override
  Future<void> refreshList({required BuildContext context, LdFetchReason reason = LdFetchReason.refresh}) async {
    if (failRefresh) {
      throw Exception('Refresh failed before the paginator recorded it');
    }
    return super.refreshList(context: context, reason: reason);
  }
}

void main() {
  group('LdDataTable', () {
    testWidgets('renders rows from an in-memory list', (tester) async {
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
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

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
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

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: columns)));
      await tester.pumpAndSettle();

      final text = find.text(longText).first;
      final defaultTextStyle = tester.widget<DefaultTextStyle>(
        find.ancestor(of: text, matching: find.byType(DefaultTextStyle)).first,
      );
      expect(defaultTextStyle.maxLines, 2);
      expect(defaultTextStyle.overflow, TextOverflow.ellipsis);

      final align = tester.widget<Align>(find.ancestor(of: text, matching: find.byType(Align)).first);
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
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: _emptyPaginator(), columns: _columns())));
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

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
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

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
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

    test('rejects invalid column declarations', () {
      expect(
        () => LdDataTableColumn<_Person>(
          name: 'name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
          maxLines: 0,
        ),
        throwsAssertionError,
      );
      expect(
        () => LdDataTableColumn<_Person>(
          name: 'name',
          header: (context) => const Text('Name'),
          cell: (context, row) => Text(row.name),
          maxWidth: 0,
        ),
        throwsAssertionError,
      );
    });

    test('rejects multiple selected ids in single-select mode', () {
      expect(
        () => LdDataTable<_Person, int>(
          paginator: _emptyPaginator(),
          columns: _columns(),
          selectionMode: LdDataTableSelectionMode.single,
          selectedIds: const {1, 2},
          onSelectionChange: (_) {},
        ),
        throwsAssertionError,
      );
    });

    testWidgets('rejects an empty column name', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: [
              LdDataTableColumn<_Person>(
                name: '',
                header: (context) => const Text('Name'),
                cell: (context, row) => Text(row.name),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isA<AssertionError>());
    });

    testWidgets('rejects duplicate column names', (tester) async {
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: [
              ..._columns(),
              LdDataTableColumn<_Person>(
                name: 'name',
                header: (context) => const Text('Again'),
                cell: (context, row) => Text(row.name),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isA<AssertionError>());
    });

    testWidgets('rejects non-positive page size options', (tester) async {
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), pageSizeOptions: const [0, 10])),
      );
      expect(tester.takeException(), isA<AssertionError>());
    });

    testWidgets('retrying after a paginator error recovers the rows', (tester) async {
      var attempts = 0;
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          attempts++;
          if (attempts == 1) throw Exception('Boom');
          return LdListPage<_Person>.fromList(_people);
        },
      );

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();
      expect(find.byType(LdExceptionView), findsOneWidget);

      await tester.tap(find.byKey(const Key('retry-button')));
      await tester.pumpAndSettle();

      expect(attempts, greaterThanOrEqualTo(2));
      expect(find.byType(LdExceptionView), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('a thrown refresh shows the error state and retry recovers', (tester) async {
      final paginator = _ThrowingRefreshPaginator();

      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>(paginator: paginator, columns: _columns())));
      await tester.pumpAndSettle();

      expect(find.text('Name'), findsOneWidget);
      expect(find.byType(LdExceptionView), findsOneWidget);

      paginator.failRefresh = false;
      await tester.tap(find.byKey(const Key('retry-button')));
      await tester.pumpAndSettle();

      expect(find.byType(LdExceptionView), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('retryConfig controls the manual retry affordance', (tester) async {
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => throw Exception('Boom'),
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(paginator: paginator, columns: _columns(), retryConfig: LdRetryConfig.noRetries()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdExceptionView), findsOneWidget);
      expect(find.byKey(const Key('retry-button')), findsNothing);
    });

    testWidgets('empty state refresh recovers rows', (tester) async {
      var attempts = 0;
      final paginator = LdPaginator<_Person, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          attempts++;
          if (attempts == 1) {
            return LdListPage<_Person>(newItems: const [], hasMore: false, total: 0);
          }
          return LdListPage<_Person>.fromList(_people);
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            emptyBuilder: (context, onRefresh) => TextButton(onPressed: onRefresh, child: const Text('Reload')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reload'), findsOneWidget);

      await tester.tap(find.text('Reload'));
      await tester.pumpAndSettle();

      expect(find.text('Reload'), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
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
      await tester.pumpWidget(_wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns())));
      await tester.pumpAndSettle();

      const trimmed = TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false);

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
