// The deprecated LdTable/LdCol API is still supported, so it keeps coverage for
// its render, local sort and selection behaviour until it is removed.
// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Person {
  const _Person(this.name, this.age);

  final String name;
  final int age;
}

Widget _wrap(Widget child) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    theme: LdTheme()..platform = LdPlatform.macos,
    size: LdThemeSize.m,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(width: 640, height: 360, child: child),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('LdTable renders headers and cells, sorts locally and reports selection', (tester) async {
    const rows = [
      _Person('John', 20),
      _Person('Jane', 21),
      _Person('Jack', 22),
    ];

    _Person? selectedPerson;
    bool? selectedValue;

    await tester.pumpWidget(
      _wrap(
        LdTable<_Person>(
          columns: [
            LdCol<_Person>(
              title: 'Name',
              sort: (a, b) => a.name.compareTo(b.name),
            ),
            LdCol<_Person>(title: 'Age'),
          ],
          rows: rows,
          rowCount: rows.length,
          onSelectionChanged: (person, selected) {
            selectedPerson = person;
            selectedValue = selected;
          },
          buildRow: (row) => [Text(row.name), Text('${row.age}')],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header labels and every Row render.
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Age'), findsOneWidget);
    expect(find.text('John'), findsOneWidget);
    expect(find.text('Jane'), findsOneWidget);
    expect(find.text('Jack'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('21'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);

    // Unsorted, the legacy table shows the rows reversed.
    expect(
      tester.getTopLeft(find.text('John')).dy,
      lessThan(tester.getTopLeft(find.text('Jack')).dy),
    );

    // Activating the sortable header sorts with the LdCol comparator.
    await tester.tap(find.byKey(const ValueKey('sort-0')));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Jack')).dy,
      lessThan(tester.getTopLeft(find.text('Jane')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Jane')).dy,
      lessThan(tester.getTopLeft(find.text('John')).dy),
    );

    // The selection control reports the displayed Row and its new state.
    await tester.tap(find.byKey(const ValueKey('select-0')));
    await tester.pumpAndSettle();

    expect(selectedPerson?.name, 'Jack');
    expect(selectedValue, isTrue);
  });
}
