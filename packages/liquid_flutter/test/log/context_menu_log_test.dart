import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

/// Puts the event scope above the app so the context-menu overlay route
/// resolves the same scope as the trigger.
Widget _app({
  required Widget child,
  required RecordingEmitter emitter,
  LdLogConfig config = const LdLogConfig(),
}) {
  return LdThemeProvider(
    theme: LdTheme(),
    child: LdEventScope(
      emitter: emitter,
      config: config,
      child: MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

Widget _menuApp({
  required RecordingEmitter emitter,
  required Widget menu,
  LdLogConfig config = const LdLogConfig(),
}) {
  return _app(
    emitter: emitter,
    config: config,
    child: LdContextMenu(
      builder: (context, isShuttle, open, isOpen, child) => LdButton(
        onPressed: open,
        child: const Text('Open'),
      ),
      menuBuilder: (context) => menu,
    ),
  );
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a context menu selection emits one selected event', (tester) async {
    final emitter = RecordingEmitter();
    var selections = 0;

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              eventKey: 'archive',
              title: const Text('Archive'),
              onPressed: () => selections++,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(selections, 1);
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'selected');
    expect(event.componentType, 'contextMenu');
    expect(event.componentId, 'archive');
    expect(event.category, 'interaction');
    expect(event.level, LiquidLogLevel.info);
  });

  testWidgets('a context menu item with a string widget key is identified', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              key: const ValueKey('archive'),
              title: const Text('Archive'),
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'archive');
    expect(emitter.events.single.action, 'selected');
  });

  testWidgets('an identity scope covers context menu items', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdEventIdentityScope(
              id: 'row.archive',
              child: LdListItem(
                title: const Text('Archive'),
                onPressed: () {},
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'row.archive');
    expect(emitter.events.single.action, 'selected');
  });

  testWidgets('unkeyed context menu items are skipped', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              title: const Text('Archive'),
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('context menu selections do not capture arbitrary payloads', (tester) async {
    final emitter = RecordingEmitter();
    final payload = {'id': 42, 'email': 'private@example.com'};
    String? receivedEmail;

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              eventKey: 'archive',
              title: const Text('Archive'),
              // The callback captures a raw payload; the event must not.
              onPressed: () => receivedEmail = payload['email'] as String,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(receivedEmail, 'private@example.com');
    final event = emitter.events.single;
    expect(event.componentId, 'archive');
    expect(event.value, 'archive');
    expect(event.attributes, isEmpty);
  });

  testWidgets('captureValue false suppresses the context menu safe id', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              eventKey: 'archive',
              captureValue: false,
              title: const Text('Archive'),
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'archive');
    expect(emitter.events.single.value, isNull);
  });

  testWidgets('logEvents false opts a context menu item out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _menuApp(
        emitter: emitter,
        menu: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LdListItem(
              eventKey: 'archive',
              logEvents: false,
              title: const Text('Archive'),
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('the same keyed item outside a menu emits pressed', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          eventKey: 'archive',
          title: const Text('Archive'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Archive'));
    await tester.pump();

    expect(emitter.events.single.action, 'pressed');
    expect(emitter.events.single.componentType, 'listItem');
    expect(emitter.events.single.value, isNull);
  });
}
