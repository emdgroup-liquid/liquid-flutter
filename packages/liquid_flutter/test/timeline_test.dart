import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Widget _wrapTimeline(Widget child) {
  return MaterialApp(
    home: LdThemeProvider(
      theme: LdTheme(),
      brightnessMode: LdThemeBrightnessMode.light,
      size: LdThemeSize.m,
      child: Scaffold(body: child),
    ),
  );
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
    });

    testWidgets('connector labels stay in the content column and do not widen the rail', (tester) async {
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
      final connector = find.text('A very long connector label that should not widen the rail column');
      expect(firstLeft, secondLeft);
      expect(firstLeft, lessThan(60));
      expect(connector, findsOneWidget);
      expect(tester.getTopLeft(connector).dx, lessThan(firstLeft));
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
