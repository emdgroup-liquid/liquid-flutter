import 'dart:async';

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

LdSubmit<int, void> _submit({
  LdSubmitConfig<int, void>? config,
  String? eventKey,
  bool? logEvents,
  Key? key,
  LdSubmitController<int, void>? controller,
}) {
  return LdSubmit<int, void>(
    key: key,
    controller: controller,
    eventKey: eventKey,
    logEvents: logEvents,
    mountChildImmediately: true,
    config: config,
  );
}

List<String> _actions(RecordingEmitter emitter) => emitter.events.map((event) => event.action).toList();

void main() {
  testWidgets('a successful submit emits started then succeeded', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          eventKey: 'save',
          config: LdSubmitConfig<int, void>(action: (_) => completer.future),
        ),
      ),
    );
    await tester.pump();

    // The initial idle state must not produce an event.
    expect(emitter.events, isEmpty);

    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(_actions(emitter), ['started']);
    final started = emitter.events.single;
    expect(started.componentType, 'submit');
    expect(started.componentId, 'save');
    expect(started.category, 'interaction');
    expect(started.level, LiquidLogLevel.debug);

    completer.complete(42);
    await tester.pumpAndSettle();

    expect(_actions(emitter), ['started', 'succeeded']);
    final succeeded = emitter.events.last;
    expect(succeeded.componentType, 'submit');
    expect(succeeded.componentId, 'save');
    expect(succeeded.category, 'interaction');
    expect(succeeded.level, LiquidLogLevel.info);
    expect(succeeded.value, isNull);
  });

  testWidgets('a failed submit emits started then failed with error and stack trace', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<void>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          eventKey: 'save',
          config: LdSubmitConfig<int, void>(
            action: (_) async {
              await completer.future;
              throw StateError('boom');
            },
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Submit'));
    await tester.pump();

    completer.complete();
    await tester.pumpAndSettle();

    expect(_actions(emitter), ['started', 'failed']);
    final failed = emitter.events.last;
    expect(failed.componentType, 'submit');
    expect(failed.componentId, 'save');
    expect(failed.category, 'interaction');
    expect(failed.level, LiquidLogLevel.error);
    expect(failed.error, isNotNull);
    expect(failed.error.toString(), contains('boom'));
    expect(failed.stackTrace, isNotNull);
  });

  testWidgets('cancelling a submit emits started then cancelled', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          eventKey: 'save',
          config: LdSubmitConfig<int, void>(
            allowCancel: true,
            action: (_) => completer.future,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Submit'));
    await tester.pump();
    expect(_actions(emitter), ['started']);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(_actions(emitter), ['started', 'cancelled']);
    final cancelled = emitter.events.last;
    expect(cancelled.componentType, 'submit');
    expect(cancelled.componentId, 'save');
    expect(cancelled.level, LiquidLogLevel.info);

    // A late completion of the cancelled attempt must not add more events.
    completer.complete(99);
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started', 'cancelled']);
  });

  testWidgets('resetting after a result does not emit cancelled', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig<int, void>(
        allowCancel: true,
        action: (_) => completer.future,
      ),
    );

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(controller: controller, eventKey: 'save'),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started', 'succeeded']);

    controller.reset();
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started', 'succeeded']);
  });

  testWidgets('an explicit event key wins over the widget key', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          key: const ValueKey('widget'),
          eventKey: 'event',
          config: LdSubmitConfig<int, void>(action: (_) => completer.future),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(emitter.events.map((event) => event.componentId).toSet(), {'event'});
  });

  testWidgets('a public string value key becomes the submit identity', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          key: const ValueKey('save'),
          config: LdSubmitConfig<int, void>(action: (_) => completer.future),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(emitter.events.map((event) => event.componentId).toSet(), {'save'});
  });

  testWidgets('an identity scope becomes the submit identity', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdEventIdentityScope(
          id: 'settings.save',
          child: _submit(
            config: LdSubmitConfig<int, void>(action: (_) => completer.future),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(emitter.events.map((event) => event.componentId).toSet(), {'settings.save'});
  });

  testWidgets('a submit without any identity emits nothing', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();
    var triggered = false;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          config: LdSubmitConfig<int, void>(
            action: (_) {
              triggered = true;
              return completer.future;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(triggered, isTrue);
    expect(emitter.events, isEmpty);
  });

  testWidgets('logEvents false opts a submit out', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(
          eventKey: 'save',
          logEvents: false,
          config: LdSubmitConfig<int, void>(action: (_) => completer.future),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });

  testWidgets('the global logEvents switch suppresses submit events', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(logEvents: false),
        child: _submit(
          eventKey: 'save',
          config: LdSubmitConfig<int, void>(action: (_) => completer.future),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });

  testWidgets('form arguments and results are not captured', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<_Payload>();
    const formValue = 'secret-form-value';

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSubmit<_Payload, String>(
          eventKey: 'save',
          mountChildImmediately: true,
          arg: formValue,
          config: LdSubmitConfig<_Payload, String>(
            action: (arg) {
              expect(arg, formValue);
              return completer.future;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(const _Payload('server-payload'));
    await tester.pumpAndSettle();

    expect(_actions(emitter), ['started', 'succeeded']);
    for (final event in emitter.events) {
      expect(event.value, isNull);
      expect(event.attributes, isEmpty);
      expect(event.error, isNull);
      expect(event.stackTrace, isNull);
    }
  });

  testWidgets('button pressed events stay distinct from submit lifecycles', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdEventIdentityScope(
          id: 'settings.save',
          child: _submit(
            config: LdSubmitConfig<int, void>(action: (_) => completer.future),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    final pressed = emitter.events.where((event) => event.action == 'pressed').toList();
    final lifecycles = emitter.events.where((event) => event.componentType == 'submit').toList();

    expect(pressed, hasLength(1));
    expect(pressed.single.componentType, 'button');
    expect(pressed.single.componentId, 'settings.save');

    expect(lifecycles.map((event) => event.action).toList(), ['started', 'succeeded']);
    expect(lifecycles.every((event) => event.componentId == 'settings.save'), isTrue);
    expect(lifecycles.where((event) => event.action == 'started'), hasLength(1));
  });

  testWidgets('an externally supplied controller emits lifecycle events', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig<int, void>(action: (_) => completer.future),
    );

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(controller: controller, eventKey: 'save'),
      ),
    );
    await tester.pump();

    controller.trigger();
    await tester.pump();
    expect(_actions(emitter), ['started']);

    completer.complete(7);
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started', 'succeeded']);
  });

  testWidgets('replacing the controller follows the new one only', (tester) async {
    final emitter = RecordingEmitter();
    final firstCompleter = Completer<int>();
    final secondCompleter = Completer<int>();
    final first = LdSubmitController<int, void>(
      config: LdSubmitConfig<int, void>(action: (_) => firstCompleter.future),
    );
    final second = LdSubmitController<int, void>(
      config: LdSubmitConfig<int, void>(action: (_) => secondCompleter.future),
    );

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(controller: first, eventKey: 'save'),
      ),
    );
    await tester.pump();

    first.trigger();
    await tester.pump();
    expect(_actions(emitter), ['started']);

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(controller: second, eventKey: 'save'),
      ),
    );
    await tester.pump();

    // The old controller is no longer observed.
    firstCompleter.complete(1);
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started']);

    second.trigger();
    await tester.pump();
    secondCompleter.complete(2);
    await tester.pumpAndSettle();
    expect(_actions(emitter), ['started', 'started', 'succeeded']);
  });

  testWidgets('no submit events are emitted after the widget is unmounted', (tester) async {
    final emitter = RecordingEmitter();
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig<int, void>(action: (_) => completer.future),
    );

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: _submit(controller: controller, eventKey: 'save'),
      ),
    );
    await tester.pump();

    controller.trigger();
    await tester.pump();
    expect(_actions(emitter), ['started']);

    await tester.pumpWidget(_app(emitter: emitter, child: const SizedBox()));
    completer.complete(3);
    await tester.pumpAndSettle();

    expect(_actions(emitter), ['started']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('submitting without an event scope does not throw', (tester) async {
    final completer = Completer<int>();

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: _submit(
                eventKey: 'save',
                config: LdSubmitConfig<int, void>(action: (_) => completer.future),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    completer.complete(1);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

class _Payload {
  const _Payload(this.description);

  final String description;

  @override
  String toString() => 'Payload($description)';
}
