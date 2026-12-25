import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets(
    'side-by-side master/detail shows a single drawer toggle when the outer drawer is stacked',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final router = GoRouter(
        initialLocation: '/test/1',
        routes: [
          ShellRoute(
            builder: (context, state, child) => LdScaffold(
              reflowBreakpoint: 900,
              drawer: const Center(child: Text('Drawer')),
              body: child,
            ),
            routes: buildMonkeyRoutes<TestItem, int>(
              masterPath: '/test',
              routeConfig: LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item'),
              modelBuilder: (context, state) => createTestModel(),
              filtersBuilder: (_) async => [],
              sortOptionsBuilder: (_) async => [],
              actions: const [],
              layoutMode: LdMonkeyLayoutMode.auto,
              reflowBreakpoint: 600,
              masterPage: LdMonkeyMasterPage<TestItem, int>(
                buildItem: (context, item) => LdListItem(
                  title: Text(item.value?.name ?? ''),
                ),
              ),
              detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
                builder: (context, items) => [
                  for (final item in items) Text('Detail ${item.value?.name}'),
                ],
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        LdThemeProvider(
          child: MaterialApp.router(
            localizationsDelegates: const [
              ...liquidLocalizationsDelegates,
            ],
            routerConfig: router,
          ),
        ),
      );
      await pumpPastSubmitMountDelay(tester);

      final shellContext = tester.element(find.byType(LdMonkeyShell<TestItem, int>));
      final drawerState = shellContext.read<LdDrawerState>();
      expect(drawerState.isSideBySide, isFalse);
      expect(drawerState.isOpen, isFalse);

      expect(find.byType(LdMonkeyMasterPage<TestItem, int>), findsOneWidget);
      expect(find.byType(LdMonkeyDetailAppBars<TestItem, int>), findsOneWidget);

      final openDrawerToggles = tester
          .widgetList<LdDrawerButton>(find.byType(LdDrawerButton))
          .where((button) => button.type == LdDrawerButtonType.open);
      expect(openDrawerToggles, hasLength(1));
      expect(
        find.descendant(
          of: find.byType(LdMonkeyMasterPage<TestItem, int>),
          matching: find.byType(LdDrawerButton),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
          matching: find.byType(LdDrawerButton),
        ),
        findsNothing,
      );
    },
  );
}
