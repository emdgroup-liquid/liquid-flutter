import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name, this.quantity);

  @override
  final int id;
  final String name;
  final int quantity;
}

/// The translucent rectangle a marquee drag paints over the body.
Finder get _marquee => find.byKey(const ValueKey('ld-data-table-marquee'));

/// Deliberately not in alphabetical order so local sorting is observable.
const _people = [_Person(1, 'Christina', 7), _Person(2, 'Bob', 12), _Person(3, 'Alice', 3)];

const _allIds = {1, 2, 3};

List<LdDataTableColumn<_Person>> _columns() {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      sortKey: 'person_name',
      comparator: (a, b) => a.name.compareTo(b.name),
      semanticsLabel: 'Name',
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
  LdDataTableSelectionMode selectionMode = LdDataTableSelectionMode.multi,
  bool showSelectionControls = true,
  Set<int>? selectedIds,
  ValueChanged<Set<int>>? onSelectionChange,
  LdDataTableRowPressed<_Person>? onRowPressed,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: rows,
    columns: _columns(),
    layout: layout,
    selectionMode: selectionMode,
    showSelectionControls: showSelectionControls,
    selectedIds: selectedIds,
    onSelectionChange: onSelectionChange,
    onRowPressed: onRowPressed,
  );
}

/// The selection control of a Row by its position in the table.
///
/// Index `0` is the header (table) or select-all (compact rows) control, so
/// Row `n` is at `n + 1` because the list builds in display order.
Finder _rowControl(int position) => find.byType(LdCheckbox).at(position + 1);

Finder _rowRadio(int position) => find.byType(LdRadio).at(position);

Finder get _selectAllControl => find.byKey(const ValueKey('ld-data-table-select-all'));

bool _isChecked(WidgetTester tester, Finder finder) {
  final widget = tester.widget(finder);
  if (widget is LdCheckbox) return widget.checked ?? false;
  if (widget is LdRadio) return widget.checked;
  throw StateError('Not a selection control: $widget');
}

/// Vertical position of each Row's name, used to assert display order.
List<String> _visibleOrder(WidgetTester tester) {
  final entries = [for (final person in _people) MapEntry(person.name, tester.getTopLeft(find.text(person.name)).dy)]
    ..sort((a, b) => a.value.compareTo(b.value));
  return [for (final entry in entries) entry.key];
}

void main() {
  group('LdDataTable selection', () {
    testWidgets('multi-select renders a checkbox per Row plus a select-all', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      expect(find.byType(LdCheckbox), findsNWidgets(_people.length + 1));
      expect(find.byType(LdRadio), findsNothing);
      expect(_selectAllControl, findsOneWidget);

      await tester.tap(_rowControl(1));
      await tester.pumpAndSettle();

      expect(reported, hasLength(1));
      expect(reported.single, {2});
    });

    testWidgets('selection controls are only rendered when changes are reported', (tester) async {
      await tester.pumpWidget(_wrap(_table()));
      await tester.pumpAndSettle();

      expect(find.byType(LdCheckbox), findsNothing);
      expect(find.byType(LdRadio), findsNothing);
      expect(_selectAllControl, findsNothing);
    });

    testWidgets('single-select renders radios and keeps one selected id', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(_table(selectionMode: LdDataTableSelectionMode.single, onSelectionChange: reported.add)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdRadio), findsNWidgets(_people.length));
      expect(find.byType(LdCheckbox), findsNothing);
      expect(_selectAllControl, findsNothing, reason: 'selecting all Rows would contradict single-select');

      await tester.tap(_rowRadio(1));
      await tester.pumpAndSettle();
      expect(reported.last, {2});
      expect(_isChecked(tester, _rowRadio(1)), isTrue);

      await tester.tap(_rowRadio(2));
      await tester.pumpAndSettle();
      expect(reported.last, {3}, reason: 'selecting another Row replaces the selection');
      expect(_isChecked(tester, _rowRadio(2)), isTrue);
      expect(_isChecked(tester, _rowRadio(1)), isFalse);
    });

    testWidgets('tapping the Row body activates it without toggling selection', (tester) async {
      _Person? pressed;
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(_table(onSelectionChange: reported.add, onRowPressed: (context, row) => pressed = row)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();

      expect(pressed?.id, 2);
      expect(reported, isEmpty, reason: 'the body tap must not toggle selection');
      expect(_isChecked(tester, _rowControl(1)), isFalse);
    });

    testWidgets('the selection control toggles only its own Row', (tester) async {
      _Person? pressed;
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(_table(onSelectionChange: reported.add, onRowPressed: (context, row) => pressed = row)),
      );
      await tester.pumpAndSettle();

      await tester.tap(_rowControl(1));
      await tester.pumpAndSettle();

      expect(pressed, isNull, reason: 'the control must not run the primary action');
      expect(reported.last, {2});
      expect(_isChecked(tester, _rowControl(1)), isTrue);
      expect(_isChecked(tester, _rowControl(0)), isFalse);
      expect(_isChecked(tester, _rowControl(2)), isFalse);
    });

    testWidgets('the header control selects and deselects all loaded Rows', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await tester.tap(_selectAllControl);
      await tester.pumpAndSettle();

      expect(reported.last, _allIds);
      expect(_isChecked(tester, _selectAllControl), isTrue);

      await tester.tap(_selectAllControl);
      await tester.pumpAndSettle();

      expect(reported.last, isEmpty);
      expect(_isChecked(tester, _selectAllControl), isFalse);
    });

    testWidgets('shift-click selects a contiguous range from the last toggled Row', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      // Anchor on the first Row (Christina, id 1).
      await tester.tap(_rowControl(0));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(_rowControl(2));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported.last, _allIds, reason: 'the range runs from the anchor to the shift-clicked Row');
      expect(_isChecked(tester, _rowControl(1)), isTrue);
    });

    testWidgets('reflects controlled ids and reports changes without mutating them', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(selectedIds: const {2}, onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      expect(_isChecked(tester, _rowControl(1)), isTrue);
      expect(_isChecked(tester, _rowControl(0)), isFalse);

      await tester.tap(_rowControl(0));
      await tester.pumpAndSettle();

      expect(reported.last, {1, 2});
      expect(
        _isChecked(tester, _rowControl(0)),
        isFalse,
        reason: 'a controlled selection only changes when the parent provides new ids',
      );

      await tester.pumpWidget(_wrap(_table(selectedIds: reported.last, onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      expect(_isChecked(tester, _rowControl(0)), isTrue);
      expect(_isChecked(tester, _rowControl(1)), isTrue);
    });

    testWidgets('releasing a controlled selection keeps the last controlled ids internally', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(selectedIds: const {2}, onSelectionChange: reported.add)));
      await tester.pumpAndSettle();
      expect(_isChecked(tester, _rowControl(1)), isTrue);

      // Drop control: the table seeds its internal selection with the ids it
      // was displaying and continues to operate on them.
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();
      expect(_isChecked(tester, _rowControl(1)), isTrue);

      await tester.tap(find.text('Christina'));
      await tester.pumpAndSettle();
      expect(reported.last, {1, 2});
    });

    testWidgets('the select-all control only covers loaded Rows', (tester) async {
      final reported = <Set<int>>[];
      final all = [..._people, const _Person(4, 'Dora', 1), const _Person(5, 'Elias', 2)];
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
            // Paged mode keeps later pages out of the loaded set, which is what
            // this test is about. Scroll mode intentionally prefetches gaps.
            pagination: LdDataTablePaginationMode.paged,
            onSelectionChange: reported.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only the first page is loaded.
      expect(find.text('Elias'), findsNothing);

      await tester.tap(_selectAllControl);
      await tester.pumpAndSettle();

      expect(reported.last, {1, 2}, reason: 'select-all must not reach Rows on pages that are not loaded');
    });

    testWidgets('the selection column keeps the header and rows aligned', (tester) async {
      await tester.pumpWidget(_wrap(_table(onSelectionChange: (_) {})));
      await tester.pumpAndSettle();

      final headerControl = tester.getTopLeft(_selectAllControl);
      final rowControl = tester.getTopLeft(find.byKey(const ValueKey('ld-data-table-select-1')));

      expect(rowControl.dx, moreOrLessEquals(headerControl.dx));
      expect(
        tester.getTopLeft(find.text('Name')).dx,
        moreOrLessEquals(tester.getTopLeft(find.text('Christina')).dx),
        reason: 'the header and its cells share the selection column offset',
      );
      expect(
        tester.getTopLeft(find.text('Name')).dx,
        greaterThan(rowControl.dx),
        reason: 'the selection column precedes the data Columns',
      );
    });

    testWidgets('selection maps to row ids while the table is sorted', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      expect(_visibleOrder(tester), ['Christina', 'Bob', 'Alice']);

      // Sort ascending by name: Alice, Bob, Christina.
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(_visibleOrder(tester), ['Alice', 'Bob', 'Christina']);

      await tester.tap(_rowControl(0));
      await tester.pumpAndSettle();

      expect(reported.last, {3}, reason: 'the topmost Row after sorting is Alice with id 3');
      expect(_isChecked(tester, _rowControl(2)), isFalse);
    });

    testWidgets('selection controls can be hidden and shown again', (tester) async {
      await tester.pumpWidget(_wrap(_table(showSelectionControls: false, onSelectionChange: (_) {})));
      await tester.pumpAndSettle();
      expect(find.byType(LdCheckbox), findsNothing);

      await tester.pumpWidget(_wrap(_table(onSelectionChange: (_) {})));
      await tester.pumpAndSettle();
      expect(find.byType(LdCheckbox), findsNWidgets(_people.length + 1));

      await tester.pumpWidget(_wrap(_table(showSelectionControls: false, onSelectionChange: (_) {})));
      await tester.pumpAndSettle();
      expect(find.byType(LdCheckbox), findsNothing);
    });

    testWidgets('compact rows render selection controls and a select-all', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add), platform: LdPlatform.ios));
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(find.byType(LdCheckbox), findsNWidgets(_people.length + 1));
      expect(_selectAllControl, findsOneWidget);

      await tester.tap(_selectAllControl);
      await tester.pumpAndSettle();
      expect(reported.last, _allIds);

      // Toggle Bob off again from his card control.
      await tester.tap(_rowControl(1));
      await tester.pumpAndSettle();
      expect(reported.last, {1, 3});
    });

    testWidgets('compact single-select renders radios without a select-all', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(
          _table(selectionMode: LdDataTableSelectionMode.single, onSelectionChange: reported.add),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(find.byType(LdRadio), findsNWidgets(_people.length));
      expect(find.byType(LdCheckbox), findsNothing);

      await tester.tap(_rowRadio(2));
      await tester.pumpAndSettle();
      expect(reported.last, {3});
    });

    testWidgets('a compact Row body still only activates', (tester) async {
      _Person? pressed;
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(
          _table(onSelectionChange: reported.add, onRowPressed: (context, row) => pressed = row),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();

      expect(pressed?.id, 2);
      expect(reported, isEmpty);
    });

    testWidgets('compact selection controls still render alongside a primary Row action', (tester) async {
      _Person? pressed;
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(
          _table(onSelectionChange: reported.add, onRowPressed: (context, row) => pressed = row),
          platform: LdPlatform.ios,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdCard), findsNWidgets(_people.length));
      expect(find.byType(LdCheckbox), findsNWidgets(_people.length + 1));

      await tester.tap(_rowControl(1));
      await tester.pumpAndSettle();

      expect(reported.last, {2});
      expect(pressed, isNull, reason: 'tapping the selection control must not activate the primary action');
    });

    testWidgets('the whole header selection cell toggles select-all', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      final control = tester.getRect(_selectAllControl);
      // Left of the checkbox, inside the cell's horizontal padding.
      await tester.tapAt(Offset(control.left - 6, control.center.dy));
      await tester.pumpAndSettle();

      expect(reported.last, _allIds, reason: 'the padded cell is the hit target');
    });

    testWidgets('the whole Row selection cell toggles the Row', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      final row = tester.getRect(find.byKey(const ValueKey('ld-data-table-row-1')));
      // Inside the Row's leading cell padding and vertical padding, away from
      // the small checkbox itself.
      await tester.tapAt(Offset(row.left + 5, row.top + 2));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.tapAt(Offset(row.left + 5, row.bottom - 2));
      await tester.pumpAndSettle();
      expect(reported.last, isEmpty, reason: 'the full Row height is tappable');
    });

    testWidgets('a compact Row selection cell is tappable next to the control', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add), platform: LdPlatform.ios));
      await tester.pumpAndSettle();

      final control = tester.getRect(_rowControl(1));
      await tester.tapAt(Offset(control.right + 4, control.center.dy));
      await tester.pumpAndSettle();

      expect(reported.last, {2});
    });

    testWidgets('a compact Row selection cell spans the whole card height', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add), platform: LdPlatform.ios));
      await tester.pumpAndSettle();

      final control = tester.getRect(_rowControl(1));
      final card = tester.getRect(find.byKey(const ValueKey('ld-data-table-row-2')));
      expect(
        control.bottom,
        lessThan(card.bottom - 8),
        reason: 'the card is taller than its title line, so the tap lands below it',
      );

      await tester.tapAt(Offset(control.center.dx, card.bottom - 4));
      await tester.pumpAndSettle();

      expect(reported.last, {2}, reason: 'the full card height is tappable');
    });

    testWidgets('checking a box does not light the Row focus ring', (tester) async {
      await tester.pumpWidget(_wrap(_table(onSelectionChange: (_) {})));
      await tester.pumpAndSettle();

      final ring = find.byKey(const ValueKey('ld-data-table-row-focus-2'));
      expect(ring, findsNothing);

      await tester.tap(_rowControl(1));
      await tester.pumpAndSettle();

      expect(ring, findsNothing, reason: 'the Row ring follows primary focus, not a focused descendant');
    });

    testWidgets('selected Rows are tinted in light and dark themes', (tester) async {
      for (final brightness in [LdThemeBrightnessMode.light, LdThemeBrightnessMode.dark]) {
        await tester.pumpWidget(
          _wrap(
            _table(selectedIds: const {2}, onSelectionChange: (_) {}),
            brightnessMode: brightness,
          ),
        );
        await tester.pumpAndSettle();

        Color rowColor(String name) {
          final container = tester.widget<Container>(
            find.ancestor(of: find.text(name), matching: find.byType(Container)).first,
          );
          return container.color!;
        }

        expect(rowColor('Bob'), isNot(rowColor('Christina')), reason: 'the selected Row is tinted in $brightness');
        expect(rowColor('Christina'), rowColor('Alice'));
      }
    });
  });

  group('LdDataTable Row body selection', () {
    testWidgets('a plain body tap toggles selection when there is no primary action', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(reported.last, {2});

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(reported.last, isEmpty);
    });

    testWidgets('shift-click on the Row body extends the range from the anchor', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Christina'));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.text('Alice'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported.last, _allIds);
    });

    testWidgets('Cmd-click on the Row body toggles just that Row', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Christina'));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);

      expect(reported.last, {1, 2});

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

      expect(reported.last, {1}, reason: 'Ctrl toggles the same Row off');
    });

    testWidgets('a provided primary action still wins a plain body tap', (tester) async {
      final reported = <Set<int>>[];
      _Person? pressed;
      await tester.pumpWidget(
        _wrap(_table(onSelectionChange: reported.add, onRowPressed: (context, row) => pressed = row)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();

      expect(pressed?.id, 2);
      expect(reported, isEmpty);
    });

    testWidgets('Compact Rows support a shift-click range', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add), platform: LdPlatform.ios));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Christina'));
      await tester.pumpAndSettle();
      expect(reported.last, {1});

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported.last, {1, 2});
    });
  });

  group('LdDataTable marquee selection', () {
    testWidgets('Shift+drag selects every Row the marquee intersects', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.text('Christina'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();

      expect(_marquee, findsOneWidget, reason: 'the marquee rectangle is painted');

      await gesture.up();
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported.last, {1, 2});
      expect(_marquee, findsNothing);
    });

    testWidgets('a marquee unions with the selection at drag start', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(_wrap(_table(selectedIds: const {3}, onSelectionChange: reported.add)));
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.text('Christina'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported.last, _allIds, reason: 'the dragged Rows are added to the old selection');
    });

    testWidgets('single-select does not marquee', (tester) async {
      final reported = <Set<int>>[];
      await tester.pumpWidget(
        _wrap(_table(selectionMode: LdDataTableSelectionMode.single, onSelectionChange: reported.add)),
      );
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.text('Christina'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();

      expect(_marquee, findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reported, isEmpty, reason: 'single-select only replaces through its control');
    });
  });
}
