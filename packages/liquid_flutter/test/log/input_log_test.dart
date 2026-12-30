import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

Widget _app({
  required Widget child,
  LdEventEmitter? emitter,
  LdLogConfig config = const LdLogConfig(),
  LdTheme? theme,
}) {
  return LdThemeProvider(
    theme: theme ?? LdTheme(),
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

/// Focuses [input], types [text] and blurs it by tapping outside the field.
Future<void> _typeAndBlur(WidgetTester tester, String text) async {
  await tester.tap(find.byType(TextField));
  await tester.pump();
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.tapAt(const Offset(2, 2));
  await tester.pump();
}

Future<void> _submit(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  group('committed policy', () {
    testWidgets('emits a single debug event on submit, not per keystroke', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Al');
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();

      expect(emitter.events, isEmpty);

      await _submit(tester);

      expect(emitter.events, hasLength(1));
      final event = emitter.events.single;
      expect(event.action, 'committed');
      expect(event.componentType, 'input');
      expect(event.componentId, 'name');
      expect(event.value, 'Alice');
      expect(event.category, 'interaction');
      expect(event.level, LiquidLogLevel.debug);
    });

    testWidgets('emits a single debug event on blur', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.action, 'committed');
      expect(emitter.events.single.value, 'Alice');
      expect(emitter.events.single.level, LiquidLogLevel.debug);
    });

    testWidgets('submit followed by blur emits only one event', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();

      await _submit(tester);
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.value, 'Alice');
    });

    testWidgets('repeated blur of an unchanged value emits nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');
      expect(emitter.events, hasLength(1));

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, hasLength(1));
    });

    testWidgets('blurring an untouched input emits nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('a committed change is emitted again after further edits', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');
      await _typeAndBlur(tester, 'Bob');

      expect(emitter.events.map((event) => event.value), ['Alice', 'Bob']);
    });

    testWidgets('clearing a previously committed value emits an empty value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');
      await _typeAndBlur(tester, '');

      expect(emitter.events, hasLength(2));
      expect(emitter.events.last.value, '');
    });

    testWidgets('multiline desktop Enter commits the value', (tester) async {
      final emitter = RecordingEmitter();
      final theme = LdTheme()..platform = LdPlatform.macos;

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          theme: theme,
          child: LdInput(
            hint: 'Message',
            eventKey: 'message',
            minLines: 1,
            maxLines: 6,
            onSubmitted: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.action, 'committed');
      expect(emitter.events.single.value, 'Hello');
    });
  });

  group('policies', () {
    testWidgets('on-change policy emits trace events for each change', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(textInputCapture: LdTextInputCapture.onChange),
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'A');
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Al');
      await tester.pump();

      expect(emitter.events, hasLength(2));
      expect(emitter.events.map((event) => event.action), everyElement('changed'));
      expect(emitter.events.map((event) => event.value), ['A', 'Al']);
      expect(emitter.events.map((event) => event.level), everyElement(LiquidLogLevel.trace));

      await _submit(tester);
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();

      expect(emitter.events, hasLength(2));
    });

    testWidgets('off policy emits nothing on change, submit or blur', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(textInputCapture: LdTextInputCapture.off),
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();
      await _submit(tester);
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('a per-component policy overrides the global policy', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(textInputCapture: LdTextInputCapture.off),
          child: const LdInput(
            hint: 'Name',
            eventKey: 'name',
            textInputCapture: LdTextInputCapture.onChange,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.action, 'changed');
    });

    testWidgets('a per-component committed policy overrides a global on-change policy', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(textInputCapture: LdTextInputCapture.onChange),
          child: const LdInput(
            hint: 'Name',
            eventKey: 'name',
            textInputCapture: LdTextInputCapture.committed,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();

      expect(emitter.events, isEmpty);

      await _submit(tester);

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.action, 'committed');
    });

    testWidgets('a per-component off policy suppresses committed events', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(
            hint: 'Name',
            eventKey: 'name',
            textInputCapture: LdTextInputCapture.off,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, isEmpty);
    });
  });

  group('sensitive values', () {
    testWidgets('obscured inputs redact the committed value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Password', eventKey: 'password', obscureText: true),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'hunter2-secret');

      final event = emitter.events.single;
      expect(event.value, LiquidLogEntry.redactedValue);
      expect(event.value, isNot(contains('hunter2')));
    });

    for (final hint in const ['password', 'newPassword', 'currentPassword']) {
      testWidgets('password-like autofill hint "$hint" redacts the value', (tester) async {
        final emitter = RecordingEmitter();

        await tester.pumpWidget(
          _app(
            emitter: emitter,
            child: LdInput(hint: 'Password', eventKey: 'password', autofillHints: [hint]),
          ),
        );
        await tester.pumpAndSettle();

        await _typeAndBlur(tester, 'hunter2-secret');

        expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
      });
    }

    testWidgets('const AutofillHints constants redact the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(
            hint: 'Password',
            eventKey: 'password',
            autofillHints: [AutofillHints.password, AutofillHints.newPassword],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'hunter2-secret');

      expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
    });

    testWidgets('non-password autofill hints do not redact the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(
            hint: 'Email',
            eventKey: 'email',
            autofillHints: [AutofillHints.email],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'alice@example.com');

      expect(emitter.events.single.value, 'alice@example.com');
    });

    testWidgets('a redaction scope redacts the committed value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdRedactionScope(
            child: LdInput(hint: 'Name', eventKey: 'name'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
    });

    testWidgets('the global redactor rewrites the committed value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(redactor: MaskingRedactor()),
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'my-secret');

      expect(emitter.events.single.value, 'my-***');
    });

    testWidgets('on-change policy redacts obscured values too', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(textInputCapture: LdTextInputCapture.onChange),
          child: const LdInput(hint: 'Password', eventKey: 'password', obscureText: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'hunter2');
      await tester.pump();

      expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
    });

    testWidgets('sensitive values never reach messages, entries, streams or sinks', (tester) async {
      final log = LiquidLog();
      addTearDown(log.close);
      final streamed = <LiquidLogEntry>[];
      final subscription = log.stream.listen(streamed.add);
      addTearDown(subscription.cancel);
      final sink = _RecordingSink();
      log.addSink(sink);

      await tester.pumpWidget(
        _app(
          emitter: _LogBridge(log),
          child: const LdInput(hint: 'Password', eventKey: 'password', obscureText: true),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'hunter2-secret');

      final entry = log.entries.single;
      expect(entry.value, LiquidLogEntry.redactedValue);
      expect(entry.message, 'Input "password" committed "[REDACTED]"');
      expect(entry.toJson().toString(), isNot(contains('hunter2')));
      expect(streamed.single.toJson().toString(), isNot(contains('hunter2')));
      expect(sink.entries.single.toJson().toString(), isNot(contains('hunter2')));
    });
  });

  group('controls', () {
    testWidgets('captureValue false keeps the event and drops the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name', captureValue: false),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      final event = emitter.events.single;
      expect(event.action, 'committed');
      expect(event.value, isNull);
    });

    testWidgets('global captureValues false drops the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(captureValues: false),
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events.single.value, isNull);
    });

    testWidgets('logEvents false opts the input out', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name', logEvents: false),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, isEmpty);
    });

    testWidgets('logEvents true overrides a disabled global config', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(logEvents: false),
          child: const LdInput(hint: 'Name', eventKey: 'name', logEvents: true),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, hasLength(1));
    });

    testWidgets('disabled inputs emit nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pump();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', eventKey: 'name', disabled: true),
        ),
      );
      await tester.pump();
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });
  });

  group('identity', () {
    testWidgets('a public string value key becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', key: ValueKey('name')),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events.single.componentId, 'name');
    });

    testWidgets('an identity scope becomes the component identity', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdEventIdentityScope(
            id: 'settings.name',
            child: LdInput(hint: 'Name'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events.single.componentId, 'settings.name');
    });

    testWidgets('an input without identity emits nothing', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events, isEmpty);
    });

    testWidgets('explicit event key wins over the widget key', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: const LdInput(hint: 'Name', key: ValueKey('widget'), eventKey: 'event'),
        ),
      );
      await tester.pumpAndSettle();

      await _typeAndBlur(tester, 'Alice');

      expect(emitter.events.single.componentId, 'event');
    });
  });

  testWidgets('typing without an event scope does not throw', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          home: Scaffold(
            body: LdInput(hint: 'Name', eventKey: 'name', controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _typeAndBlur(tester, 'Alice');

    expect(tester.takeException(), isNull);
    expect(controller.text, 'Alice');
  });
}

/// Forwards interaction events into a real [LiquidLog].
class _LogBridge implements LdEventEmitter {
  _LogBridge(this.log);

  final LiquidLog log;

  @override
  void emit(LdInteractionEvent event) {
    log.logger('liquid').interaction(
          LiquidLogInteraction(
            action: event.action,
            componentType: event.componentType,
            componentId: event.componentId,
            route: event.route,
            value: event.value,
            attributes: event.attributes,
            level: event.level,
            category: event.category,
          ),
        );
  }
}

class _RecordingSink implements LiquidLogSink {
  final List<LiquidLogEntry> entries = <LiquidLogEntry>[];

  @override
  void add(LiquidLogEntry entry) => entries.add(entry);

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}
