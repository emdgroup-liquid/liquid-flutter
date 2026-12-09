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

Widget _table(List<_Ticket> rows) {
  return Padding(
    padding: const EdgeInsets.all(16),
    child: LdDataTable<_Ticket, int>.fromList(
      rows: rows,
      columns: _columns(),
    ),
  );
}

void main() {
  testGoldens("LdDataTable Golden", (WidgetTester tester) async {
    await multiGolden(tester, "LdDataTable", {
      "Short Content": (tester, place) async {
        await place(_table(_shortRows));
      },
      "Long Content": (tester, place) async {
        await place(_table(_longRows));
      },
    }, frameScenarios: const [
      LdFrameOptions(
        label: 'desktop',
        platform: LdPlatform.macos,
        width: 500,
        height: 700,
      ),
    ], widgetTreeOptionsOverrides: {
      // The table measures Columns in an offstage tree that is a sibling of the
      // visible layout. Root the golden at the visible horizontal scroll view so
      // the measurement widgets do not leak into the captured tree.
      for (final scenario in const ["Short Content", "Long Content"])
        scenario: WidgetTreeOptions(
          findWidget: (tester, _) => find.byType(SingleChildScrollView),
        ),
    });
  });
}
