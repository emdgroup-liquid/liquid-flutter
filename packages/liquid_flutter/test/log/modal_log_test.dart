import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

Widget _app({
  required Widget home,
  required RecordingEmitter emitter,
  LdLogConfig config = const LdLogConfig(),
}) {
  // The event scope sits above the app Navigator: pushed modal routes are
  // overlay entries and only inherit scopes installed above the Navigator.
  return LdThemeProvider(
    theme: LdTheme(),
    child: LdEventScope(
      emitter: emitter,
      config: config,
      child: MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: home,
      ),
    ),
  );
}

Widget _openButton({
  RouteSettings? settings,
  String? eventKey,
  bool? logEvents,
  String? identityScopeId,
}) {
  final button = Builder(
    builder: (context) {
      return TextButton(
        onPressed: () {
          unawaited(
            LdModalRoute<void>(
              context: context,
              settings: settings,
              eventKey: eventKey,
              logEvents: logEvents,
              pageBuilder: (context) {
                return Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Dismiss'),
                  ),
                );
              },
            ).show(context),
          );
        },
        child: const Text('Open'),
      );
    },
  );

  if (identityScopeId == null) {
    return button;
  }
  return LdEventIdentityScope(id: identityScopeId, child: button);
}

void main() {
  testWidgets('pushing and dismissing a named modal emits opened then closed', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(settings: const RouteSettings(name: '/settings/editor')),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final opened = emitter.events.single;
    expect(opened.action, 'opened');
    expect(opened.componentType, 'modal');
    expect(opened.componentId, '/settings/editor');
    expect(opened.route, '/settings/editor');
    expect(opened.category, 'navigation');
    expect(opened.level, LiquidLogLevel.info);
    expect(opened.value, isNull);
    expect(opened.attributes, isEmpty);

    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events, hasLength(2));
    final closed = emitter.events.last;
    expect(closed.action, 'closed');
    expect(closed.componentType, 'modal');
    expect(closed.componentId, '/settings/editor');
    expect(closed.route, '/settings/editor');
    expect(closed.category, 'navigation');
    expect(closed.level, LiquidLogLevel.info);
    expect(closed.value, isNull);
  });

  testWidgets('an explicit modal event key identifies an unnamed modal route', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(eventKey: 'modal.editor'),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final opened = emitter.events.single;
    expect(opened.action, 'opened');
    expect(opened.componentId, 'modal.editor');
    expect(opened.route, '/');

    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events.last.action, 'closed');
    expect(emitter.events.last.componentId, 'modal.editor');
    expect(emitter.events.last.route, '/');
  });

  testWidgets('a modal inherits the nearest identity scope', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(identityScopeId: 'settings.modal'),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(emitter.events.single.componentId, 'settings.modal');

    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events.last.componentId, 'settings.modal');
  });

  testWidgets('an unnamed modal without identity emits nothing', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });

  testWidgets('modal route arguments are not captured', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(
          settings: const RouteSettings(
            name: '/settings/editor',
            arguments: {'payload': 'payload-secret', 'id': 42},
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events, hasLength(2));
    for (final event in emitter.events) {
      final captured = [
        event.action,
        event.componentType,
        event.componentId,
        event.route,
        event.value,
        event.attributes.toString(),
      ].join(' ');
      expect(captured, isNot(contains('payload-secret')));
      expect(captured, isNot(contains('42')));
    }
  });

  testWidgets('logEvents false opts the modal out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: _openButton(
          settings: const RouteSettings(name: '/settings/editor'),
          logEvents: false,
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });

  testWidgets('LdModalPage keeps the modal event key when creating its route', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                final page = LdModalPage<void>(
                  builder: (context) => LdModalRoute<void>(
                    context: context,
                    eventKey: 'monkey.detail',
                    pageBuilder: (context) {
                      return Center(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Dismiss'),
                        ),
                      );
                    },
                  ),
                );
                unawaited(Navigator.of(context).push(page.createRoute(context)));
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final opened = emitter.events.single;
    expect(opened.action, 'opened');
    expect(opened.componentId, 'monkey.detail');

    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();

    expect(emitter.events.last.action, 'closed');
    expect(emitter.events.last.componentId, 'monkey.detail');
  });
}
