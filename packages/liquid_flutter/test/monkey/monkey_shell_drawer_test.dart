import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

typedef _DetailFeaturesCallback = void Function(Set<LdAppBarImpliedFeature>? features);

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets(
    'side-by-side master/detail shows a single master-owned drawer toggle when the outer drawer is stacked',
    (tester) async {
      await _pumpMonkeyShell(tester);

      final shellContext = tester.element(find.byType(LdMonkeyShell<TestItem, int>));
      final drawerState = shellContext.read<LdDrawerState>();
      expect(drawerState.isSideBySide, isFalse);
      expect(drawerState.isOpen, isFalse);

      expect(find.byType(LdMonkeyMasterPage<TestItem, int>), findsOneWidget);
      expect(find.byType(LdMonkeyDetailAppBars<TestItem, int>), findsOneWidget);
      expect(_openDrawerToggles(tester), hasLength(1));

      final masterToggle = find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      );
      expect(masterToggle, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
          matching: find.byType(LdDrawerButton),
        ),
        findsNothing,
      );

      await tester.tap(masterToggle);
      await tester.pumpAndSettle();

      final openedState = tester.element(find.byType(LdMonkeyShell<TestItem, int>)).read<LdDrawerState>();
      expect(openedState.isOpen, isTrue);
    },
  );

  testWidgets(
    'side-by-side master/detail suppresses the detail drawer toggle when the master page is wrapped',
    (tester) async {
      await _pumpMonkeyShell(
        tester,
        masterPage: _MasterPageWrapper(
          child: LdMonkeyMasterPage<TestItem, int>(
            buildItem: (context, item) => LdListItem(
              title: Text(item.value?.name ?? ''),
            ),
          ),
        ),
      );

      expect(find.byType(LdMonkeyMasterPage<TestItem, int>), findsOneWidget);
      expect(find.byType(LdMonkeyDetailAppBars<TestItem, int>), findsOneWidget);
      expect(_openDrawerToggles(tester), hasLength(1));

      final masterToggle = find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      );
      expect(masterToggle, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
          matching: find.byType(LdDrawerButton),
        ),
        findsNothing,
      );

      await tester.tap(masterToggle);
      await tester.pumpAndSettle();

      final openedState = tester.element(find.byType(LdMonkeyShell<TestItem, int>)).read<LdDrawerState>();
      expect(openedState.isOpen, isTrue);
    },
  );

  testWidgets('side-by-side on macOS shows desktop window controls only on the master app bar', (tester) async {
    await _pumpMonkeyShell(
      tester,
      platform: LdPlatform.macos,
    );

    expect(
      find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'side-by-side wrapped master page on macOS suppresses detail window controls',
    (tester) async {
      await _pumpMonkeyShell(
        tester,
        platform: LdPlatform.macos,
        masterPage: _MasterPageWrapper(
          child: LdMonkeyMasterPage<TestItem, int>(
            buildItem: (context, item) => LdListItem(
              title: Text(item.value?.name ?? ''),
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(LdMonkeyMasterPage<TestItem, int>),
          matching: find.byType(MacOSWindowControls),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
          matching: find.byType(MacOSWindowControls),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('master app bar config without windowControls falls back to the detail controls', (tester) async {
    await _pumpMonkeyShell(
      tester,
      platform: LdPlatform.macos,
      masterAppBarConfig: LdMonkeyMasterAppbarConfig(
        appbarConfig: LdAppBarConfig(
          implyFeatures: const {
            LdAppBarImpliedFeature.back,
            LdAppBarImpliedFeature.close,
            LdAppBarImpliedFeature.drawerToggle,
          },
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsOneWidget,
    );
  });

  testWidgets('stacked monkey layout keeps the drawer toggle and window controls on the detail page', (tester) async {
    await _pumpMonkeyShell(
      tester,
      size: const Size(500, 800),
      platform: LdPlatform.macos,
    );

    expect(find.byType(LdMonkeyMasterPage<TestItem, int>), findsNothing);
    expect(find.byType(LdMonkeyDetailAppBars<TestItem, int>), findsOneWidget);
    expect(_openDrawerToggles(tester), hasLength(1));
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsOneWidget,
    );
  });

  testWidgets('custom master without an app bar falls back to the detail drawer toggle', (tester) async {
    await _pumpMonkeyShell(
      tester,
      platform: LdPlatform.macos,
      masterPage: const Center(child: Text('Custom master')),
    );

    expect(find.text('Custom master'), findsOneWidget);
    expect(_openDrawerToggles(tester), hasLength(1));
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(MacOSWindowControls),
      ),
      findsOneWidget,
    );
  });

  testWidgets('master app bar config without drawerToggle falls back to the detail toggle', (tester) async {
    await _pumpMonkeyShell(
      tester,
      masterAppBarConfig: LdMonkeyMasterAppbarConfig(
        appbarConfig: LdAppBarConfig(
          implyFeatures: const {LdAppBarImpliedFeature.back},
        ),
      ),
    );

    expect(_openDrawerToggles(tester), hasLength(1));
    expect(
      find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(LdMonkeyDetailAppBars<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
  });

  testWidgets('detail nested drawer keeps its own toggle when the shell has no outer drawer', (tester) async {
    await _pumpMonkeyShell(
      tester,
      outerDrawer: false,
      detailPage: LdMonkeySingleDetailPage<TestItem, int>(
        builder: (context, item) => LdScaffold(
          key: const ValueKey('nested-scaffold'),
          reflowBreakpoint: 900,
          drawer: const Center(child: Text('Nested drawer')),
          body: LdAppBar.top(
            child: LdScaffoldBody(
              children: [Text('Nested detail ${item.value?.name}')],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Nested detail Item 1'), findsOneWidget);
    expect(_openDrawerToggles(tester), hasLength(1));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nested-scaffold')),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
  });

  testWidgets('detail nested drawer keeps its own toggle alongside the outer drawer toggle', (tester) async {
    await _pumpMonkeyShell(
      tester,
      detailPage: LdMonkeySingleDetailPage<TestItem, int>(
        builder: (context, item) => LdScaffold(
          key: const ValueKey('nested-scaffold'),
          reflowBreakpoint: 900,
          drawer: const Center(child: Text('Nested drawer')),
          body: LdAppBar.top(
            child: LdScaffoldBody(
              children: [Text('Nested detail ${item.value?.name}')],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Nested detail Item 1'), findsOneWidget);
    expect(_openDrawerToggles(tester), hasLength(2));
    expect(
      find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nested-scaffold')),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
  });

  testWidgets('detail panel preserves inherited implied features while adding drawerToggle', (tester) async {
    Set<LdAppBarImpliedFeature>? detailFeatures;

    await _pumpMonkeyShell(
      tester,
      inheritedImpliedFeatures: LdAppBarImpliedFeatures(
        features: const {LdAppBarImpliedFeature.back},
      ),
      onDetailFeatures: (features) => detailFeatures = features,
    );

    expect(detailFeatures, isNotNull);
    expect(detailFeatures, contains(LdAppBarImpliedFeature.back));
    expect(detailFeatures, contains(LdAppBarImpliedFeature.drawerToggle));
  });

  testWidgets('master toggle remains singular when navigating from master to detail', (tester) async {
    final router = await _pumpMonkeyShell(tester, initialLocation: '/test');

    expect(_openDrawerToggles(tester), hasLength(1));

    router.go('/test/1');
    await pumpPastSubmitMountDelay(tester);

    expect(_openDrawerToggles(tester), hasLength(1));
    expect(
      find.descendant(
        of: find.byType(LdMonkeyMasterPage<TestItem, int>),
        matching: find.byType(LdDrawerButton),
      ),
      findsOneWidget,
    );
  });
}

List<LdDrawerButton> _openDrawerToggles(WidgetTester tester) {
  return tester
      .widgetList<LdDrawerButton>(find.byType(LdDrawerButton))
      .where((button) => button.type == LdDrawerButtonType.open)
      .toList();
}

class _MasterPageWrapper extends StatelessWidget {
  const _MasterPageWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Provider<int>.value(
      value: 1,
      child: child,
    );
  }
}

Future<GoRouter> _pumpMonkeyShell(
  WidgetTester tester, {
  Size size = const Size(800, 600),
  String initialLocation = '/test/1',
  bool outerDrawer = true,
  LdPlatform? platform,
  Widget? masterPage,
  Widget? detailPage,
  LdMonkeyMasterAppbarConfig? masterAppBarConfig,
  LdAppBarImpliedFeatures? inheritedImpliedFeatures,
  _DetailFeaturesCallback? onDetailFeatures,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final monkeyRoutes = buildMonkeyRoutes<TestItem, int>(
    masterPath: '/test',
    routeConfig: LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item'),
    modelBuilder: (context, state) => createTestModel(),
    filtersBuilder: (_) async => [],
    sortOptionsBuilder: (_) async => [],
    actions: const [],
    layoutMode: LdMonkeyLayoutMode.auto,
    reflowBreakpoint: 600,
    masterPage: masterPage ??
        LdMonkeyMasterPage<TestItem, int>(
          buildItem: (context, item) => LdListItem(
            title: Text(item.value?.name ?? ''),
          ),
        ),
    detailPage: detailPage ??
        LdMonkeyScrollableDetailPage<TestItem, int>(
          builder: (context, items) {
            onDetailFeatures?.call(context.watch<LdAppBarImpliedFeatures?>()?.features);
            return [
              for (final item in items) Text('Detail ${item.value?.name}'),
            ];
          },
        ),
  );

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: outerDrawer
        ? [
            ShellRoute(
              builder: (context, state, child) => LdScaffold(
                reflowBreakpoint: 900,
                drawer: const Center(child: Text('Drawer')),
                body: child,
              ),
              routes: monkeyRoutes,
            ),
          ]
        : monkeyRoutes,
  );

  Widget app = LdThemeProvider(
    platform: platform,
    child: MaterialApp.router(
      localizationsDelegates: const [
        ...liquidLocalizationsDelegates,
      ],
      routerConfig: router,
    ),
  );

  if (masterAppBarConfig != null) {
    app = Provider<LdMonkeyMasterAppbarConfig?>.value(
      value: masterAppBarConfig,
      child: app,
    );
  }

  if (inheritedImpliedFeatures != null) {
    app = Provider<LdAppBarImpliedFeatures?>.value(
      value: inheritedImpliedFeatures,
      child: app,
    );
  }

  await tester.pumpWidget(app);
  await pumpPastSubmitMountDelay(tester);

  return router;
}
