import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
      home: LdEventScope(
        emitter: emitter,
        config: config,
        child: child,
      ),
    ),
  );
}

final _tabs = [
  LdNavigationTab(
    label: 'Home',
    icon: const Icon(LucideIcons.circle),
    route: '/home',
  ),
  LdNavigationTab(
    label: 'Search',
    icon: const Icon(LucideIcons.search),
    route: '/search',
  ),
  LdNavigationTab(
    label: 'Profile',
    icon: const Icon(LucideIcons.user),
    route: '/profile',
  ),
];

void main() {
  test('resolvedEventKey prefers a non-empty event key and falls back to route', () {
    const fallback = LdNavigationTab(
      label: 'Home',
      icon: SizedBox.shrink(),
      route: '/home',
    );
    const explicit = LdNavigationTab(
      label: 'Home',
      icon: SizedBox.shrink(),
      route: '/home',
      eventKey: 'nav.home',
    );
    const blank = LdNavigationTab(
      label: 'Home',
      icon: SizedBox.shrink(),
      route: '/home',
      eventKey: '',
    );

    expect(fallback.resolvedEventKey, '/home');
    expect(explicit.resolvedEventKey, 'nav.home');
    expect(blank.resolvedEventKey, '/home');
  });

  testWidgets('tab selection emits one selected navigation event', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdScaffold(
          body: LdTabNavigation(
            tabs: _tabs,
            activeRoute: '/home',
            onTabPressed: (_) {},
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'selected');
    expect(event.componentType, 'tab');
    expect(event.componentId, '/search');
    expect(event.value, '/search');
    expect(event.route, '/search');
    expect(event.category, 'navigation');
    expect(event.level, LiquidLogLevel.info);
  });

  testWidgets('tab selection uses the tab event key as identity', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();
    final tabs = [
      LdNavigationTab(
        label: 'Home',
        icon: const Icon(LucideIcons.circle),
        route: '/home',
      ),
      LdNavigationTab(
        label: 'Search',
        icon: const Icon(LucideIcons.search),
        route: '/search',
        eventKey: 'nav.search',
      ),
    ];

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdScaffold(
          body: LdTabNavigation(
            tabs: tabs,
            activeRoute: '/home',
            onTabPressed: (_) {},
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    final event = emitter.events.single;
    expect(event.componentId, 'nav.search');
    expect(event.value, '/search');
    expect(event.route, '/search');
    expect(event.category, 'navigation');
  });

  testWidgets('an empty tab event key falls back to the route', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();
    final tabs = [
      LdNavigationTab(
        label: 'Home',
        icon: const Icon(LucideIcons.circle),
        route: '/home',
      ),
      LdNavigationTab(
        label: 'Search',
        icon: const Icon(LucideIcons.search),
        route: '/search',
        eventKey: '',
      ),
    ];

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdScaffold(
          body: LdTabNavigation(
            tabs: tabs,
            activeRoute: '/home',
            onTabPressed: (_) {},
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(emitter.events.single.componentId, '/search');
  });

  testWidgets('dragging the tab indicator emits exactly one selection event', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();
    var pressedRoute = '/home';

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdScaffold(
          body: LdTabNavigation(
            tabs: _tabs,
            activeRoute: '/home',
            onTabPressed: (route) => pressedRoute = route,
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final indicator = find.byWidgetPredicate(
      (widget) => widget is GestureDetector && widget.onHorizontalDragEnd != null,
    );
    final start = tester.getCenter(indicator);
    await tester.dragFrom(start, const Offset(250, 0));
    await tester.pumpAndSettle();

    expect(pressedRoute, isNot('/home'));
    expect(emitter.events, hasLength(1));
    expect(emitter.events.single.action, 'selected');
    expect(emitter.events.single.value, pressedRoute);
  });

  testWidgets('logEvents false opts tab navigation out', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdScaffold(
          body: LdTabNavigation(
            tabs: _tabs,
            activeRoute: '/home',
            onTabPressed: (_) {},
            logEvents: false,
            child: const Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });

  testWidgets('rail destination selection emits one selected navigation event', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();
    var selected = '';

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: SizedBox(
          width: 200,
          height: 400,
          child: LdNavigationRail(
            destinations: _tabs,
            activeRoute: '/home',
            onDestinationSelected: (route) => selected = route,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(selected, '/search');
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'selected');
    expect(event.componentType, 'navigationRail');
    expect(event.componentId, '/search');
    expect(event.value, '/search');
    expect(event.route, '/search');
    expect(event.category, 'navigation');
    expect(event.level, LiquidLogLevel.info);
  });

  testWidgets('rail selection uses the destination event key as identity', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();
    final tabs = [
      LdNavigationTab(
        label: 'Home',
        icon: const Icon(LucideIcons.circle),
        route: '/home',
      ),
      LdNavigationTab(
        label: 'Search',
        icon: const Icon(LucideIcons.search),
        route: '/search',
        eventKey: 'rail.search',
      ),
    ];

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: SizedBox(
          width: 200,
          height: 400,
          child: LdNavigationRail(
            destinations: tabs,
            activeRoute: '/home',
            onDestinationSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    final event = emitter.events.single;
    expect(event.componentId, 'rail.search');
    expect(event.value, '/search');
    expect(event.route, '/search');
    expect(event.category, 'navigation');
  });

  testWidgets('logEvents false opts the navigation rail out', (tester) async {
    ldDisableAnimations = true;
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: SizedBox(
          width: 200,
          height: 400,
          child: LdNavigationRail(
            destinations: _tabs,
            activeRoute: '/home',
            onDestinationSelected: (_) {},
            logEvents: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(emitter.events, isEmpty);
  });
}
