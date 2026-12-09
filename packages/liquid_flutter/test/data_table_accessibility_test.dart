import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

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

List<LdDataTableColumn<_Person>> _columns({bool sortableName = true}) {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      sortKey: sortableName ? 'person_name' : null,
      comparator: sortableName ? (a, b) => a.name.compareTo(b.name) : null,
      semanticsLabel: sortableName ? 'Name' : null,
    ),
    LdDataTableColumn<_Person>(
      name: 'quantity',
      header: (context) => const Text('Quantity'),
      cell: (context, row) => Text('${row.quantity}'),
      alignment: Alignment.centerRight,
      semanticsLabel: 'Quantity',
    ),
  ];
}

Widget _wrap(
  Widget child, {
  LdPlatform platform = LdPlatform.macos,
  double width = 800,
  double height = 480,
  double textScale = 1.0,
}) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    theme: LdTheme()..platform = platform,
    size: LdThemeSize.m,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      ),
    ),
  );
}

List<Widget> _actions(BuildContext context, _Person row) {
  return [
    LdButton.ghost(
      size: LdSize.s,
      onPressed: () {},
      child: const Icon(LucideIcons.pencil),
    ),
  ];
}

LdDataTable<_Person, int> _table({
  bool selection = false,
  LdDataTableLayout layout = LdDataTableLayout.auto,
  LdDataTableRowPressed<_Person>? onRowPressed,
  LdDataTableRowActions<_Person>? rowActions,
  bool reorderable = false,
  void Function(_Person row, int from, int to)? onReorder,
  LdSortOption<_Person, int>? sort,
  LdDataTablePaginationMode pagination = LdDataTablePaginationMode.scroll,
  List<int>? pageSizeOptions,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: _people,
    columns: _columns(),
    layout: layout,
    showSelectionControls: selection,
    selectedIds: selection ? {1} : null,
    onSelectionChange: selection ? (_) {} : null,
    onRowPressed: onRowPressed,
    rowActions: rowActions,
    sort: sort,
    reorderable: reorderable,
    onReorder: onReorder,
    pagination: pagination,
    pageSizeOptions: pageSizeOptions,
    onPageSizeChanged: pageSizeOptions == null ? null : (_) {},
  );
}

/// A controlled sort that owns the manual order, which is what enables grips.
LdSortOption<_Person, int> _reorderSort() {
  return LdSortOption<_Person, int>(
    name: 'manual',
    label: (context) => 'Manual',
    icon: (context) => const SizedBox.shrink(),
    isOn: true,
    supportsReorder: true,
  );
}

/// The semantics container owned by a Row, where its selected state and primary
/// action are exposed. The inner touchable surface creates its own focus node,
/// so the test has to target the container explicitly.
Finder _row(int id) => find.byKey(ValueKey('ld-data-table-row-semantics-$id'));

void main() {
  group('LdDataTable accessibility semantics', () {
    testWidgets('header cells are exposed as headers', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_wrap(_table()));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Quantity')),
          isSemantics(isHeader: true, label: 'Quantity'),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('sortable headers announce their label and sort direction', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_wrap(_table()));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(
            isHeader: true,
            isButton: true,
            label: 'Name',
            value: 'not sorted',
            hasTapAction: true,
          ),
        );

        await tester.tap(find.text('Name'));
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(
            isHeader: true,
            isButton: true,
            label: 'Name',
            value: 'ascending',
            hasTapAction: true,
          ),
        );

        await tester.tap(find.text('Name'));
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.bySemanticsLabel('Name')),
          isSemantics(
            isHeader: true,
            isButton: true,
            label: 'Name',
            value: 'descending',
            hasTapAction: true,
          ),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('rows expose their selected state in the table layout', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_wrap(_table(selection: true)));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(_row(1)),
          isSemantics(isSelected: true),
        );
        expect(
          tester.getSemantics(_row(2)),
          isSemantics(isSelected: false),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('compact rows expose their selected state', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(
            _table(selection: true, layout: LdDataTableLayout.cards),
            platform: LdPlatform.ios,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(_row(1)),
          isSemantics(isSelected: true),
        );
        expect(
          tester.getSemantics(_row(2)),
          isSemantics(isSelected: false),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('row activation is announced as an actionable button', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(_table(onRowPressed: (context, row) {})),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(_row(1)),
          isSemantics(isButton: true, hasTapAction: true),
        );
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('reordering announces the new position and skips no-op drops', (tester) async {
      final announcements = <String>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        (message) async {
          if (message is Map && message['type'] == 'announce') {
            final data = message['data'];
            if (data is Map && data['message'] is String) {
              announcements.add(data['message'] as String);
            }
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        );
      });

      final calls = <(int id, int from, int to)>[];
      await tester.pumpWidget(
        _wrap(
          _table(
            sort: _reorderSort(),
            reorderable: true,
            onReorder: (row, from, to) => calls.add((row.id, from, to)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Drop the first Row above the third Row: a real move.
      final from = tester.getCenter(find.byKey(const ValueKey('ld-data-table-reorder-grip-1')));
      final target = tester.getRect(find.byKey(const ValueKey('ld-data-table-reorder-grip-3')));
      final gesture = await tester.startGesture(from);
      await tester.pump();
      await gesture.moveTo(Offset(target.center.dx, target.top + 2));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(calls, [(1, 0, 2)]);
      expect(announcements, hasLength(1));
      expect(announcements.single, contains('3'));

      // Dropping a Row where it started is a no-op and must stay silent.
      announcements.clear();
      final stay = tester.getCenter(find.byKey(const ValueKey('ld-data-table-reorder-grip-2')));
      final noop = await tester.startGesture(stay);
      await tester.pump();
      await noop.moveTo(stay);
      await tester.pump();
      await noop.up();
      await tester.pumpAndSettle();

      expect(announcements, isEmpty);
    });

    testWidgets('reorder grip is an announced control', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(_table(sort: _reorderSort(), reorderable: true, onReorder: (row, from, to) {})),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Reorder row').first),
          isSemantics(label: 'Reorder row', isButton: true),
        );
      } finally {
        semantics.dispose();
      }
    });
  });

  group('LdDataTable large text', () {
    for (final scale in [2.0, 3.0]) {
      testWidgets('table layout renders without overflow at text scale $scale', (tester) async {
        await tester.pumpWidget(
          _wrap(
            _table(
              selection: true,
              rowActions: _actions,
              sort: _reorderSort(),
              reorderable: true,
              onReorder: (row, from, to) {},
              pagination: LdDataTablePaginationMode.paged,
              pageSizeOptions: const [10, 25],
            ),
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Reach the paged footer controls too.
        expect(find.byKey(const ValueKey('ld-data-table-next-page')), findsOneWidget);
      });

      testWidgets('paged footer stays laid out on a narrow pane at text scale $scale', (tester) async {
        await tester.pumpWidget(
          _wrap(
            _table(
              pagination: LdDataTablePaginationMode.paged,
              pageSizeOptions: const [10, 25],
            ),
            width: 360,
            height: 640,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('ld-data-table-range')), findsOneWidget);
      });

      testWidgets('compact layout renders without overflow at text scale $scale', (tester) async {
        await tester.pumpWidget(
          _wrap(
            _table(
              selection: true,
              rowActions: _actions,
              sort: _reorderSort(),
              reorderable: true,
              onReorder: (row, from, to) {},
              layout: LdDataTableLayout.cards,
              pagination: LdDataTablePaginationMode.paged,
            ),
            platform: LdPlatform.ios,
            width: 360,
            height: 640,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
