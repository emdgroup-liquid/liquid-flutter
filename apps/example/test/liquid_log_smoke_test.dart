import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid/log/log_demo.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';

/// Mirrors the app root in `main.dart`: one scope, one controller, Liquid
/// theme and localization delegates.
Widget _app({required LiquidLogController controller, required Widget child}) {
  ldDisableAnimations = true;
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp(
        localizationsDelegates: liquidLocalizationsDelegates,
        supportedLocales: LiquidLocalizations.supportedLocales,
        home: child,
      ),
    ),
  );
}

/// Mirrors the app root with a GoRouter wired to the logging observer.
Widget _routerApp({required LiquidLogController controller, required RouterConfig<Object> router}) {
  ldDisableAnimations = true;
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp.router(
        localizationsDelegates: liquidLocalizationsDelegates,
        supportedLocales: LiquidLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  testWidgets('the example log demo records a keyed interaction and opens the console', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(controller: controller, child: const LogDemo()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('logDemoButton')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('logDemoButton')));
    await tester.pump();

    final buttonEntries = controller.entries.where((entry) => entry.componentId == 'log-demo-button');
    expect(buttonEntries, hasLength(1));
    expect(buttonEntries.single.source, LiquidLogController.interactionSource);
    expect(buttonEntries.single.action, 'pressed');
    expect(buttonEntries.single.message, 'Button "log-demo-button" pressed');

    await tester.ensureVisible(find.byKey(const ValueKey('logDemoOpenConsole')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('logDemoOpenConsole')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsoleModal')), findsOneWidget);
    expect(find.text('Button "log-demo-button" pressed'), findsWidgets);
  });

  testWidgets('the real activation path records router pushes and renders them in the console', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    final router = GoRouter(
      initialLocation: '/',
      observers: [LiquidLogNavigatorObserver(controller: controller)],
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('home')),
        ),
        GoRoute(
          path: '/details',
          builder: (context, state) => const Scaffold(body: Text('details')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(_routerApp(controller: controller, router: router));
    await tester.pumpAndSettle();

    controller.clear();
    router.push('/details');
    await tester.pumpAndSettle();

    final pushed = controller.entries.where(
      (entry) => entry.componentType == 'route' && entry.action == 'pushed' && entry.route == '/details',
    );
    expect(pushed, hasLength(1));
    expect(pushed.single.message, 'Route "/details" pushed');
    expect(pushed.single.category, 'navigation');

    await tester.pumpWidget(_app(controller: controller, child: const LiquidLogConsole()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsole')), findsOneWidget);
    expect(find.text('Route "/details" pushed'), findsOneWidget);
  });
}
