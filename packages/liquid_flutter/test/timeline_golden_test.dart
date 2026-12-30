import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_toolkit/golden_toolkit.dart' hide loadAppFonts;
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/liquid_flutter_test_utils.dart';
import 'package:liquid_flutter_test_utils/ld_frame_options.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  testGoldens('LdTimeline Golden', (WidgetTester tester) async {
    await multiGolden(
      tester,
      'LdTimeline',
      {
        'Default': (tester, place) async {
          await place(
            const LdTimeline(
              items: [
                LdTimelineItem(
                  title: Text('Freeze main'),
                  time: Text('09:00'),
                  subtitle: Text('Tag rc.1'),
                  connectorLabel: Text('2 hours later…'),
                ),
                LdTimelineItem(
                  title: Text('Run golden suite'),
                  time: Text('11:30'),
                  subtitle: Text('All packages'),
                ),
                LdTimelineItem(
                  title: Text('Publish'),
                  time: Text('16:00'),
                ),
              ],
            ),
          );
        },
        'Icons': (tester, place) async {
          await place(
            const LdTimeline(
              items: [
                LdTimelineItem(
                  title: Text('Incident reported'),
                  time: Text('08:40'),
                  subtitle: Text('Inconsistent UI components across several pages.'),
                  icon: LucideIcons.flame,
                  color: shadRed,
                  connectorLabel: Text('2 hours later…'),
                ),
                LdTimelineItem(
                  title: Text('Incident paused'),
                  time: Text('11:25'),
                  subtitle: Text('Waiting for additional information.'),
                  icon: LucideIcons.pause,
                  color: shadAmber,
                ),
                LdTimelineItem(
                  title: Text('Update requested'),
                  time: Text('11:55'),
                  icon: LucideIcons.check,
                  color: shadGreen,
                  subContent: LdHint(
                    type: LdHintType.success,
                    withBackground: true,
                    child: Text('All checks passed'),
                  ),
                ),
              ],
            ),
          );
        },
      },
      frameScenarios: const [LdFrameOptions(width: 480)],
    );
  });
}
