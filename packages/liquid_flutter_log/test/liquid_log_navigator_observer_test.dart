import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({
  required LiquidLogController controller,
  required List<NavigatorObserver> observers,
  Widget? home,
}) {
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        navigatorObservers: observers,
        home: home ?? const Scaffold(body: Text('home')),
        routes: {
          '/details': (context) => Scaffold(
                body: Column(
                  children: [
                    const Text('details'),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('pop'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context)
                          .pushReplacementNamed('/replacement'),
                      child: const Text('replace'),
                    ),
                  ],
                ),
              ),
          '/replacement': (_) => const Scaffold(body: Text('replacement')),
        },
      ),
    ),
  );
}

class _PushButton extends StatelessWidget {
  const _PushButton({required this.route});

  final String route;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pushNamed(route),
      child: const Text('push'),
    );
  }
}

class _PushWithArgumentsButton extends StatelessWidget {
  const _PushWithArgumentsButton({required this.arguments});

  final Object? arguments;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () =>
          Navigator.of(context).pushNamed('/details', arguments: arguments),
      child: const Text('push-args'),
    );
  }
}

class _PushUnnamedButton extends StatelessWidget {
  const _PushUnnamedButton();

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('unnamed'))),
      ),
      child: const Text('push-unnamed'),
    );
  }
}

class _Payload {
  const _Payload();

  @override
  String toString() => 'payload-1';
}

class _TabRouteNavigation extends StatelessWidget {
  const _TabRouteNavigation();

  @override
  Widget build(BuildContext context) {
    return LdScaffold(
      body: LdTabNavigation(
        tabs: [
          LdNavigationTab(
            label: 'Home',
            icon: const Icon(Icons.circle),
            route: '/home',
          ),
          LdNavigationTab(
            label: 'Details',
            icon: const Icon(Icons.search),
            route: '/details',
          ),
        ],
        activeRoute: '/home',
        onTabPressed: (route) => Navigator.of(context).pushNamed(route),
        child: const Center(child: Text('body')),
      ),
    );
  }
}

class _DeclarativeNavigator extends StatefulWidget {
  const _DeclarativeNavigator({required this.observer});

  final NavigatorObserver observer;

  @override
  State<_DeclarativeNavigator> createState() => _DeclarativeNavigatorState();
}

class _DeclarativeNavigatorState extends State<_DeclarativeNavigator> {
  final List<Page<void>> _pages = [
    const MaterialPage<void>(
        key: ValueKey('/first'), name: '/first', child: Text('first')),
    const MaterialPage<void>(
        key: ValueKey('/second'), name: '/second', child: Text('second')),
    const MaterialPage<void>(
        key: ValueKey('/third'), name: '/third', child: Text('third')),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton(
          // Removing a non-topmost page produces a route removal rather than a
          // pop. The default transition delegate pops the topmost page instead.
          onPressed: () => setState(() => _pages.removeAt(1)),
          child: const Text('remove'),
        ),
        Expanded(
          child: Navigator(
            observers: [widget.observer],
            pages: List.of(_pages),
            onDidRemovePage: (_) {},
          ),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('a push records one navigation entry', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();

    // The observer also records the initial route; clear it to isolate the push.
    controller.clear();
    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.source, 'liquid.navigation');
    expect(entry.level, LiquidLogLevel.debug);
    expect(entry.category, 'navigation');
    expect(entry.action, 'pushed');
    expect(entry.componentType, 'route');
    expect(entry.componentId, '/details');
    expect(entry.route, '/details');
    expect(entry.attributes['previousRoute'], '/');
    expect(entry.message, 'Route "/details" pushed');
  });

  testWidgets('a pop records one navigation entry with previous route context',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('pop'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.action, 'popped');
    expect(entry.componentId, '/details');
    expect(entry.route, '/details');
    expect(entry.attributes['previousRoute'], '/');
    expect(entry.message, 'Route "/details" popped');
  });

  testWidgets('a replacement records one navigation entry with the old route',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('replace'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.action, 'replaced');
    expect(entry.componentId, '/replacement');
    expect(entry.route, '/replacement');
    expect(entry.attributes['previousRoute'], '/details');
    expect(entry.message, 'Route "/replacement" replaced');
  });

  testWidgets(
      'a removal records one navigation entry with previous route context',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: const [],
        home: _DeclarativeNavigator(observer: observer),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('remove'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.action, 'removed');
    expect(entry.componentId, '/second');
    expect(entry.route, '/second');
    expect(entry.attributes['previousRoute'], '/first');
    expect(entry.message, 'Route "/second" removed');
  });

  testWidgets('an unnamed route is recorded without throwing', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushUnnamedButton()),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push-unnamed'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(controller.entries, hasLength(1));
    final entry = controller.entries.single;
    expect(entry.action, 'pushed');
    expect(entry.componentId, LiquidLogNavigatorObserver.unnamedRoute);
    expect(entry.route, isNull);
    expect(entry.attributes['previousRoute'], '/');
    expect(entry.message, 'Route "<unnamed>" pushed');
  });

  testWidgets('route arguments are excluded by default', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(
          body: _PushWithArgumentsButton(
            arguments: {'token': 'secret-token', 'payload': _Payload()},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push-args'));
    await tester.pumpAndSettle();

    final entry = controller.entries.single;
    expect(entry.attributes.containsKey('arguments'), isFalse);
    expect(entry.attributes.values.join(','), isNot(contains('secret-token')));
    expect(entry.attributes.values.join(','), isNot(contains('payload-1')));
  });

  testWidgets('includeArguments captures a safe string representation only',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(
        controller: controller, includeArguments: true);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(
          body: _PushWithArgumentsButton(
            arguments: {'token': 'abc', 'payload': _Payload()},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push-args'));
    await tester.pumpAndSettle();

    final arguments = controller.entries.single.attributes['arguments']
        as Map<String, Object?>;
    expect(arguments['token'], 'abc');
    expect(arguments['payload'], 'payload-1');
    expect(arguments['payload'], isA<String>());
  });

  testWidgets('missing arguments are tolerated when arguments are included',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(
        controller: controller, includeArguments: true);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final entry = controller.entries.single;
    expect(entry.attributes.containsKey('arguments'), isFalse);
  });

  testWidgets('each transition is recorded exactly once', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pop'));
    await tester.pumpAndSettle();

    expect(
        controller.entries.map((entry) => entry.action), ['pushed', 'popped']);
  });

  testWidgets('an observer accepts a logger instead of a controller',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(
      logger: controller.logger(LiquidLogNavigatorObserver.navigationSource),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();

    expect(controller.entries.single.source,
        LiquidLogNavigatorObserver.navigationSource);
  });

  testWidgets('an observer without a logger is a harmless no-op',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver();

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const Scaffold(body: _PushButton(route: '/details')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(controller.entries, isEmpty);
  });

  testWidgets(
      'semantic tab selection and the route push are separate, correlatable entries',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final observer = LiquidLogNavigatorObserver(controller: controller);

    await tester.pumpWidget(
      _app(
        controller: controller,
        observers: [observer],
        home: const _TabRouteNavigation(),
      ),
    );
    await tester.pumpAndSettle();
    controller.clear();

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();

    expect(controller.entries, hasLength(2));
    final selection = controller.entries.first;
    final transition = controller.entries.last;

    expect(selection.source, 'liquid');
    expect(selection.componentType, 'tab');
    expect(selection.action, 'selected');
    expect(selection.category, 'navigation');
    expect(selection.value, '/details');
    expect(selection.route, '/details');

    expect(transition.source, LiquidLogNavigatorObserver.navigationSource);
    expect(transition.componentType, 'route');
    expect(transition.action, 'pushed');
    expect(transition.category, 'navigation');
    expect(transition.route, selection.route);
    expect(transition.timestamp.isBefore(selection.timestamp), isFalse);
  });
}
