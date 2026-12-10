import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class _Row with Identifiable<int> {
  _Row(this.id, this.label, this.quantity);

  @override
  final int id;
  final String label;
  final int quantity;
}

List<_Row> _rows(int count) {
  return List<_Row>.generate(
    count,
    (index) => _Row(index, 'Row $index', index * 3),
    growable: false,
  );
}

List<LdDataTableColumn<_Row>> _columns() {
  return [
    LdDataTableColumn<_Row>(
      name: 'label',
      header: (context) => const Text('Label'),
      cell: (context, row) => Text(row.label),
    ),
    LdDataTableColumn<_Row>(
      name: 'quantity',
      header: (context) => const Text('Quantity'),
      cell: (context, row) => Text('${row.quantity}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap({required Widget child}) {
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
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

/// Gives the table a bounded height, like a desktop pane would.
Widget _wrapBounded(
  Widget child, {
  double width = 800,
  double height = 300,
}) {
  return _wrap(
    child: SizedBox(width: width, height: height, child: child),
  );
}

/// Gives the table unbounded height, like a table inside a scrolling page.
Widget _wrapUnbounded(Widget child, {double width = 800}) {
  return _wrap(
    child: SizedBox(
      width: width,
      child: SingleChildScrollView(child: child),
    ),
  );
}

LdDataTable<_Row, int> _table(List<_Row> rows) {
  return LdDataTable<_Row, int>.fromList(rows: rows, columns: _columns());
}

void main() {
  group('LdDataTable header pinning', () {
    testWidgets('keeps the header visible while the body scrolls vertically', (tester) async {
      final rows = _rows(40);
      await tester.pumpWidget(_wrapBounded(_table(rows)));
      await tester.pumpAndSettle();

      final headerTop = tester.getTopLeft(find.text('Label')).dy;
      expect(find.text('Row 0'), findsOneWidget);

      // Scroll in several steps so the header is checked at multiple offsets.
      for (final step in const [120.0, 160.0, 200.0]) {
        await tester.drag(find.byType(CustomScrollView), Offset(0, -step));
        await tester.pumpAndSettle();

        expect(find.text('Label'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Label')).dy,
          moreOrLessEquals(headerTop),
          reason: 'the header must stay pinned at every scroll offset',
        );
      }

      // The body really moved: the first row has scrolled out of view.
      expect(find.text('Row 0'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Quantity')).dy,
        moreOrLessEquals(headerTop),
      );
    });

    testWidgets('header and body share one horizontal offset', (tester) async {
      final rows = _rows(6);
      await tester.pumpWidget(
        _wrapBounded(_table(rows), width: 120, height: 300),
      );
      await tester.pumpAndSettle();

      final horizontalScrollable = find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.right,
      );
      expect(horizontalScrollable, findsOneWidget);

      final headerX = tester.getTopLeft(find.text('Label')).dx;
      final rowX = tester.getTopLeft(find.text('Row 0')).dx;

      await tester.drag(find.text('Row 0'), const Offset(-80, 0));
      await tester.pumpAndSettle();

      final offset = tester.state<ScrollableState>(horizontalScrollable).position.pixels;
      expect(offset, greaterThan(0), reason: 'the table is wider than the pane');

      final headerAfter = tester.getTopLeft(find.text('Label')).dx;
      final rowAfter = tester.getTopLeft(find.text('Row 0')).dx;

      expect(headerAfter, moreOrLessEquals(headerX - offset));
      expect(rowAfter, moreOrLessEquals(rowX - offset));
      expect(headerAfter - headerX, moreOrLessEquals(rowAfter - rowX));
    });

    testWidgets('short and long tables render in bounded and unbounded parents', (tester) async {
      for (final rows in [_rows(2), _rows(40)]) {
        await tester.pumpWidget(_wrapBounded(_table(rows)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_wrapUnbounded(_table(rows)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('keeps the header visible in the empty state at a bounded height', (tester) async {
      final paginator = LdPaginator<_Row, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async => LdListPage<_Row>(
          newItems: const [],
          hasMore: false,
          total: 0,
        ),
      );

      await tester.pumpWidget(
        _wrapBounded(
          LdDataTable<_Row, int>(paginator: paginator, columns: _columns()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Label'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('LdDataTable header hit area', () {
    List<LdDataTableColumn<_Row>> sortableColumns() {
      return [
        LdDataTableColumn<_Row>(
          name: 'label',
          header: (context) => const Text('Label'),
          cell: (context, row) => Text(row.label),
          sortKey: 'label',
          comparator: (a, b) => a.label.compareTo(b.label),
          semanticsLabel: 'Label',
        ),
        LdDataTableColumn<_Row>(
          name: 'quantity',
          header: (context) => const Text('Quantity'),
          cell: (context, row) => Text('${row.quantity}'),
          alignment: Alignment.centerRight,
        ),
      ];
    }

    testWidgets('a header label aligns with its column cell content', (tester) async {
      for (final sortable in [false, true]) {
        await tester.pumpWidget(
          _wrapBounded(
            LdDataTable<_Row, int>.fromList(
              rows: _rows(3),
              columns: sortable ? sortableColumns() : _columns(),
              // Keep the first Row right below the header.
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(find.text('Label')).dx,
          moreOrLessEquals(tester.getTopLeft(find.text('Row 0')).dx),
          reason: 'a left-aligned header must share the Cell content left edge '
              '(sortable: $sortable)',
        );
      }
    });

    testWidgets('the padded area of a sortable header is tappable', (tester) async {
      final sorts = <LdSortOption<_Row, int>>[];
      await tester.pumpWidget(
        _wrapBounded(
          LdDataTable<_Row, int>.fromList(
            rows: _rows(3),
            columns: sortableColumns(),
            onSortChange: sorts.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cell = tester.getRect(
        find.byKey(const ValueKey('ld-data-table-sort-label')),
      );
      final label = tester.getRect(find.text('Label'));
      final tap = Offset(cell.center.dx, cell.bottom - 2);

      expect(
        tap.dy,
        greaterThan(label.bottom),
        reason: 'the tap must land in the vertical padding below the label',
      );

      final gesture = await tester.startGesture(tap);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(sorts, hasLength(1), reason: 'the whole cell, including its padding, sorts');
      expect(sorts.single.isOn, isTrue);
    });

    testWidgets('the sort header highlight covers the padded cell', (tester) async {
      await tester.pumpWidget(
        _wrapBounded(
          LdDataTable<_Row, int>.fromList(
            rows: _rows(3),
            columns: sortableColumns(),
            onSortChange: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sortHeader = find.byKey(const ValueKey('ld-data-table-sort-label'));
      final highlight = find.descendant(of: sortHeader, matching: find.byType(Container)).first;
      final cell = tester.getRect(sortHeader);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await tester.pump();
      await mouse.moveTo(Offset(cell.center.dx, cell.bottom - 2));
      await tester.pumpAndSettle();

      expect(tester.widget<Container>(highlight).color, isNotNull);
      expect(
        tester.getSize(highlight).height,
        moreOrLessEquals(cell.height),
        reason: 'hovering the padding must highlight the whole cell',
      );
    });
  });
}
