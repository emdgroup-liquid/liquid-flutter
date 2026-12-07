import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

Widget _app({
  required List<Widget> actions,
  required RecordingEmitter emitter,
  LdLogConfig config = const LdLogConfig(),
}) {
  return LdEventScope(
    emitter: emitter,
    config: config,
    child: ldFrame(
      size: LdThemeSize.m,
      child: SizedBox(
        width: 500,
        child: LdScaffold(
          body: LdAppBar.top(
            title: const Text('Title'),
            actions: actions,
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('an app bar action emits one event with its explicit identity', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            eventKey: 'settings',
            onPressed: () => presses++,
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(presses, 1);
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'pressed');
    expect(event.componentType, 'appBarAction');
    expect(event.componentId, 'settings');
  });

  testWidgets('an app bar action uses its widget key as identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            key: const ValueKey('settings'),
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'settings');
  });

  testWidgets('overflow menu keeps the same identity and emits once', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            eventKey: 'settings',
            overflowMode: LdAppBarActionOverflowMode.always,
            onPressed: () => presses++,
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsNothing);

    await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(presses, 1);
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.componentId, 'settings');
    expect(event.componentType, 'appBarAction');
  });

  testWidgets('overflow menu emits nothing without identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            overflowMode: LdAppBarActionOverflowMode.always,
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('disabled app bar actions emit nothing in the bar', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            eventKey: 'settings',
            disabled: true,
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('disabled app bar actions emit nothing in the overflow menu', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            eventKey: 'settings',
            disabled: true,
            overflowMode: LdAppBarActionOverflowMode.always,
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('logEvents false opts an app bar action out in both layouts', (tester) async {
    for (final mode in LdAppBarActionOverflowMode.values) {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          actions: [
            LdAppBarAction(
              eventKey: 'settings',
              overflowMode: mode,
              logEvents: false,
              onPressed: () {},
              child: const Text('Settings'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      if (find.byIcon(LucideIcons.ellipsisVertical).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Settings'));
      await tester.pump();

      expect(emitter.events, isEmpty, reason: 'mode: $mode');
    }
  });

  testWidgets('an identity scope covers app bar actions in the bar', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ).withIdentityScope('appbar'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'appbar');
  });

  testWidgets('an app-level identity scope covers app bar actions in the overflow menu', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            overflowMode: LdAppBarActionOverflowMode.always,
            onPressed: () {},
            child: const Text('Settings'),
          ),
        ],
      ).withIdentityScope('appbar'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pump();

    final actionEvents = emitter.events.where((event) => event.componentType == 'appBarAction').toList();
    expect(actionEvents, hasLength(1));
    expect(actionEvents.single.componentId, 'appbar');
  });

  testWidgets('the overflow menu never double-logs an app bar action', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        actions: [
          LdAppBarAction(
            eventKey: 'settings',
            overflowMode: LdAppBarActionOverflowMode.always,
            onPressed: () => presses++,
            child: const Text('Settings'),
          ),
        ],
      ).withIdentityScope('appbar'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.ellipsisVertical));
    await tester.pumpAndSettle();
    // Opening the menu activates the internal overflow button, which shares the
    // enclosing identity scope. Only the action press below is under test.
    emitter.events.clear();

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(presses, 1);
    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.componentType, 'appBarAction');
    expect(emitter.events.single.componentId, 'settings');
  });
}

extension on Widget {
  Widget withIdentityScope(String id) => LdEventIdentityScope(id: id, child: this);
}
