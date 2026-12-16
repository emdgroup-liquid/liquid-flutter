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
  group('LdCheckbox', () {
    testWidgets('emits one changed event with the new value on pointer tap', (tester) async {
      final emitter = RecordingEmitter();
      final values = <bool>[];

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            checked: false,
            label: 'Agree',
            eventKey: 'terms',
            onChanged: values.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(values, [true]);
      expect(emitter.events, hasLength(1));
      final event = emitter.events.single;
      expect(event.action, 'changed');
      expect(event.componentType, 'checkbox');
      expect(event.componentId, 'terms');
      expect(event.value, 'true');
      expect(event.level, LiquidLogLevel.info);
    });

    testWidgets('emits the new unchecked value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(checked: true, eventKey: 'terms', onChanged: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events.single.value, 'false');
    });

    testWidgets('keyboard activation emits exactly one event', (tester) async {
      final emitter = RecordingEmitter();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            checked: false,
            eventKey: 'terms',
            focusNode: focusNode,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.componentId, 'terms');
    });

    testWidgets('disabled checkboxes emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            checked: false,
            eventKey: 'terms',
            disabled: true,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('logEvents false opts the checkbox out', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            checked: false,
            eventKey: 'terms',
            logEvents: false,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('captureValue false keeps the event and drops the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            checked: false,
            eventKey: 'terms',
            captureValue: false,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events.single.value, isNull);
    });

    testWidgets('variants forward identity and emit', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox.warning(
            checked: false,
            eventKey: 'warn',
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events.single.componentId, 'warn');
      expect(emitter.events.single.value, 'true');
    });

    testWidgets('a public string value key becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(
            key: const ValueKey('terms'),
            checked: false,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events.single.componentId, 'terms');
    });

    testWidgets('an identity scope becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: 'settings.terms',
            child: LdCheckbox(checked: false, onChanged: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events.single.componentId, 'settings.terms');
    });

    testWidgets('checkboxes without identity emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdCheckbox(checked: false, onChanged: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });
  });

  group('LdRadio', () {
    testWidgets('emits one changed event with the new value', (tester) async {
      final emitter = RecordingEmitter();
      final values = <bool>[];

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdRadio(
            checked: false,
            label: 'Option',
            eventKey: 'option',
            onChanged: values.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdRadio));
      await tester.pump();

      expect(values, [true]);
      final event = emitter.events.single;
      expect(event.action, 'changed');
      expect(event.componentType, 'radio');
      expect(event.componentId, 'option');
      expect(event.value, 'true');
      expect(event.level, LiquidLogLevel.info);
    });

    testWidgets('keyboard activation emits exactly one event', (tester) async {
      final emitter = RecordingEmitter();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdRadio(
            checked: false,
            eventKey: 'option',
            focusNode: focusNode,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(emitter.events, hasLength(1));
    });

    testWidgets('disabled radios emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdRadio(
            checked: false,
            eventKey: 'option',
            disabled: true,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdRadio));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('a public string value key becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdRadio(
            key: const ValueKey('option'),
            checked: false,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdRadio));
      await tester.pump();

      expect(emitter.events.single.componentId, 'option');
    });
  });

  group('LdToggle', () {
    testWidgets('emits one changed event with the new value', (tester) async {
      final emitter = RecordingEmitter();
      final values = <bool>[];

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdToggle(checked: true, eventKey: 'notifications', onChanged: values.add),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdToggle));
      await tester.pump();

      expect(values, [false]);
      final event = emitter.events.single;
      expect(event.action, 'changed');
      expect(event.componentType, 'toggle');
      expect(event.componentId, 'notifications');
      expect(event.value, 'false');
    });

    testWidgets('keyboard activation emits exactly one event', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdToggle(checked: false, eventKey: 'notifications', onChanged: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.value, 'true');
    });

    testWidgets('a redaction scope redacts the new value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdRedactionScope(
            child: LdToggle(checked: false, eventKey: 'notifications', onChanged: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdToggle));
      await tester.pump();

      expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
    });

    testWidgets('disabled toggles emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdToggle(
            checked: false,
            eventKey: 'notifications',
            disabled: true,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdToggle));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('an identity scope becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: 'settings.notifications',
            child: LdToggle(checked: false, onChanged: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(LdToggle));
      await tester.pump();

      expect(emitter.events.single.componentId, 'settings.notifications');
    });
  });

  group('LdSwitch', () {
    testWidgets('emits one changed event with the option string', (tester) async {
      final emitter = RecordingEmitter();
      final values = <String>[];

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            value: 'ascending',
            eventKey: 'sort',
            onChanged: values.add,
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Descending'));
      await tester.pump();

      expect(values, ['descending']);
      final event = emitter.events.single;
      expect(event.action, 'changed');
      expect(event.componentType, 'switch');
      expect(event.componentId, 'sort');
      expect(event.value, 'descending');
    });

    testWidgets('keyboard activation emits exactly one event', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            value: 'ascending',
            eventKey: 'sort',
            onChanged: (_) {},
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.value, 'ascending');
    });

    testWidgets('disabled switches emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            value: 'ascending',
            eventKey: 'sort',
            disabled: true,
            onChanged: (_) {},
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Descending'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('logEvents false opts the switch out', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            value: 'ascending',
            eventKey: 'sort',
            logEvents: false,
            onChanged: (_) {},
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Descending'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('a public string value key becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            key: const ValueKey('sort'),
            value: 'ascending',
            onChanged: (_) {},
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Descending'));
      await tester.pump();

      expect(emitter.events.single.componentId, 'sort');
    });

    testWidgets('switches without identity emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdSwitch<String>(
            value: 'ascending',
            onChanged: (_) {},
            children: const {
              'ascending': Text('Ascending'),
              'descending': Text('Descending'),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Descending'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });
  });
}
