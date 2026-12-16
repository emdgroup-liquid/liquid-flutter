import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name);

  @override
  final int id;
  final String name;
}

const _people = [_Person(1, 'Christina'), _Person(2, 'Bob'), _Person(3, 'Alice')];

const _allIds = {1, 2, 3};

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
  ];
}

Widget _wrap(
  Widget child, {
  LdPlatform platform = LdPlatform.macos,
  LdThemeBrightnessMode brightnessMode = LdThemeBrightnessMode.light,
  double width = 800,
  double height = 480,
}) {
  ldDisableAnimations = true;
  return MaterialApp(
    localizationsDelegates: const [LiquidLocalizations.delegate],
    home: Scaffold(
      body: LdThemeProvider(
        theme: LdTheme()..platform = platform,
        brightnessMode: brightnessMode,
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

LdDataTable<_Person, int> _table({
  List<_Person> rows = _people,
  LdDataTableLayout layout = LdDataTableLayout.auto,
  LdTableDensity density = LdTableDensity.normal,
  bool sortable = false,
  LdDataTableSelectionMode selectionMode = LdDataTableSelectionMode.multi,
  Set<int>? selectedIds,
  ValueChanged<Set<int>>? onSelectionChange,
  LdDataTableRowPressed<_Person>? onRowPressed,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: rows,
    columns: _columns(sortable: sortable),
    layout: layout,
    density: density,
    selectionMode: selectionMode,
    selectedIds: selectedIds,
    onSelectionChange: onSelectionChange,
    onRowPressed: onRowPressed ?? (context, row) {},
  );
}

Finder _rowFinder(int id) => find.byKey(ValueKey('ld-data-table-row-$id'));

Finder _focusIndicator(int id) => find.byKey(ValueKey('ld-data-table-row-focus-$id'));

FocusNode _rowNode(WidgetTester tester, int id) {
  final surface = tester.widget<LdTouchableSurface>(_rowFinder(id));
  return surface.focusNode!;
}

/// Gives [id] primary focus the way clicking or tabbing would.
Future<void> _focusRow(WidgetTester tester, int id) async {
  _rowNode(tester, id).requestFocus();
  await tester.pumpAndSettle();
}

bool _hasPrimaryFocus(WidgetTester tester, int id) => _rowNode(tester, id).hasPrimaryFocus;

FocusNode _selectionRowNode(WidgetTester tester, int id) {
  final focus = tester.widget<Focus>(find.descendant(of: _rowFinder(id), matching: find.byType(Focus)).first);
  return focus.focusNode!;
}

/// The number of Rows that currently hold primary focus.
int _focusedRowCount(WidgetTester tester) {
  var count = 0;
  for (final surface in tester.widgetList<LdTouchableSurface>(find.byType(LdTouchableSurface))) {
    if (surface.focusNode?.hasPrimaryFocus ?? false) count++;
  }
  return count;
}

Future<void> _pressModifierWith(WidgetTester tester, LogicalKeyboardKey modifier, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

void main() {
  group('LdDataTable row focus', () {
    testWidgets('arrow keys, Home and End move focus in the table layout', (tester) async {
      await tester.pumpWidget(_wrap(_table()));
      await tester.pumpAndSettle();

      await _focusRow(tester, 1);
      expect(_hasPrimaryFocus(tester, 1), isTrue);
      expect(_focusedRowCount(tester), 1, reason: 'exactly one Row holds focus at a time');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 2), isTrue);
      expect(_hasPrimaryFocus(tester, 1), isFalse);
      expect(_focusedRowCount(tester), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 3), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 3), isTrue, reason: 'arrowing past the last loaded Row keeps focus on it');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 2), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 1), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 3), isTrue);
    });

    testWidgets('Compact Rows use the same keyboard navigation', (tester) async {
      await tester.pumpWidget(_wrap(_table(), platform: LdPlatform.ios));
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));

      await _focusRow(tester, 1);
      expect(_hasPrimaryFocus(tester, 1), isTrue);
      expect(_focusedRowCount(tester), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 2), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 3), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 2), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(_hasPrimaryFocus(tester, 1), isTrue);
    });

    testWidgets('Enter and Space activate the focused Row', (tester) async {
      final pressed = <int>[];
      await tester.pumpWidget(_wrap(_table(onRowPressed: (context, row) => pressed.add(row.id))));
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pressed, [2]);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(pressed, [2, 2], reason: 'Space activates the same focused Row');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pressed, [2, 2, 1]);
    });

    testWidgets('Compact Rows activate on Enter too', (tester) async {
      final pressed = <int>[];
      await tester.pumpWidget(
        _wrap(_table(onRowPressed: (context, row) => pressed.add(row.id)), platform: LdPlatform.ios),
      );
      await tester.pumpAndSettle();

      await _focusRow(tester, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(pressed, [3]);
    });

    testWidgets('Enter and Space activate a selection-only Row', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSelectionChange: reported.add)),
      );
      await tester.pumpAndSettle();

      final node = _selectionRowNode(tester, 2);
      node.requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(reported.last, {2});

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(reported.last, isEmpty);
    });

    testWidgets('Enter activates a selection-only Compact Row', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(rows: _people, columns: _columns(), onSelectionChange: reported.add),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      final node = _selectionRowNode(tester, 2);
      node.requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(reported.last, {2});
    });

    testWidgets('Tab reaches the Rows from outside the table', (tester) async {
      await tester.pumpWidget(_wrap(_table()));
      await tester.pumpAndSettle();

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(
        [
          for (final person in _people)
            if (_hasPrimaryFocus(tester, person.id)) person.id,
        ],
        hasLength(1),
        reason: 'the table is keyboard reachable',
      );
    });

    testWidgets('the focused Row is visibly indicated in light and dark themes', (tester) async {
      for (final brightness in [LdThemeBrightnessMode.light, LdThemeBrightnessMode.dark]) {
        await tester.pumpWidget(_wrap(_table(), brightnessMode: brightness));
        await tester.pumpAndSettle();

        expect(_focusIndicator(2), findsNothing);

        await _focusRow(tester, 2);

        expect(_focusIndicator(2), findsOneWidget);
        expect(_focusIndicator(1), findsNothing);
        expect(_focusIndicator(3), findsNothing);

        final ring = tester.widget<DecoratedBox>(
          find.descendant(of: _focusIndicator(2), matching: find.byType(DecoratedBox)).first,
        );
        final decoration = ring.decoration as BoxDecoration;
        final border = decoration.border as Border;
        expect(
          border.top.color,
          isNot(Colors.transparent),
          reason: 'the focus ring must paint a visible colour in $brightness',
        );

        // Reset so the next theme starts unfocused.
        _rowNode(tester, 2).unfocus();
        await tester.pump();
      }
    });
  });

  group('LdDataTable keyboard selection', () {
    testWidgets('Cmd+A selects every loaded Row and keeps Row focus', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);

      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyA);

      expect(reported.last, _allIds);
      expect(_hasPrimaryFocus(tester, 2), isTrue, reason: 'selecting must not move focus out of the focused Row');
      expect(_focusedRowCount(tester), 1);
    });

    testWidgets('Ctrl+A selects every loaded Row as well', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await _focusRow(tester, 1);

      await _pressModifierWith(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyA);

      expect(reported.last, _allIds);
    });

    testWidgets('Cmd+A is a no-op when selection is disabled', (tester) async {
      final pressed = <int>[];
      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>.fromList(
            rows: _people,
            columns: _columns(),
            onRowPressed: (context, row) => pressed.add(row.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCheckbox), findsNothing);

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyA);

      expect(pressed, isEmpty, reason: 'Cmd+A is not a row activation');
      expect(find.byType(LdCheckbox), findsNothing);
      expect(_hasPrimaryFocus(tester, 1), isTrue);
    });

    testWidgets('Cmd+A only covers loaded Rows', (tester) async {
      final reported = <Set<int>>[];
      final all = [..._people, const _Person(4, 'Dora'), const _Person(5, 'Elias')];
      final paginator = LdPaginator<_Person, int>(
        pageSize: 2,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          final end = math.min(parameters.offset + parameters.pageSize, all.length);
          return LdListPage<_Person>(
            newItems: all.sublist(parameters.offset, end),
            hasMore: end < all.length,
            total: all.length,
          );
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            onSelectionChange: reported.add,
            onRowPressed: (context, row) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _focusRow(tester, 1);
      await _pressModifierWith(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyA);

      expect(reported.last, {1, 2});
    });
  });

  group('LdDataTable focus persistence', () {
    testWidgets('focus survives a selection change', (tester) async {
      await tester.pumpWidget(_wrap(_table(selectedIds: const {}, onSelectionChange: (_) {})));
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);

      await tester.pumpWidget(_wrap(_table(selectedIds: const {2}, onSelectionChange: (_) {})));
      await tester.pumpAndSettle();

      expect(_hasPrimaryFocus(tester, 2), isTrue);
      expect(_focusedRowCount(tester), 1);
    });

    testWidgets('focus survives Rows being added below the focused Row', (tester) async {
      await tester.pumpWidget(_wrap(_table()));
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);

      await tester.pumpWidget(_wrap(_table(rows: [..._people, const _Person(4, 'Dora')])));
      await tester.pumpAndSettle();

      expect(_hasPrimaryFocus(tester, 2), isTrue);
    });

    testWidgets('focus falls back to the nearest loaded Row when it disappears', (tester) async {
      final all = [..._people, const _Person(4, 'Dora'), const _Person(5, 'Elias'), const _Person(6, 'Finn')];
      final paginator = LdPaginator<_Person, int>(
        pageSize: 3,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          final end = math.min(parameters.offset + parameters.pageSize, all.length);
          return LdListPage<_Person>(
            newItems: all.sublist(parameters.offset, end),
            hasMore: end < all.length,
            total: all.length,
          );
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Person, int>(
            paginator: paginator,
            columns: _columns(),
            pagination: LdDataTablePaginationMode.paged,
            onRowPressed: (context, row) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _focusRow(tester, 2);
      expect(_hasPrimaryFocus(tester, 2), isTrue);

      await tester.tap(find.byKey(const ValueKey('ld-data-table-next-page')));
      await tester.pumpAndSettle();

      expect(_rowFinder(2), findsNothing, reason: 'the focused Row left the page');
      expect(_hasPrimaryFocus(tester, 5), isTrue, reason: 'the Row at the same position of the new page takes focus');
      expect(_focusedRowCount(tester), 1);
    });
  });
}
