import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';

class _MaskingRedactor implements LiquidLogRedactor {
  const _MaskingRedactor();

  @override
  String redact(String value) => value.replaceAll('secret', '***');
}

class _LoggingWidget extends StatefulWidget {
  const _LoggingWidget();

  @override
  State<_LoggingWidget> createState() => _LoggingWidgetState();
}

class _LoggingWidgetState extends State<_LoggingWidget>
    with LiquidLogStateMixin {
  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        logInfo('custom message', category: 'app');
        logInteraction(
          LiquidLogInteraction(
            action: 'pressed',
            componentType: 'custom',
            componentId: 'custom-action',
          ),
        );
      },
      child: const Text('log'),
    );
  }
}

Widget _app({
  required LiquidLogController controller,
  required Widget child,
  LdLogConfig? config,
}) {
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    config: config,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: Scaffold(
          body: Center(child: child),
        ),
      ),
    ),
  );
}

class _Probe extends StatelessWidget {
  const _Probe({required this.onTap});

  final void Function(BuildContext context) onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => onTap(context),
      child: const Text('probe'),
    );
  }
}

void main() {
  testWidgets('a keyed button press becomes a Liquid interaction entry',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LdButton(
          eventKey: 'save',
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdButton));
    await tester.pump();

    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.source, 'liquid');
    expect(entry.level, LiquidLogLevel.info);
    expect(entry.category, 'interaction');
    expect(entry.action, 'pressed');
    expect(entry.componentType, 'button');
    expect(entry.componentId, 'save');
    expect(entry.message, 'Button "save" pressed');
  });

  testWidgets(
      'LiquidLogController.recordInteraction maps every structured field',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    controller.recordInteraction(
      LdInteractionEvent(
        action: 'changed',
        componentType: 'select',
        componentId: 'sort',
        route: '/settings',
        value: 'ascending',
        attributes: const {'policy': 'committed'},
        level: LiquidLogLevel.debug,
      ),
    );

    final entry = controller.entries.single;
    expect(entry.level, LiquidLogLevel.debug);
    expect(entry.action, 'changed');
    expect(entry.componentType, 'select');
    expect(entry.componentId, 'sort');
    expect(entry.route, '/settings');
    expect(entry.value, 'ascending');
    expect(entry.attributes, {'policy': 'committed'});
    expect(entry.message, 'Select "sort" changed "ascending"');
  });

  testWidgets('LiquidLogController.recordInteraction forwards failure context',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    final error = StateError('boom');
    final stackTrace = StackTrace.current;

    controller.recordInteraction(
      LdInteractionEvent(
        action: 'failed',
        componentType: 'submit',
        componentId: 'save',
        level: LiquidLogLevel.error,
        error: error,
        stackTrace: stackTrace,
      ),
    );

    final entry = controller.entries.single;
    expect(entry.level, LiquidLogLevel.error);
    expect(entry.action, 'failed');
    expect(entry.componentType, 'submit');
    expect(entry.componentId, 'save');
    expect(entry.message, 'Submit "save" failed');
    expect(entry.error, same(error));
    expect(entry.stackTrace, same(stackTrace));
  });

  testWidgets('custom widgets can record interactions through the scope',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: _Probe(
          onTap: (context) => LdLog.interaction(
            context,
            action: 'pressed',
            componentType: 'custom',
            eventKey: 'custom-action',
            value: 'detail',
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    final entry = controller.entries.single;
    expect(entry.source, 'liquid');
    expect(entry.message, 'Component "custom-action" pressed "detail"');
  });

  testWidgets('LiquidLogStateMixin provides level and interaction helpers',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: const _LoggingWidget(),
      ),
    );

    await tester.tap(find.text('log'));
    await tester.pump();

    expect(controller.entries, hasLength(2));
    expect(controller.entries.first.source, '_LoggingWidgetState');
    expect(controller.entries.first.message, 'custom message');
    expect(controller.entries.first.category, 'app');
    expect(controller.entries.last.componentId, 'custom-action');
  });

  testWidgets('custom logging without a scope fails clearly', (tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                expect(LiquidLogScope.maybeOf(context), isNull);
                expect(
                  () => LiquidLogScope.of(context),
                  throwsA(isA<FlutterError>()),
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
  });

  testWidgets('two sibling scopes are isolated', (tester) async {
    final first = LiquidLogController();
    final second = LiquidLogController();
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: LiquidLogScope(
                    controller: first,
                    captureErrors: false,
                    child: LdButton(
                      eventKey: 'first',
                      onPressed: () {},
                      child: const Text('First'),
                    ),
                  ),
                ),
                Expanded(
                  child: LiquidLogScope(
                    controller: second,
                    captureErrors: false,
                    child: LdButton(
                      eventKey: 'second',
                      onPressed: () {},
                      child: const Text('Second'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('First'));
    await tester.pump();

    expect(first.entries, hasLength(1));
    expect(first.entries.single.componentId, 'first');
    expect(second.entries, isEmpty);

    await tester.tap(find.text('Second'));
    await tester.pump();

    expect(first.entries, hasLength(1));
    expect(second.entries.single.componentId, 'second');
  });

  testWidgets('a nested scope wins over its parent', (tester) async {
    final outer = LiquidLogController();
    final inner = LiquidLogController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);

    await tester.pumpWidget(
      LiquidLogScope(
        controller: outer,
        captureErrors: false,
        child: LdThemeProvider(
          theme: LdTheme(),
          child: MaterialApp(
            localizationsDelegates: const [LiquidLocalizations.delegate],
            home: Scaffold(
              body: LiquidLogScope(
                controller: inner,
                captureErrors: false,
                child: LdButton(
                  eventKey: 'save',
                  onPressed: () {},
                  child: const Text('Save'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(outer.entries, isEmpty);
    expect(inner.entries, hasLength(1));
  });

  testWidgets('components no-op without a LiquidLogScope', (tester) async {
    var presses = 0;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: LdButton(
                eventKey: 'save',
                onPressed: () => presses++,
                child: const Text('Save'),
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

  testWidgets('scope config logEvents false suppresses entries',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        config: const LdLogConfig(logEvents: false),
        child: LdButton(
          eventKey: 'save',
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(controller.entries, isEmpty);
  });

  testWidgets('changing controller config takes effect without remounting',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LdButton(
          eventKey: 'save',
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.config = const LdLogConfig(logEvents: false);
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(controller.entries, isEmpty);
  });

  testWidgets(
      'the controller redactor keeps values out of messages and entries',
      (tester) async {
    final controller = LiquidLogController(redactor: const _MaskingRedactor());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: _Probe(
          onTap: (context) => LdLog.interaction(
            context,
            action: 'pressed',
            componentType: 'button',
            eventKey: 'save',
            value: 'my-secret',
            attributes: const {'token': 'my-secret'},
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    final entry = controller.entries.single;
    expect(entry.value, 'my-***');
    expect(entry.message, 'Button "save" pressed "my-***"');
    expect(entry.attributes['token'], 'my-***');
  });

  testWidgets('the config redactor applies before event construction',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        config: const LdLogConfig(redactor: _MaskingRedactor()),
        child: _Probe(
          onTap: (context) => LdLog.interaction(
            context,
            action: 'pressed',
            componentType: 'button',
            eventKey: 'save',
            value: 'my-secret',
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    expect(controller.entries.single.value, 'my-***');
    expect(controller.entries.single.message, 'Button "save" pressed "my-***"');
  });

  testWidgets('a subtree redaction scope hides sensitive values end to end',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: LdRedactionScope(
          redact: true,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'committed',
              componentType: 'input',
              eventKey: 'email',
              value: 'secret@example.com',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    final entry = controller.entries.single;
    expect(entry.value, LiquidLogEntry.redactedValue);
    expect(entry.message, 'Input "email" committed "[REDACTED]"');
  });

  testWidgets('per-component value capture can be disabled', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        child: _Probe(
          onTap: (context) => LdLog.interaction(
            context,
            action: 'committed',
            componentType: 'input',
            eventKey: 'email',
            value: 'secret@example.com',
            captureValue: false,
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    final entry = controller.entries.single;
    expect(entry.value, isNull);
    expect(entry.message, 'Input "email" committed');
  });

  testWidgets('global value capture can be disabled', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        controller: controller,
        config: const LdLogConfig(captureValues: false),
        child: _Probe(
          onTap: (context) => LdLog.interaction(
            context,
            action: 'pressed',
            componentType: 'button',
            eventKey: 'save',
            value: 'detail',
          ),
        ),
      ),
    );

    await tester.tap(find.text('probe'));
    await tester.pump();

    expect(controller.entries.single.value, isNull);
  });

  testWidgets('the controller exposes entries, stream, flush, and clear',
      (tester) async {
    final controller = LiquidLogController(capacity: 2);
    addTearDown(controller.dispose);

    final seen = <LiquidLogEntry>[];
    final subscription = controller.stream.listen(seen.add);
    addTearDown(subscription.cancel);

    controller.logger('app').info('one');
    controller.recordInteraction(
      LdInteractionEvent(
        action: 'pressed',
        componentType: 'button',
        componentId: 'save',
      ),
    );
    controller.recordInteraction(
      LdInteractionEvent(
        action: 'pressed',
        componentType: 'button',
        componentId: 'cancel',
      ),
    );

    await tester.pump();

    expect(controller.entries, hasLength(2));
    expect(controller.entries.first.componentId, 'save');
    expect(controller.entries.last.componentId, 'cancel');
    expect(seen, hasLength(3));

    await controller.flush();
    controller.clear();
    expect(controller.entries, isEmpty);
  });

  testWidgets('a scope without a controller owns and disposes one',
      (tester) async {
    late LiquidLogController resolved;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: LiquidLogScope(
            captureErrors: false,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  resolved = LiquidLogScope.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(resolved, isA<LiquidLogController>());

    // Unmounting disposes the owned controller without throwing.
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
