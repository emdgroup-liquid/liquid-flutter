import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/liquid_flutter_test_utils.dart';
import 'package:liquid_flutter_test_utils/ld_frame_options.dart';

class _Ticket with Identifiable<int> {
  const _Ticket(this.id, this.title, this.status, this.note, this.amount);

  @override
  final int id;
  final String title;
  final String status;
  final String note;
  final int amount;
}

const _shortRows = [
  _Ticket(1, 'Alice', 'Open', 'Ready', 3),
  _Ticket(2, 'Bob', 'In review', 'Blocked', 12),
  _Ticket(3, 'Christina', 'Done', 'Shipped', 7),
];

const _longRows = [
  _Ticket(
    1,
    'Reconcile the quarterly vendor invoices for the northern region',
    'Open',
    'Waiting for the finance team to confirm the corrected totals before the next review',
    1280,
  ),
  _Ticket(2, 'Bob', 'In review', 'Blocked', 12),
  _Ticket(3, 'Christina', 'Done', 'Shipped', 7),
];

List<LdDataTableColumn<_Ticket>> _columns() {
  return [
    LdDataTableColumn<_Ticket>(
      name: 'title',
      header: (context) => const Text('Title'),
      cell: (context, row) => Text(row.title),
    ),
    LdDataTableColumn<_Ticket>(
      name: 'status',
      header: (context) => const Text('Status'),
      cell: (context, row) => Text(row.status),
    ),
    LdDataTableColumn<_Ticket>(
      name: 'note',
      header: (context) => const Text('Note'),
      cell: (context, row) => Text(row.note),
      maxWidth: 160,
    ),
    LdDataTableColumn<_Ticket>(
      name: 'amount',
      header: (context) => const Text('Amount'),
      cell: (context, row) => Text('${row.amount}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _table(
  List<_Ticket> rows, {
  required LdDataTableLayout layout,
}) {
  return Padding(
    padding: const EdgeInsets.all(16),
    child: LdDataTable<_Ticket, int>.fromList(
      rows: rows,
      columns: _columns(),
      layout: layout,
    ),
  );
}

/// Roots the captured tree at the visible layout so the offstage measurement
/// tree does not leak into the golden.
Finder _visibleTableRoot(WidgetTester tester, Widget widget) {
  return find.byType(SingleChildScrollView);
}

/// Compact Rows have no horizontal scroll view; their visible root is the body.
Finder _visibleCompactRoot(WidgetTester tester, Widget widget) {
  return find.byType(CustomScrollView);
}

void main() {
  testGoldens("LdDataTable Golden", (WidgetTester tester) async {
    await multiGolden(tester, "LdDataTable", {
      "Table Short": (tester, place) async {
        await place(_table(_shortRows, layout: LdDataTableLayout.table));
      },
      "Table Long": (tester, place) async {
        await place(_table(_longRows, layout: LdDataTableLayout.table));
      },
      "Compact Rows Short": (tester, place) async {
        await place(_table(_shortRows, layout: LdDataTableLayout.cards));
      },
      "Compact Rows Long": (tester, place) async {
        await place(_table(_longRows, layout: LdDataTableLayout.cards));
      },
    }, frameScenarios: const [
      LdFrameOptions(
        label: 'desktop',
        platform: LdPlatform.macos,
        width: 500,
        height: 700,
      ),
      LdFrameOptions(
        label: 'mobile',
        platform: LdPlatform.ios,
        width: 390,
        height: 700,
      ),
    ], widgetTreeOptionsOverrides: {
      "Table Short": WidgetTreeOptions(findWidget: _visibleTableRoot),
      "Table Long": WidgetTreeOptions(findWidget: _visibleTableRoot),
      "Compact Rows Short": WidgetTreeOptions(findWidget: _visibleCompactRoot),
      "Compact Rows Long": WidgetTreeOptions(findWidget: _visibleCompactRoot),
    });
  });
}
