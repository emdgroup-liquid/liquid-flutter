import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Widget _wrapTimeline(Widget child, {TextDirection textDirection = TextDirection.ltr}) {
  return MaterialApp(
    home: LdThemeProvider(
      theme: LdTheme(),
      brightnessMode: LdThemeBrightnessMode.light,
      size: LdThemeSize.m,
      child: Directionality(
        textDirection: textDirection,
        child: Scaffold(body: child),
      ),
    ),
  );
}

List<LdTimelineLineType> _railLineTypes(WidgetTester tester) {
  return [
    for (final paint in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
      if (paint.painter.runtimeType.toString() == '_LdTimelineRailPainter')
        (paint.painter as dynamic).lineType as LdTimelineLineType,
  ];
}

void main() {
  group('LdTimeline', () {
    testWidgets('renders entries with time aligned to the title line', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('Freeze main'),
                time: Text('09:00'),
                subtitle: Text('Tag rc.1'),
              ),
              LdTimelineItem(
                title: Text('Publish'),
                time: Text('16:00'),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Freeze main'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('Tag rc.1'), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);

      final titleCenter = tester.getCenter(find.text('Freeze main'));
      final timeCenter = tester.getCenter(find.text('09:00'));
      expect((titleCenter.dy - timeCenter.dy).abs(), lessThan(4));
      expect(timeCenter.dx, greaterThan(titleCenter.dx));
    });

    testWidgets('renders a neutral dot by default and an icon tile when an icon is set', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(title: Text('Dot entry'), time: Text('09:00')),
              LdTimelineItem(
                title: Text('Icon entry'),
                time: Text('10:00'),
                icon: LucideIcons.check,
              ),
            ],
          ),
        ),
      );

      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleDot), findsNothing);

      final theme = LdTheme.of(tester.element(find.byType(LdTimeline)));
      final expectedDotColor = theme.isDark ? theme.neutralShade(5) : theme.neutralShade(7);
      final dotFinder = find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle &&
            (widget.decoration! as BoxDecoration).color == expectedDotColor,
      );
      expect(dotFinder, findsOneWidget);
      final dotSize = tester.getSize(dotFinder);
      expect(dotSize.width, dotSize.height);
      expect(dotSize.width, greaterThan(4));
    });

    testWidgets('connector labels align with the node column and do not widen the rail', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('First'),
                time: Text('09:00'),
                connectorLabel: Text('A very long connector label that should not widen the rail column'),
              ),
              LdTimelineItem(
                title: Text('Second'),
                time: Text('10:00'),
              ),
            ],
          ),
        ),
      );

      final firstLeft = tester.getTopLeft(find.text('First')).dx;
      final secondLeft = tester.getTopLeft(find.text('Second')).dx;
      final tableLeft = tester.getTopLeft(find.byType(Table)).dx;
      final connector = find.text('A very long connector label that should not widen the rail column');
      expect(firstLeft, secondLeft);
      expect(firstLeft, greaterThan(tableLeft));
      expect(connector, findsOneWidget);
      expect(tester.getTopLeft(connector).dx, tableLeft);
      expect(tester.getTopLeft(connector).dy, greaterThan(tester.getBottomLeft(find.text('First')).dy));
      expect(tester.getBottomLeft(connector).dy, lessThan(tester.getTopLeft(find.text('Second')).dy));
    });

    testWidgets('keeps icon nodes unclipped for title-only connector entries', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('Compact'),
                time: Text('09:00'),
                icon: LucideIcons.check,
                connectorLabel: Text('Next'),
              ),
              LdTimelineItem(
                title: Text('After'),
                time: Text('10:00'),
              ),
            ],
          ),
        ),
      );

      final theme = LdTheme.of(tester.element(find.byType(LdTimeline)));
      final expectedNodeSize = math.max(20.0, theme.paragraphSize(LdSize.m) * 1.5);
      final rail = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter.runtimeType.toString() == '_LdTimelineRailPainter',
      );
      expect(tester.getSize(rail.first).height, greaterThanOrEqualTo(expectedNodeSize));
    });

    testWidgets('keeps title and time aligned when text scale changes', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: const LdTimeline(
              items: [
                LdTimelineItem(
                  title: Text('Scaled entry'),
                  time: Text('09:00'),
                ),
              ],
            ),
          ),
        ),
      );

      final titleCenter = tester.getCenter(find.text('Scaled entry'));
      final timeCenter = tester.getCenter(find.text('09:00'));
      expect((titleCenter.dy - timeCenter.dy).abs(), lessThan(1));
      expect(timeCenter.dx, greaterThan(titleCenter.dx));
    });

    testWidgets('renders a connector label after the final item when provided', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('Only'),
                time: Text('09:00'),
                connectorLabel: Text('Trailing label'),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Trailing label'), findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Trailing label')).dy, greaterThan(tester.getBottomLeft(find.text('Only')).dy));
    });

    testWidgets('renders RTL timeline with connector labels on the node side', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('First'),
                time: Text('09:00'),
                connectorLabel: Text('Connector'),
              ),
              LdTimelineItem(
                title: Text('Second'),
                time: Text('10:00'),
              ),
            ],
          ),
          textDirection: TextDirection.rtl,
        ),
      );

      final tableRight = tester.getTopRight(find.byType(Table)).dx;
      expect(tester.getTopRight(find.text('Connector')).dx, tableRight);
    });

    testWidgets('caps default solid line types at the ends and renders a single item without a rail', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(title: Text('First'), time: Text('09:00')),
              LdTimelineItem(title: Text('Middle'), time: Text('10:00')),
              LdTimelineItem(title: Text('Last'), time: Text('11:00')),
            ],
          ),
        ),
      );
      expect(_railLineTypes(tester), [
        LdTimelineLineType.start,
        LdTimelineLineType.solid,
        LdTimelineLineType.end,
      ]);

      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(title: Text('Only'), time: Text('09:00')),
            ],
          ),
        ),
      );
      expect(_railLineTypes(tester), [LdTimelineLineType.none]);
    });

    testWidgets('passes explicit line types through unchanged', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('First'),
                time: Text('09:00'),
                lineType: LdTimelineLineType.fadeStart,
              ),
              LdTimelineItem(
                title: Text('Last'),
                time: Text('10:00'),
                lineType: LdTimelineLineType.fadeEnd,
              ),
            ],
          ),
        ),
      );

      expect(_railLineTypes(tester), [
        LdTimelineLineType.fadeStart,
        LdTimelineLineType.fadeEnd,
      ]);
    });

    testWidgets('renders an empty timeline without throwing', (tester) async {
      await tester.pumpWidget(_wrapTimeline(const LdTimeline(items: [])));
      expect(tester.takeException(), isNull);
      expect(find.byType(Table), findsOneWidget);
    });

    testWidgets('supports the standalone item row builder', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          Builder(
            builder: (context) {
              return Table(
                children: [
                  const LdTimelineItem(
                    title: Text('Standalone'),
                    time: Text('09:00'),
                    connectorLabel: Text('Inline connector'),
                  ).build(context),
                ],
              );
            },
          ),
        ),
      );

      expect(find.text('Standalone'), findsOneWidget);
      expect(find.text('Inline connector'), findsOneWidget);
    });

    testWidgets('supports entries without a title', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                time: Text('Just now'),
                subtitle: Text('User uploaded a file'),
                icon: LucideIcons.upload,
              ),
            ],
          ),
        ),
      );

      expect(find.text('Just now'), findsOneWidget);
      expect(find.text('User uploaded a file'), findsOneWidget);
    });

    testWidgets('renders sub content below the subtitle', (tester) async {
      await tester.pumpWidget(
        _wrapTimeline(
          const LdTimeline(
            items: [
              LdTimelineItem(
                title: Text('Completed'),
                time: Text('12:00'),
                subtitle: Text('All checks passed'),
                subContent: LdHint(
                  type: LdHintType.success,
                  child: Text('Success details'),
                ),
              ),
            ],
          ),
        ),
      );

      final subtitleBottom = tester.getBottomLeft(find.text('All checks passed')).dy;
      final subContentTop = tester.getTopLeft(find.text('Success details')).dy;
      expect(subContentTop, greaterThan(subtitleBottom));
    });
  });
}
