import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });
  tearDown(() {
    ldDisableAnimations = false;
  });

  Future<GoRouter> pumpShell(
    WidgetTester tester, {
    required FocusNode detailFocus,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final filter = LdFilterBool<TestItem, int>(
      name: 'active',
      label: (context) => 'Active',
      icon: (context) => const Icon(Icons.check),
    );
    final routeConfig = LdMonkeyRouteConfig.identifiableInt<TestItem>(itemName: 'item');
    final router = GoRouter(
      initialLocation: '/test',
      routes: buildMonkeyRoutes<TestItem, int>(
        masterPath: '/test',
        routeConfig: routeConfig,
        modelBuilder: (context, state) => createTestModel(),
        filtersBuilder: (_) async => [filter],
        sortOptionsBuilder: (_) async => [],
        actions: const [],
        masterPage: const SizedBox(),
        detailPage: LdMonkeyScrollableDetailPage<TestItem, int>(
          builder: (context, items) => [
            TextField(focusNode: detailFocus),
          ],
        ),
      ),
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
    return router;
  }

  ExcludeFocus panelExcludeFocus(WidgetTester tester) => tester.widget<ExcludeFocus>(
        find.descendant(
          of: find.byType(PreventAutoFocus),
          matching: find.byType(ExcludeFocus),
        ),
      );

  // Filter/route synchronization uses zero-duration timers that are not
  // flushed by pumpAndSettle on their own.
  Future<void> flushAsyncTimers(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('detail focus survives shell rebuild', (tester) async {
    final detailFocus = FocusNode();
    addTearDown(detailFocus.dispose);
    final router = await pumpShell(tester, detailFocus: detailFocus);

    router.go('/test/1');
    await tester.pumpAndSettle();

    detailFocus.requestFocus();
    await tester.pump();
    expect(detailFocus.hasFocus, isTrue);

    final ctx = tester.element(find.byType(LdMonkeyShell<TestItem, int>).last);
    final state = ctx.read<LdMonkeySortAndFilterState<TestItem, int>>();
    LdMonkeySortAndFilterState.updateFilter(
      ctx,
      state.filters.first.copyWith(isOn: true),
    );
    await flushAsyncTimers(tester);

    expect(detailFocus.hasFocus, isTrue);
  });

  testWidgets('shell excludes panel focus for one frame when the detail route changes', (tester) async {
    final detailFocus = FocusNode();
    addTearDown(detailFocus.dispose);
    final router = await pumpShell(tester, detailFocus: detailFocus);

    router.go('/test/1');
    await tester.pump();
    expect(panelExcludeFocus(tester).excluding, isTrue);

    await tester.pump();
    expect(panelExcludeFocus(tester).excluding, isFalse);

    await flushAsyncTimers(tester);
  });
}
