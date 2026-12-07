import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../monkey/test_utils.dart';
import 'log_test_utils.dart';

final _routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');

Widget _harness() {
  return Provider<LdMonkeyRouteConfig<TestItem, int>>.value(
    value: _routeConfig,
    child: ListenableProvider<LdListController<TestItem, int>>.value(
      value: createTestListController(),
      child: LdMonkeyRouterAdapter<TestItem, int>(
        routeConfig: _routeConfig,
        filters: const [],
        sortOptions: const [],
        child: Builder(
          builder: (context) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => LdMonkeySelection.updateSelection<TestItem, int>(context, const {1, 2}),
                    child: const Text('Select'),
                  ),
                  TextButton(
                    onPressed: () => LdMonkeySelection.updateViewing<TestItem, int>(context, const {1}),
                    child: const Text('Open'),
                  ),
                  TextButton(
                    onPressed: () => LdMonkeySelection.updateViewing<TestItem, int>(context, const {}),
                    child: const Text('Close'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

Widget _app(RecordingEmitter emitter, {LdLogConfig config = const LdLogConfig()}) {
  final router = GoRouter(
    initialLocation: '/items',
    routes: [
      GoRoute(
        name: _routeConfig.masterRouteName,
        path: '/items',
        builder: (context, state) => _harness(),
        routes: [
          GoRoute(
            name: _routeConfig.detailRouteName,
            path: ':${_routeConfig.viewingParamName}',
            builder: (context, state) => _harness(),
          ),
        ],
      ),
    ],
  );

  // The event scope sits above the app Navigator so pushed detail routes
  // inherit it.
  return LdThemeProvider(
    theme: LdTheme(),
    child: LdEventScope(
      emitter: emitter,
      config: config,
      child: MaterialApp.router(
        localizationsDelegates: const [...liquidLocalizationsDelegates],
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  testWidgets('master-detail selection emits a navigation event with route identity', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(_app(emitter));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();

    final event = emitter.events.single;
    expect(event.action, 'selected');
    expect(event.componentType, 'monkey');
    expect(event.componentId, _routeConfig.masterRouteName);
    expect(event.route, _routeConfig.masterRouteName);
    expect(event.category, 'navigation');
    expect(event.level, LiquidLogLevel.info);
    expect(event.value, isNull);
    expect(event.attributes, isEmpty);
  });

  testWidgets('opening and closing the detail emits opened then closed', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(_app(emitter));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final opened = emitter.events.single;
    expect(opened.action, 'opened');
    expect(opened.componentType, 'monkey');
    expect(opened.componentId, _routeConfig.detailRouteName);
    expect(opened.route, _routeConfig.detailRouteName);
    expect(opened.category, 'navigation');
    expect(opened.level, LiquidLogLevel.info);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(emitter.events, hasLength(2));
    final closed = emitter.events.last;
    expect(closed.action, 'closed');
    expect(closed.componentType, 'monkey');
    expect(closed.componentId, _routeConfig.detailRouteName);
    expect(closed.route, _routeConfig.detailRouteName);
    expect(closed.category, 'navigation');
  });

  testWidgets('selection ids and query values are not captured', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(_app(emitter));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();

    final event = emitter.events.single;
    expect(event.value, isNull);
    expect(event.attributes, isEmpty);

    final captured = [
      event.action,
      event.componentType,
      event.componentId,
      event.route,
      event.attributes.toString(),
    ].join(' ');
    expect(captured, isNot(contains('1_2')));
    expect(captured, isNot(contains(_routeConfig.selectionQueryKey)));
  });

  testWidgets('logEvents false opts master-detail navigation out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(_app(emitter, config: const LdLogConfig(logEvents: false)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });
}
