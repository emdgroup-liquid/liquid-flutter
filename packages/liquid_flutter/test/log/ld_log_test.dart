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
  return MaterialApp(
    home: Scaffold(
      body: LdEventScope(
        emitter: emitter,
        config: config,
        child: child,
      ),
    ),
  );
}

/// A widget that invokes [onTap] with its own [BuildContext].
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
  group('LdLog identity precedence', () {
    testWidgets('event key wins over widget key and identity scope', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: 'scope',
            child: _Probe(
              onTap: (context) => LdLog.interaction(
                context,
                action: 'pressed',
                componentType: 'button',
                eventKey: 'event',
                widgetKey: const ValueKey('widget'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, hasLength(1));
      expect(emitter.events.single.componentId, 'event');
    });

    testWidgets('string value key wins over identity scope', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: 'scope',
            child: _Probe(
              onTap: (context) => LdLog.interaction(
                context,
                action: 'pressed',
                componentType: 'button',
                widgetKey: const ValueKey('widget'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events.single.componentId, 'widget');
    });

    testWidgets('identity scope is the fallback when no key is available', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: 'scope',
            child: _Probe(
              onTap: (context) => LdLog.interaction(
                context,
                action: 'pressed',
                componentType: 'button',
                widgetKey: UniqueKey(),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events.single.componentId, 'scope');
    });

    testWidgets('non-string value keys are not identities', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              widgetKey: const ValueKey(3),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('empty identities are treated as absent and skipped', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: LdEventIdentityScope(
            id: '',
            child: _Probe(
              onTap: (context) => LdLog.interaction(
                context,
                action: 'pressed',
                componentType: 'button',
                eventKey: '',
                widgetKey: const ValueKey(''),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('empty event key falls through to a non-empty widget key', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: '',
              widgetKey: const ValueKey('widget'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events.single.componentId, 'widget');
    });

    testWidgets('LdLog.resolveIdentity applies the public precedence', (tester) async {
      late BuildContext context;

      await tester.pumpWidget(
        _app(
          child: LdEventIdentityScope(
            id: 'scope',
            child: Builder(
              builder: (innerContext) {
                context = innerContext;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(LdLog.resolveIdentity(context), 'scope');
      expect(LdLog.resolveIdentity(context, widgetKey: const ValueKey('widget')), 'widget');
      expect(
        LdLog.resolveIdentity(context, eventKey: 'event', widgetKey: const ValueKey('widget')),
        'event',
      );
    });
  });

  group('LdEventScope', () {
    testWidgets('interaction without a scope is a no-op', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: _Probe(onTap: (context) {
              tapped = true;
              LdLog.interaction(
                context,
                action: 'pressed',
                componentType: 'button',
                eventKey: 'save',
              );
            }),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(tapped, isTrue);
      expect(LdEventScope.maybeOf(tester.element(find.text('probe'))), isNull);
    });

    testWidgets('emit returns null without a scope and the event with one', (tester) async {
      final emitter = RecordingEmitter();
      final event = LdInteractionEvent(
        action: 'pressed',
        componentType: 'button',
        componentId: 'save',
      );

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox())));
      final outside = tester.element(find.byType(SizedBox));
      expect(LdEventScope.emit(outside, event), isNull);

      await tester.pumpWidget(_app(emitter: emitter, child: const SizedBox()));
      final inside = tester.element(find.byType(SizedBox));
      expect(LdEventScope.emit(inside, event), same(event));
      expect(emitter.events, [same(event)]);
    });

    testWidgets('global logEvents false suppresses interactions', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(logEvents: false),
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: 'save',
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });

    testWidgets('per-component logEvents true overrides the global default', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(logEvents: false),
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: 'save',
              logEvents: true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, hasLength(1));
    });

    testWidgets('per-component logEvents false suppresses interactions', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: 'save',
              logEvents: false,
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events, isEmpty);
    });
  });

  group('LdLog interaction shape', () {
    testWidgets('emits a structured interaction with route and attributes', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'changed',
              componentType: 'select',
              eventKey: 'sort',
              value: 'ascending',
              attributes: {'policy': 'committed', 'count': 1},
              level: LiquidLogLevel.debug,
              route: '/settings',
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      final event = emitter.events.single;
      expect(event.action, 'changed');
      expect(event.componentType, 'select');
      expect(event.componentId, 'sort');
      expect(event.category, 'interaction');
      expect(event.route, '/settings');
      expect(event.value, 'ascending');
      expect(event.level, LiquidLogLevel.debug);
      expect(event.attributes, {'policy': 'committed', 'count': 1});
    });

    testWidgets('resolves the route from the enclosing modal route', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/settings',
          routes: {
            '/settings': (context) => Scaffold(
                  body: LdEventScope(
                    emitter: emitter,
                    config: const LdLogConfig(),
                    child: _Probe(
                      onTap: (context) => LdLog.interaction(
                        context,
                        action: 'pressed',
                        componentType: 'button',
                        eventKey: 'save',
                      ),
                    ),
                  ),
                ),
          },
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events.single.route, '/settings');
    });
  });

  group('LdLog.resolveValue', () {
    Future<BuildContext> pumpContext(
      WidgetTester tester, {
      bool? captureValue,
      bool sensitive = false,
      Object? rawValue,
      LdLogConfig config = const LdLogConfig(),
      Widget Function(Widget child)? wrap,
    }) async {
      late BuildContext context;
      Widget probe = Builder(
        builder: (innerContext) {
          context = innerContext;
          return const SizedBox();
        },
      );
      if (wrap != null) {
        probe = wrap(probe);
      }

      await tester.pumpWidget(
        _app(config: config, child: probe),
      );
      return context;
    }

    testWidgets('converts values with toString', (tester) async {
      final context = await pumpContext(tester);
      expect(LdLog.resolveValue(context, 42), '42');
      expect(LdLog.resolveValue(context, null), isNull);
    });

    testWidgets('returns null when capture is disabled per call or globally', (tester) async {
      final context = await pumpContext(tester, config: const LdLogConfig(captureValues: false));
      expect(LdLog.resolveValue(context, 'secret', captureValue: true), isNull);

      final enabled = await pumpContext(tester);
      expect(LdLog.resolveValue(enabled, 'secret', captureValue: false), isNull);
    });

    testWidgets('redacts sensitive values', (tester) async {
      final context = await pumpContext(tester);
      expect(LdLog.resolveValue(context, 'secret', sensitive: true), LdLog.redactedValue);
    });

    testWidgets('subtree redaction scope redacts values and is nested', (tester) async {
      final outer = await pumpContext(
        tester,
        wrap: (child) => LdRedactionScope(redact: true, child: child),
      );
      expect(LdLog.resolveValue(outer, 'secret'), LdLog.redactedValue);

      final inner = await pumpContext(
        tester,
        wrap: (child) => LdRedactionScope(
          redact: true,
          child: LdRedactionScope(redact: false, child: child),
        ),
      );
      expect(LdLog.resolveValue(inner, 'secret'), 'secret');
    });

    testWidgets('applies the global redactor to the string form', (tester) async {
      final context = await pumpContext(
        tester,
        config: const LdLogConfig(redactor: MaskingRedactor()),
      );
      expect(LdLog.resolveValue(context, 'my-secret'), 'my-***');
    });

    testWidgets('never redacts the sentinel twice', (tester) async {
      final context = await pumpContext(
        tester,
        config: const LdLogConfig(redactor: MarkerRedactor('>>')),
      );
      expect(LdLog.resolveValue(context, LdLog.redactedValue), LdLog.redactedValue);
    });
  });

  group('LdLog interaction redaction', () {
    testWidgets('redacts string attributes through the global redactor', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(redactor: MaskingRedactor()),
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: 'save',
              value: 'secret',
              attributes: {'token': 'my-secret', 'count': 2},
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      final event = emitter.events.single;
      expect(event.value, '***');
      expect(event.attributes, {'token': 'my-***', 'count': 2});
    });

    testWidgets('redacts non-string attributes only when the text changes', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          config: const LdLogConfig(redactor: MarkerRedactor('>>')),
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'pressed',
              componentType: 'button',
              eventKey: 'save',
              attributes: {
                'count': 2,
                'flag': true,
                'note': 'ok',
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      final event = emitter.events.single;
      expect(event.attributes, {
        'count': '>>2',
        'flag': '>>true',
        'note': '>>ok',
      });
    });

    testWidgets('per-component captureValue false removes the value', (tester) async {
      final emitter = RecordingEmitter();

      await tester.pumpWidget(
        _app(
          emitter: emitter,
          child: _Probe(
            onTap: (context) => LdLog.interaction(
              context,
              action: 'committed',
              componentType: 'input',
              eventKey: 'email',
              value: 'secret',
              captureValue: false,
            ),
          ),
        ),
      );

      await tester.tap(find.text('probe'));
      await tester.pump();

      expect(emitter.events.single.value, isNull);
    });
  });
}
