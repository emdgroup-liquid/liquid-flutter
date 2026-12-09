import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class _Row with Identifiable<int> {
  const _Row(this.id, this.name, this.amount);

  @override
  final int id;
  final String name;
  final int amount;
}

const _longName = 'Bartholomew Montgomery of Somewhere';
const _veryLongName = 'A name that is much too long to fit into a clamped column';

List<LdDataTableColumn<_Row>> _columns({double? nameMaxWidth}) {
  return [
    LdDataTableColumn<_Row>(
      name: 'name',
      header: (context) => const Text('Name'),
      cell: (context, row) => Text(row.name),
      maxWidth: nameMaxWidth,
    ),
    LdDataTableColumn<_Row>(
      name: 'amount',
      header: (context) => const Text('Amount'),
      cell: (context, row) => Text('${row.amount}'),
      alignment: Alignment.centerRight,
    ),
  ];
}

Widget _wrap(
  Widget child, {
  double width = 800,
  double height = 320,
  TextScaler textScaler = TextScaler.noScaling,
  LdThemeSize? themeSize,
  LdTheme? theme,
  Locale? locale,
}) {
  ldDisableAnimations = true;
  // These tests exercise the table layout, which is the desktop default.
  final resolvedTheme = theme ?? LdTheme();
  resolvedTheme.platform = LdPlatform.macos;
  return MaterialApp(
    localizationsDelegates: const [
      LiquidLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: const [Locale('en'), Locale('de')],
    locale: locale,
    home: Scaffold(
      body: LdThemeProvider(
        theme: resolvedTheme,
        size: themeSize ?? LdThemeSize.m,
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            textScaler: textScaler,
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

/// Left edge of the second Column, which sits right after the measured width of
/// the first Column.
double _secondColumnLeft(WidgetTester tester) {
  return tester.getTopLeft(find.text('Amount')).dx;
}

Widget _table(
  List<_Row> rows, {
  double? nameMaxWidth,
  LdTableDensity density = LdTableDensity.normal,
  bool showSeparators = true,
}) {
  return LdDataTable<_Row, int>.fromList(
    rows: rows,
    columns: _columns(nameMaxWidth: nameMaxWidth),
    density: density,
    showSeparators: showSeparators,
  );
}

void main() {
  group('LdDataTable column widths', () {
    testWidgets('a long cell widens its column and a later page widens it further', (tester) async {
      // The long Row sits far enough down that scroll mode does not prefetch it
      // during the first frame; loading its page must still widen the Column.
      const longIndex = 40;
      final all = [
        for (var index = 0; index < 60; index++)
          _Row(index + 1, index == longIndex ? _longName : 'Short $index', index),
      ];
      final paginator = LdPaginator<_Row, int>(
        pageSize: 2,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          final start = parameters.offset;
          final end = math.min(start + parameters.pageSize, all.length);
          return LdListPage<_Row>(
            newItems: all.sublist(start, end),
            hasMore: end < all.length,
            total: all.length,
          );
        },
      );

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Row, int>(paginator: paginator, columns: _columns()),
          width: 300,
        ),
      );
      await tester.pumpAndSettle();

      final shortColumnWidth = _secondColumnLeft(tester);
      expect(find.text(_longName, skipOffstage: false), findsNothing);

      final context = tester.element(find.byType(LdDataTable<_Row, int>));
      await paginator.fetchPageAtOffset(context, longIndex);
      await tester.pumpAndSettle();

      expect(paginator.getItemAt(longIndex)?.value?.name, _longName);
      expect(
        _secondColumnLeft(tester),
        greaterThan(shortColumnWidth),
        reason: 'the long value measured from a later page widens the first column',
      );
    });

    testWidgets('clamps a column to maxWidth and ellipsizes its cells', (tester) async {
      const longText = _veryLongName;
      await tester.pumpWidget(
        _wrap(_table(const [_Row(1, longText, 7)], nameMaxWidth: 90)),
      );
      await tester.pumpAndSettle();

      final content = tester.getSize(find.text(longText));
      expect(content.width, moreOrLessEquals(90));
      expect(
        _secondColumnLeft(tester),
        lessThan(200),
        reason: 'the clamped column is at most maxWidth wide, not stretched to the pane',
      );

      final defaultTextStyle = tester.widget<DefaultTextStyle>(
        find.ancestor(of: find.text(longText), matching: find.byType(DefaultTextStyle)).first,
      );
      expect(defaultTextStyle.overflow, TextOverflow.ellipsis);
      expect(defaultTextStyle.maxLines, 1);
    });

    testWidgets('an unclamped column reports its natural content width', (tester) async {
      const longText = _veryLongName;
      await tester.pumpWidget(
        _wrap(_table(const [_Row(1, longText, 7)]), width: 1200),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.text(longText)).width,
        greaterThan(90),
        reason: 'without maxWidth the column grows to the intrinsic content width',
      );
      expect(
        _secondColumnLeft(tester),
        greaterThan(90),
        reason: 'the following column starts after the natural content width',
      );
    });

    testWidgets('a narrow table fills the pane without stretching columns', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(const [_Row(1, 'Al', 3)]), width: 800),
      );
      await tester.pumpAndSettle();

      final rowWidth = tester.getSize(find.byKey(const ValueKey<int>(1))).width;
      expect(rowWidth, moreOrLessEquals(800), reason: 'the row still spans the pane');

      expect(
        tester.getSize(find.text('Al')).width,
        lessThan(400),
        reason: 'real columns stay at their content width instead of being stretched',
      );
      expect(
        _secondColumnLeft(tester),
        lessThan(200),
        reason: 'the filler absorbs the remaining pane width, not the real columns',
      );
    });

    testWidgets('columns keep their content width when the pane grows', (tester) async {
      await tester.pumpWidget(
        _wrap(_table(const [_Row(1, 'Al', 3)]), width: 800),
      );
      await tester.pumpAndSettle();
      final narrowPane = _secondColumnLeft(tester);

      await tester.pumpWidget(
        _wrap(_table(const [_Row(1, 'Al', 3)]), width: 1200),
      );
      await tester.pumpAndSettle();

      expect(
        _secondColumnLeft(tester),
        moreOrLessEquals(narrowPane),
        reason: 'a wider pane only grows the trailing filler',
      );
    });

    testWidgets('remeasures when the theme size changes', (tester) async {
      final theme = LdTheme();
      await tester.pumpWidget(
        _wrap(
          _table(const [_Row(1, 'Alexandria', 3)]),
          theme: theme,
          themeSize: LdThemeSize.s,
        ),
      );
      await tester.pumpAndSettle();
      final small = _secondColumnLeft(tester);

      await tester.pumpWidget(
        _wrap(
          _table(const [_Row(1, 'Alexandria', 3)]),
          theme: theme,
          themeSize: LdThemeSize.l,
        ),
      );
      await tester.pumpAndSettle();
      final large = _secondColumnLeft(tester);

      expect(
        large,
        greaterThan(small),
        reason: 'a larger theme size must trigger a remeasurement',
      );
    });

    testWidgets('remeasures when the text scale changes', (tester) async {
      final theme = LdTheme();
      await tester.pumpWidget(
        _wrap(
          _table(const [_Row(1, 'Alexandria', 3)]),
          theme: theme,
          textScaler: TextScaler.noScaling,
        ),
      );
      await tester.pumpAndSettle();
      final unscaled = _secondColumnLeft(tester);

      await tester.pumpWidget(
        _wrap(
          _table(const [_Row(1, 'Alexandria', 3)]),
          theme: theme,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      final scaled = _secondColumnLeft(tester);

      expect(
        scaled,
        greaterThan(unscaled * 1.5),
        reason: 'a text scale change must trigger a remeasurement',
      );
    });

    testWidgets('remeasures when the density changes', (tester) async {
      final theme = LdTheme();
      await tester.pumpWidget(
        _wrap(
          _table(
            const [_Row(1, 'Alexandria', 3)],
            density: LdTableDensity.compact,
            showSeparators: false,
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
      final compactWidth = _secondColumnLeft(tester);
      final compactHeight = tester.getSize(find.byKey(const ValueKey<int>(1))).height;

      await tester.pumpWidget(
        _wrap(
          _table(
            const [_Row(1, 'Alexandria', 3)],
            density: LdTableDensity.relaxed,
            showSeparators: false,
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(_secondColumnLeft(tester), moreOrLessEquals(compactWidth));
      expect(
        tester.getSize(find.byKey(const ValueKey<int>(1))).height,
        greaterThan(compactHeight),
      );
    });

    testWidgets('keeps measured widths for the first frame of a density change', (tester) async {
      final theme = LdTheme();
      Widget table(LdTableDensity density) => _table(
            const [_Row(1, 'Alexandria', 3), _Row(2, 'Bartholomew Montgomery', 7)],
            density: density,
            showSeparators: false,
          );

      await tester.pumpWidget(
        _wrap(table(LdTableDensity.compact), theme: theme),
      );
      await tester.pumpAndSettle();

      final left = tester.getTopLeft(find.text('Bartholomew Montgomery')).dx;
      final width = tester.getSize(find.text('Bartholomew Montgomery')).width;
      final secondLeft = _secondColumnLeft(tester);

      // Exactly the first frame after the density change: the measurement cache
      // was invalidated, but the previous widths must stay visible instead of
      // collapsing to the equal-share fallback.
      await tester.pumpWidget(
        _wrap(table(LdTableDensity.relaxed), theme: theme),
      );

      expect(
        tester.getTopLeft(find.text('Bartholomew Montgomery')).dx,
        moreOrLessEquals(left),
        reason: 'the cell must not jump to the equal-share fallback column width',
      );
      expect(
        tester.getSize(find.text('Bartholomew Montgomery')).width,
        moreOrLessEquals(width),
      );
      expect(_secondColumnLeft(tester), moreOrLessEquals(secondLeft));

      // The new pass commits after its measurements reported.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_secondColumnLeft(tester), moreOrLessEquals(secondLeft));
    });

    testWidgets('remeasures when the locale changes', (tester) async {
      List<LdDataTableColumn<_Row>> localizedColumns() => [
            LdDataTableColumn<_Row>(
              name: 'name',
              header: (context) => const Text('Name'),
              cell: (context, row) => Text(
                Localizations.localeOf(context).languageCode == 'de' ? '${row.name} mit deutschem Zusatz' : row.name,
              ),
            ),
            LdDataTableColumn<_Row>(
              name: 'amount',
              header: (context) => const Text('Amount'),
              cell: (context, row) => Text('${row.amount}'),
            ),
          ];

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Row, int>.fromList(
            rows: const [_Row(1, 'Alexandria', 3)],
            columns: localizedColumns(),
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      final english = _secondColumnLeft(tester);

      await tester.pumpWidget(
        _wrap(
          LdDataTable<_Row, int>.fromList(
            rows: const [_Row(1, 'Alexandria', 3)],
            columns: localizedColumns(),
          ),
          locale: const Locale('de'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _secondColumnLeft(tester),
        greaterThan(english),
        reason: 'a locale change that alters Cell text must trigger a remeasurement',
      );
    });

    testWidgets('remeasures when widthCacheKey changes', (tester) async {
      Widget table(String name, Object? cacheKey) => LdDataTable<_Row, int>.fromList(
            rows: const [_Row(1, 'placeholder', 3)],
            columns: [
              LdDataTableColumn<_Row>(
                name: 'name',
                header: (context) => const Text('Name'),
                cell: (context, row) => Text(name),
              ),
              LdDataTableColumn<_Row>(
                name: 'amount',
                header: (context) => const Text('Amount'),
                cell: (context, row) => Text('${row.amount}'),
              ),
            ],
            widthCacheKey: cacheKey,
          );

      await tester.pumpWidget(_wrap(table('Al', 0)));
      await tester.pumpAndSettle();
      final narrow = _secondColumnLeft(tester);

      await tester.pumpWidget(_wrap(table('Alexandria the third of her name', 1)));
      await tester.pumpAndSettle();

      expect(
        _secondColumnLeft(tester),
        greaterThan(narrow),
        reason: 'bumping widthCacheKey must remeasure Cells whose output changed',
      );
    });

    testWidgets('a clamped cell wraps over multiple lines when maxLines > 1', (tester) async {
      Widget table(int maxLines) => LdDataTable<_Row, int>.fromList(
            rows: const [_Row(1, _veryLongName, 7)],
            columns: [
              LdDataTableColumn<_Row>(
                name: 'name',
                header: (context) => const Text('Name'),
                cell: (context, row) => Text(row.name),
                maxWidth: 120,
                maxLines: maxLines,
              ),
              LdDataTableColumn<_Row>(
                name: 'amount',
                header: (context) => const Text('Amount'),
                cell: (context, row) => Text('${row.amount}'),
              ),
            ],
            showSeparators: false,
          );

      await tester.pumpWidget(_wrap(table(1)));
      await tester.pumpAndSettle();
      final singleLineHeight = tester.getSize(find.byKey(const ValueKey<int>(1))).height;

      await tester.pumpWidget(_wrap(table(2)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey<int>(1))).height,
        greaterThan(singleLineHeight),
        reason: 'maxLines: 2 must wrap the clamped Cell instead of clipping it to one line',
      );
    });
  });
}
