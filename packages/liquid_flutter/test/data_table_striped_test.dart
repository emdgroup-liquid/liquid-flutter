import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Person with Identifiable<int> {
  const _Person(this.id, this.name);

  @override
  final int id;
  final String name;
}

const _people = [
  _Person(1, 'Alice'),
  _Person(2, 'Bob'),
  _Person(3, 'Christina'),
  _Person(4, 'Dennis'),
];

List<LdDataTableColumn<_Person>> _columns() {
  return [
    LdDataTableColumn<_Person>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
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
  bool striped = false,
  Set<int>? selectedIds,
  LdDataTableLayout layout = LdDataTableLayout.auto,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: _people,
    columns: _columns(),
    striped: striped,
    selectedIds: selectedIds,
    layout: layout,
  );
}

/// The background colour of the Row that renders [label].
///
/// The styled Row is the nearest ancestor [Container] that actually sets a
/// colour; surrounding card/decoration containers leave `color` null.
Color? _rowBackground(WidgetTester tester, String label) {
  final containers = tester.widgetList<Container>(
    find.ancestor(of: find.text(label), matching: find.byType(Container)),
  );
  for (final container in containers) {
    if (container.color != null) return container.color;
  }
  return null;
}

void main() {
  group('LdDataTable striping', () {
    testWidgets('is off by default and leaves every Row the same colour', (tester) async {
      await tester.pumpWidget(_wrap(_table()));
      await tester.pumpAndSettle();

      final alice = _rowBackground(tester, 'Alice');
      final bob = _rowBackground(tester, 'Bob');
      final christina = _rowBackground(tester, 'Christina');

      expect(alice, isNotNull);
      expect(bob, alice);
      expect(christina, alice);
    });

    testWidgets('tints odd Rows while even Rows keep the surface colour', (tester) async {
      await tester.pumpWidget(_wrap(_table(striped: true)));
      await tester.pumpAndSettle();

      final alice = _rowBackground(tester, 'Alice');
      final bob = _rowBackground(tester, 'Bob');
      final christina = _rowBackground(tester, 'Christina');
      final dennis = _rowBackground(tester, 'Dennis');

      // Even Rows (0, 2) keep the base surface; odd Rows (1, 3) are tinted.
      expect(christina, alice);
      expect(dennis, bob);
      expect(bob, isNot(alice));
    });

    testWidgets('keeps the stripe under the selection tint', (tester) async {
      await tester.pumpWidget(_wrap(_table(striped: true, selectedIds: const {2})));
      await tester.pumpAndSettle();

      final alice = _rowBackground(tester, 'Alice');
      final bob = _rowBackground(tester, 'Bob');

      // Bob is selected and odd, so his colour is neither the plain surface nor
      // the plain stripe.
      expect(bob, isNotNull);
      expect(bob, isNot(alice));
    });

    testWidgets('stripes Compact Rows too', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(striped: true), platform: LdPlatform.ios),
      );
      await tester.pumpAndSettle();

      final alice = _rowBackground(tester, 'Alice');
      final bob = _rowBackground(tester, 'Bob');
      final christina = _rowBackground(tester, 'Christina');
      final dennis = _rowBackground(tester, 'Dennis');

      // Compact even Rows leave the card unfilled; odd Rows get a stripe.
      expect(alice, isNull);
      expect(christina, alice);
      expect(bob, isNotNull);
      expect(dennis, bob);
    });

    testWidgets('Compact Rows are uniform when striping is off', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(), platform: LdPlatform.ios),
      );
      await tester.pumpAndSettle();

      final alice = _rowBackground(tester, 'Alice');
      final bob = _rowBackground(tester, 'Bob');
      expect(alice, isNull);
      expect(bob, alice);
    });
  });
}
