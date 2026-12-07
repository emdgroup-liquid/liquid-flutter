import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

Widget _app({
  required Widget child,
  RecordingEmitter? emitter,
  LdLogConfig config = const LdLogConfig(),
}) {
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: LdEventScope(
          emitter: emitter,
          config: config,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('LdButton variants', () {
    final variants = <String, Widget Function(FutureOr<void> Function())>{
      'default': (onPressed) => LdButton(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'ghost': (onPressed) => LdButton.ghost(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'vague': (onPressed) => LdButton.vague(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'outline': (onPressed) => LdButton.outline(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'filled': (onPressed) => LdButton.filled(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'warning': (onPressed) => LdButton.warning(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'error': (onPressed) => LdButton.error(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
      'success': (onPressed) => LdButton.success(
            onPressed: onPressed,
            eventKey: 'save',
            child: const Text('Save'),
          ),
    };

    for (final entry in variants.entries) {
      testWidgets('${entry.key} emits exactly one pressed event', (tester) async {
        final emitter = RecordingEmitter();
        var presses = 0;

        await tester.pumpWidget(
          _app(
            emitter: emitter,
            child: entry.value(() => presses++),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(LdButton));
        await tester.pump();

        expect(presses, 1);
        expect(emitter.events, hasLength(1));
        final event = emitter.events.single;
        expect(event.action, 'pressed');
        expect(event.componentType, 'button');
        expect(event.componentId, 'save');
        expect(event.category, 'interaction');
        expect(event.level, LiquidLogLevel.info);
      });
    }
  });

  testWidgets('keyboard activation emits exactly one pressed event', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () {},
          eventKey: 'save',
          autoFocus: true,
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.componentId, 'save');
  });

  testWidgets('space activation emits exactly one pressed event', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () {},
          eventKey: 'save',
          autoFocus: true,
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(emitter.events, hasLength(1));
  });

  testWidgets('disabled buttons emit nothing and do not press', (tester) async {
    final emitter = RecordingEmitter();
    var presses = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () => presses++,
          eventKey: 'save',
          disabled: true,
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(presses, 0);
    expect(emitter.events, isEmpty);
  });

  testWidgets('buttons loading through their own state emit nothing', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () {},
          eventKey: 'save',
          loading: true,
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('logEvents false opts a button out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () {},
          eventKey: 'save',
          logEvents: false,
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('global logEvents false suppresses button events', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(logEvents: false),
        child: LdButton(
          onPressed: () {},
          eventKey: 'save',
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('a button without any identity emits nothing', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events, isEmpty);
  });

  testWidgets('a public string value key becomes the component identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          key: const ValueKey('save'),
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events.single.componentId, 'save');
  });

  testWidgets('an identity scope becomes the component identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdEventIdentityScope(
          id: 'settings.save',
          child: LdButton(
            onPressed: () {},
            child: const Text('Save'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events.single.componentId, 'settings.save');
  });

  testWidgets('explicit event key wins over the widget key', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          key: const ValueKey('widget'),
          eventKey: 'event',
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(emitter.events.single.componentId, 'event');
  });

  testWidgets('a throwing action emits a failed event with failure context', (tester) async {
    final emitter = RecordingEmitter();
    final failure = StateError('save failed');

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdButton(
          onPressed: () async => throw failure,
          eventKey: 'save',
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Object? thrown;
    await runZonedGuarded(() async {
      await tester.tap(find.byType(LdButton));
    }, (error, stackTrace) {
      thrown = error;
    });
    await tester.pumpAndSettle();

    expect(thrown, same(failure));
    expect(emitter.events, hasLength(2));

    final pressed = emitter.events[0];
    final failed = emitter.events[1];
    expect(pressed.action, 'pressed');
    expect(pressed.componentType, 'button');
    expect(pressed.componentId, 'save');

    expect(failed.action, 'failed');
    expect(failed.componentType, 'button');
    expect(failed.componentId, 'save');
    expect(failed.level, LiquidLogLevel.error);
    expect(failed.error, same(failure));
    expect(failed.stackTrace, isNotNull);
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
              child: LdButton(
                onPressed: () => presses++,
                eventKey: 'save',
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(presses, 1);
  });
}
