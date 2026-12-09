import 'package:flutter/gestures.dart';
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
  // Set the platform on the theme itself: a fresh `LdTheme()` defaults to a
  // mobile platform, and the provider only applies its `platform` once.
  final theme = LdTheme()..platform = platform;
  // The theme sits above the navigator, like in a real app, so context-menu
  // routes pushed by the table can read it (and the surface info).
  return LdThemeProvider(
    theme: theme,
    size: LdThemeSize.m,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: MediaQuery(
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

Widget _action({
  required Key key,
  VoidCallback? onPressed,
  IconData icon = LucideIcons.pencil,
}) {
  return LdButton.ghost(
    key: key,
    size: LdSize.s,
    onPressed: onPressed ?? () {},
    child: Icon(icon),
  );
}

Widget _table({
  List<_Person> rows = _people,
  LdDataTableRowActions<_Person>? rowActions,
  double? actionsColumnWidth,
  LdDataTableRowContextMenuBuilder<_Person>? rowContextMenuBuilder,
  LdDataTableLayout layout = LdDataTableLayout.auto,
  LdDataTableRowPressed<_Person>? onRowPressed,
  bool showSeparators = true,
}) {
  return LdDataTable<_Person, int>.fromList(
    rows: rows,
    columns: _columns(),
    rowActions: rowActions,
    actionsColumnWidth: actionsColumnWidth,
    rowContextMenuBuilder: rowContextMenuBuilder,
    layout: layout,
    onRowPressed: onRowPressed,
    showSeparators: showSeparators,
  );
}

const _actionsHeaderKey = ValueKey('ld-data-table-actions-header');

Key _actionsCellKey(int id) => ValueKey('ld-data-table-actions-$id');

Key _overflowKey(int id) => ValueKey('ld-data-table-actions-overflow-$id');

void main() {
  group('LdDataTable row actions', () {
    testWidgets('renders actions in a reserved trailing column that stays aligned', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _table(
            rowActions: (context, row) => [
              _action(key: ValueKey('action-${row.id}')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The header reserves the actions column so rows stay aligned with it.
      expect(find.byKey(_actionsHeaderKey), findsOneWidget);
      expect(
        tester.getSize(find.byKey(_actionsHeaderKey)).width,
        greaterThan(0),
      );

      final lefts = <double>[];
      final headerWidth = tester.getSize(find.byKey(_actionsHeaderKey)).width;
      for (final person in _people) {
        final action = find.byKey(ValueKey('action-${person.id}'));
        expect(action, findsOneWidget);
        final cell = find.byKey(_actionsCellKey(person.id));
        expect(cell, findsOneWidget);
        // The header and every Row reserve the same measured width.
        expect(tester.getSize(cell).width, headerWidth);
        lefts.add(tester.getTopLeft(action).dx);
      }

      // Every action starts at the same x, so the column is aligned.
      expect(lefts.toSet().length, 1);
    });

    testWidgets('measures the widest row actions for the reserved column', (tester) async {
      Future<double> headerWidth(
        List<Widget> Function(_Person row) actions,
      ) async {
        await tester.pumpWidget(
          _wrap(
            _table(
              rowActions: (context, row) => actions(row),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byKey(_actionsHeaderKey)).width;
      }

      final single = await headerWidth(
        (row) => [_action(key: ValueKey('single-${row.id}'))],
      );
      final triple = await headerWidth(
        (row) => [
          _action(key: ValueKey('a-${row.id}'), icon: LucideIcons.pencil),
          _action(key: ValueKey('b-${row.id}'), icon: LucideIcons.copy),
          _action(key: ValueKey('c-${row.id}'), icon: LucideIcons.trash2),
        ],
      );

      // The actions column grows with its widest Row instead of being fixed.
      expect(triple, greaterThan(single));
    });

    testWidgets('tapping an inline action does not trigger the row action', (tester) async {
      var rowPresses = 0;
      var edits = 0;

      await tester.pumpWidget(
        _wrap(
          _table(
            onRowPressed: (context, row) => rowPresses++,
            rowActions: (context, row) => [
              _action(
                key: ValueKey('edit-${row.id}'),
                onPressed: () => edits++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('edit-1')));
      await tester.pumpAndSettle();

      expect(edits, 1);
      expect(rowPresses, 0);

      // The row body still runs its primary action.
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(rowPresses, 1);
    });

    testWidgets('collapses overflow into a menu without changing the row height', (tester) async {
      List<Widget> actions(BuildContext context, _Person row) => [
            _action(key: ValueKey('one-${row.id}'), icon: LucideIcons.pencil),
            _action(key: ValueKey('two-${row.id}'), icon: LucideIcons.copy),
            _action(key: ValueKey('three-${row.id}'), icon: LucideIcons.trash2),
          ];

      Future<double> rowHeight({double? actionsColumnWidth}) async {
        await tester.pumpWidget(
          _wrap(
            _table(
              rows: [_people.first],
              showSeparators: false,
              actionsColumnWidth: actionsColumnWidth,
              rowActions: actions,
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byKey(const ValueKey<int>(1))).height;
      }

      final inlineHeight = await rowHeight();
      expect(find.byKey(const ValueKey('one-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('three-1')), findsOneWidget);
      expect(find.byKey(_overflowKey(1)), findsNothing);

      // A narrow reserved column keeps one line: the inline actions that fit
      // are replaced by an overflow trigger, never wrapped to a second line.
      final overflowHeight = await rowHeight(actionsColumnWidth: 40);
      expect(find.byKey(_overflowKey(1)), findsOneWidget);
      expect(find.byIcon(LucideIcons.ellipsis), findsOneWidget);
      expect(find.byKey(const ValueKey('one-1')), findsNothing);
      expect(overflowHeight, inlineHeight);
    });

    testWidgets('tapping an overflow action does not trigger the row action', (tester) async {
      var rowPresses = 0;
      final tapped = <String>[];

      await tester.pumpWidget(
        _wrap(
          _table(
            rows: [_people.first],
            actionsColumnWidth: 40,
            onRowPressed: (context, row) => rowPresses++,
            rowActions: (context, row) => [
              _action(
                key: ValueKey('one-${row.id}'),
                onPressed: () => tapped.add('one'),
              ),
              _action(
                key: ValueKey('two-${row.id}'),
                onPressed: () => tapped.add('two'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_overflowKey(1)));
      await tester.pumpAndSettle();

      // The overflowed actions are now reachable in the menu.
      expect(find.byKey(const ValueKey('one-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('two-1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('two-1')));
      await tester.pumpAndSettle();

      expect(tapped, ['two']);
      expect(rowPresses, 0);
    });

    testWidgets('context-menu hook receives the row and can render a menu', (tester) async {
      final seen = <int>[];

      Widget contextMenu(BuildContext context, _Person row, Widget child) {
        seen.add(row.id);
        return LdContextMenu(
          builder: (context, isShuttle, open, isOpen, child) {
            return GestureDetector(
              onSecondaryTapDown: (_) => open(),
              child: child,
            );
          },
          menuBuilder: (context) => Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Menu for ${row.name}'),
          ),
          child: child,
        );
      }

      await tester.pumpWidget(
        _wrap(_table(rowContextMenuBuilder: contextMenu)),
      );
      await tester.pumpAndSettle();

      expect(seen, containsAll(<int>[_people.first.id, _people.last.id]));
      // The wrapper renders the row content it was given.
      expect(find.text('Alice'), findsOneWidget);

      await tester.tap(find.text('Alice'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      expect(find.text('Menu for Alice'), findsOneWidget);
    });
  });

  group('LdDataTable compact row actions', () {
    testWidgets('shows actions and the context-menu wrapper in compact rows', (tester) async {
      final seen = <int>[];

      await tester.pumpWidget(
        _wrap(
          _table(
            layout: LdDataTableLayout.cards,
            rowActions: (context, row) => [
              _action(key: ValueKey('compact-action-${row.id}')),
            ],
            rowContextMenuBuilder: (context, row, child) {
              seen.add(row.id);
              return KeyedSubtree(
                key: ValueKey('compact-context-${row.id}'),
                child: child,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final person in _people) {
        expect(find.byKey(ValueKey('compact-action-${person.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('compact-context-${person.id}')), findsOneWidget);
      }
      expect(seen, containsAll(<int>[1, 2, 3]));
    });

    testWidgets('overflows compact actions without wrapping the title', (tester) async {
      var rowPresses = 0;
      var deletes = 0;

      await tester.pumpWidget(
        _wrap(
          _table(
            rows: [_people.first],
            layout: LdDataTableLayout.cards,
            actionsColumnWidth: 40,
            onRowPressed: (context, row) => rowPresses++,
            rowActions: (context, row) => [
              _action(
                key: ValueKey('compact-one-${row.id}'),
                onPressed: () => deletes++,
              ),
              _action(
                key: ValueKey('compact-two-${row.id}'),
                onPressed: () => deletes++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alice'), findsOneWidget);
      expect(find.byKey(_overflowKey(1)), findsOneWidget);

      await tester.tap(find.byKey(_overflowKey(1)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('compact-two-1')));
      await tester.pumpAndSettle();

      expect(deletes, 1);
      expect(rowPresses, 0);
    });
  });
}
