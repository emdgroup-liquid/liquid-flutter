import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

/// Puts the event scope above the app so overlay routes (context menus,
/// app-bar overflow menus) resolve the same scope as the page content.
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

void main() {
  testWidgets('a keyed list item emits exactly one pressed event', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('save'),
          title: const Text('Save'),
          onPressed: () => presses++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(presses, 1);
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'pressed');
    expect(event.componentType, 'listItem');
    expect(event.componentId, 'save');
    expect(event.category, 'interaction');
    expect(event.level, LiquidLogLevel.info);
  });

  testWidgets('keyboard activation emits exactly one pressed event', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('save'),
          focusNode: focusNode,
          title: const Text('Save'),
          onPressed: () => presses++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(presses, 1);
    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.componentId, 'save');
  });

  testWidgets('space activation emits exactly one pressed event', (tester) async {
    final emitter = RecordingEmitter();
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('save'),
          focusNode: focusNode,
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.componentId, 'save');
  });

  testWidgets('disabled list items emit nothing and do not press', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('save'),
          disabled: true,
          title: const Text('Save'),
          onPressed: () => presses++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(presses, 0);
    expect(emitter.events, isEmpty);
  });

  testWidgets('an unkeyed list item emits nothing instead of a tree-path identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('an identity scope becomes the list item identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdEventIdentityScope(
          id: 'settings.save',
          child: LdListItem(
            title: const Text('Save'),
            onPressed: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'settings.save');
  });

  testWidgets('an explicit event key wins over the widget key', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('widget'),
          eventKey: 'event',
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'event');
  });

  testWidgets('an empty event key falls back to the widget key', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('widget'),
          eventKey: '',
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events.single.componentId, 'widget');
  });

  testWidgets('logEvents false opts a list item out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('save'),
          logEvents: false,
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('global logEvents false suppresses list item events', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(logEvents: false),
        child: LdListItem(
          key: const ValueKey('save'),
          title: const Text('Save'),
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('a keyed selection item emits one pressed event', (tester) async {
    final emitter = RecordingEmitter();
    var selections = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('row'),
          selectionControl: LdSelectionControl.checkbox,
          title: const Text('Row'),
          onSelectionChanged: (_) => selections++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Row'));
    await tester.pump();

    expect(selections, 1);
    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.componentId, 'row');
  });

  testWidgets('disabled selection items emit nothing', (tester) async {
    final emitter = RecordingEmitter();
    var selections = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdListItem(
          key: const ValueKey('row'),
          selectionControl: LdSelectionControl.checkbox,
          selectDisabled: true,
          title: const Text('Row'),
          onSelectionChanged: (_) => selections++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Row'));
    await tester.pump();

    expect(selections, 0);
    expect(emitter.events, isEmpty);
  });

  testWidgets('tapping without an event scope does not throw', (tester) async {
    var presses = 0;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: LdListItem(
                key: const ValueKey('save'),
                title: const Text('Save'),
                onPressed: () => presses++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(presses, 1);
  });
}
