import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'test_utils.dart';

final _paletteVisibility = LdMonkeyActionVisibility<TestItem, int>(
  location: LdMonkeyActionLocation.palette,
);

LdMonkeyBareChildAction<TestItem, int> _bareAction(
  String label, {
  Set<LdMonkeyActionVisibility<TestItem, int>>? visibility,
  Set<ShortcutActivator> shortcuts = const {},
  Future<void> Function(LdMonkeyActionContext<TestItem, int> ctx)? onTrigger,
  Widget Function(LdMonkeyActionContext<TestItem, int> ctx, Future<void> Function() trigger)? builder,
}) {
  return LdMonkeyBareChildAction<TestItem, int>(
    visibility: visibility ??
        {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterAppBar,
          ),
          _paletteVisibility,
        },
    shortcutActivators: shortcuts,
    onTrigger: onTrigger ?? (ctx) async {},
    builder: builder ??
        (ctx, trigger) => LdAppBarAction(
              onPressed: trigger,
              child: Text(label),
            ),
  );
}

Widget _harness({
  required LdCommandPaletteController controller,
  required List<LdMonkeyAction<TestItem, int>> actions,
  required LdListController<TestItem, int> repository,
  required TestSortAndFilterState<TestItem, int> shellState,
  LdMonkeySelection<TestItem, int>? selection,
  List<LdMonkeyActionLocation>? locations,
  Widget? child,
  bool includeLocation = true,
}) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: LdScaffold(
        body: Provider<String>.value(
          value: 'app-context',
          child: wrapMonkeyActionBuild(
            repository: repository,
            shellState: shellState,
            location: LdMonkeyActionLocation.masterAppBar,
            selection: selection,
            actions: actions,
            includeLocation: includeLocation,
            child: LdCommandScopeHost(
              controller: controller,
              child: LdMonkeyActionPaletteScope<TestItem, int>(
                id: 'test',
                title: 'Test actions',
                searchHint: 'test actions',
                locations: locations ?? LdMonkeyActionPaletteScope.defaultLocations,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

List<LdCommandItem> _items(LdCommandPaletteController controller) =>
    [for (final group in controller.composedGroups) ...group.items];

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  testWidgets('palette location is part of adaptive selection', (tester) async {
    await tester.pumpWidget(
      Provider.value(
        value: LdMonkeyActionLocation.palette,
        child: Provider.value(
          value: LdMonkeySelection<TestItem, int>(
            selection: {1, 2},
            viewing: {3},
            showSelectionControls: false,
          ),
          child: Builder(
            builder: (context) {
              expect(
                LdMonkeySelection.adaptive<TestItem, int>(context),
                equals({1, 2}),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  });

  testWidgets('delete label uses palette selection without a location provider', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: [deleteAction<TestItem, int>()],
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
        selection: LdMonkeySelection<TestItem, int>(
          selection: {1, 2},
          viewing: {3},
          showSelectionControls: false,
        ),
        includeLocation: false,
      ),
    );
    await pumpPastSubmitMountDelay(tester);

    final command = _items(controller).whereType<LdSubmitCommand<dynamic>>().single;
    expect(command.titleText, 'Delete 1 item');
  });

  testWidgets('delete label falls back to selection without a location provider', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: [deleteAction<TestItem, int>()],
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
        selection: LdMonkeySelection<TestItem, int>(
          selection: {1, 2},
          viewing: {},
          showSelectionControls: false,
        ),
        includeLocation: false,
      ),
    );
    await pumpPastSubmitMountDelay(tester);

    final command = _items(controller).whereType<LdSubmitCommand<dynamic>>().single;
    expect(command.titleText, 'Delete 2 items');
  });

  testWidgets('visible palette actions appear and invisible ones are omitted', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final actions = [
      _bareAction('Visible'),
      _bareAction(
        'Hidden by predicate',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.palette,
            isVisible: _neverVisible,
          ),
        },
      ),
      _bareAction(
        'App bar only',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterAppBar,
          ),
        },
      ),
      _bareAction(
        'No label',
        builder: (ctx, trigger) => const SizedBox.shrink(),
      ),
    ];

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: actions,
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await tester.pump();

    final labels = _items(controller).map((item) => item.titleText).toList();
    expect(labels, contains('Visible'));
    expect(labels, isNot(contains('Hidden by predicate')));
    expect(labels, isNot(contains('App bar only')));
    expect(labels, isNot(contains('No label')));
  });

  testWidgets('rows are grouped by location with app bar labels and icons', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final actions = [
      _bareAction(
        'App action',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterAppBar,
          ),
          _paletteVisibility,
        },
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.keyA, meta: true),
        },
      ),
      _bareAction(
        'Selection action',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterSecondary,
          ),
          _paletteVisibility,
        },
      ),
      _bareAction(
        'Item action',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.context,
          ),
          _paletteVisibility,
        },
      ),
    ];

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: actions,
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await tester.pump();

    final groups = controller.composedGroups;
    expect(groups.map((group) => group.title), ['Actions', 'Selection', 'Item']);
    expect(groups.map((group) => group.icon), [
      LucideIcons.zap,
      LucideIcons.listChecks,
      LucideIcons.mousePointerClick,
    ]);
    expect(groups[0].items.single.titleText, 'App action');
    expect(groups[1].items.single.titleText, 'Selection action');
    expect(groups[2].items.single.titleText, 'Item action');
    expect(
      groups[0].items.single.shortcuts,
      contains(const SingleActivator(LogicalKeyboardKey.keyA, meta: true)),
    );
  });

  testWidgets('labels, tooltips and icons come from the action trigger', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final action = _bareAction(
      'unused',
      builder: (ctx, trigger) => LdAppBarAction(
        onPressed: trigger,
        tooltip: 'Runs the thing',
        leading: const Icon(LucideIcons.star),
        child: const Text('Do the thing'),
      ),
    );

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: [action],
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await tester.pump();

    final command = _items(controller).single;
    expect(command.titleText, 'Do the thing');
    expect(command.subtitleText, 'Runs the thing');
    expect(command.leading, isA<Icon>());
    expect((command.leading as Icon).icon, LucideIcons.star);
  });

  testWidgets('submit row titles prefer child and childBuilder text over tooltip', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final actions = [
      LdMonkeySubmitAction<TestItem, int, String>(
        id: 'done',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterAppBar,
          ),
          _paletteVisibility,
        },
        tooltip: (_) => 'Mark as done',
        submitConfig: (_) => const LdMonkeySubmitConfig(),
        onSubmit: (ctx) async => 'done',
        child: const Text('Done'),
      ),
      LdMonkeySubmitAction<TestItem, int, String>(
        id: 'duplicate',
        visibility: {
          LdMonkeyActionVisibility<TestItem, int>(
            location: LdMonkeyActionLocation.masterAppBar,
          ),
          _paletteVisibility,
        },
        tooltip: (_) => 'Duplicate selection',
        submitConfig: (_) => const LdMonkeySubmitConfig(),
        onSubmit: (ctx) async => 'duplicated',
        childBuilder: (_) => const Text('Duplicate'),
      ),
    ];

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: actions,
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await pumpPastSubmitMountDelay(tester);

    final commands = _items(controller).whereType<LdSubmitCommand<String>>().toList();
    expect(commands.map((command) => command.titleText), ['Done', 'Duplicate']);
    expect(commands.map((command) => command.subtitleText), [
      'Mark as done',
      'Duplicate selection',
    ]);
  });

  testWidgets('non-submit commands trigger the action with the app context', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    LdMonkeyActionContext<TestItem, int>? received;
    final action = _bareAction(
      'Run',
      onTrigger: (ctx) async {
        received = ctx;
      },
    );

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: [action],
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await tester.pump();

    final command = _items(controller).whereType<LdCommand>().single;
    await controller.activate(command);
    await tester.pump();

    expect(received, isNotNull);
    expect(received!.location, LdMonkeyActionLocation.palette);
    expect(received!.appContext.read<String>(), 'app-context');
    expect(received!.selectedIds, isEmpty);
  });

  testWidgets('submit commands reuse the registered controller and snapshot', (tester) async {
    final controller = LdCommandPaletteController();

    LdMonkeyActionContext<TestItem, int>? submitted;
    final action = LdMonkeySubmitAction<TestItem, int, String>(
      id: 'submit-me',
      visibility: {
        LdMonkeyActionVisibility<TestItem, int>(
          location: LdMonkeyActionLocation.masterAppBar,
        ),
        _paletteVisibility,
      },
      tooltip: (_) => 'Submit tooltip',
      submitConfig: (_) => const LdMonkeySubmitConfig(),
      onSubmit: (ctx) async {
        submitted = ctx;
        return 'done';
      },
      child: const Text('Submit me'),
    );

    await tester.pumpWidget(
      _harness(
        controller: controller,
        actions: [action],
        repository: createTestListController(),
        shellState: TestSortAndFilterState<TestItem, int>(),
      ),
    );
    await pumpPastSubmitMountDelay(tester);

    final scope = LdMonkeyActionScope.of<TestItem, int>(
      tester.element(find.byType(LdMonkeyActionPaletteScope<TestItem, int>)),
    );
    final registered = scope.submitController<String>('submit-me');
    expect(registered, isNotNull);

    final command = _items(controller).whereType<LdSubmitCommand<String>>().single;
    expect(command.controller, same(registered));
    expect(registered!.arg!.value, isNotNull);
    expect(registered.arg!.value!.location, LdMonkeyActionLocation.palette);
    expect(registered.arg!.value!.appContext, same(scope.appContext));

    await controller.activate(command);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(submitted, isNotNull);
    expect(submitted!.location, LdMonkeyActionLocation.palette);
    expect(submitted!.appContext.read<String>(), 'app-context');
    expect(registered.state.type, LdSubmitStateType.result);
    expect(registered.state.result, 'done');

    controller.dispose();
    expect(registered.disposed, isFalse);
  });

  testWidgets('visibility re-evaluates when selection changes', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final shellState = TestSortAndFilterState<TestItem, int>();
    final action = _bareAction(
      'Needs selection',
      visibility: {
        LdMonkeyActionVisibility<TestItem, int>(
          location: LdMonkeyActionLocation.palette,
          minSelectionCount: 1,
        ),
        LdMonkeyActionVisibility<TestItem, int>(
          location: LdMonkeyActionLocation.masterSecondary,
          minSelectionCount: 1,
        ),
      },
    );

    await tester.pumpWidget(
      wrapMonkeyMasterPage(
        repository: createTestListController(),
        shellState: shellState,
        actions: [action],
        child: LdCommandScopeHost(
          controller: controller,
          child: LdMonkeyActionPaletteScope<TestItem, int>(
            id: 'test',
            title: 'Test actions',
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_items(controller), isEmpty);

    final context = tester.element(find.byType(LdMonkeyActionPaletteScope<TestItem, int>));
    shellState.updateSelection(context, {1});
    await tester.pump();

    expect(_items(controller).map((item) => item.titleText), contains('Needs selection'));
  });

  testWidgets('visibility re-evaluates when layout mode changes', (tester) async {
    final controller = LdCommandPaletteController();
    addTearDown(controller.dispose);

    final layout = ValueNotifier<LdMonkeyEffectiveLayoutMode>(LdMonkeyEffectiveLayoutMode.master);
    addTearDown(layout.dispose);

    final action = _bareAction(
      'Side by side only',
      visibility: {
        LdMonkeyActionVisibility<TestItem, int>(
          location: LdMonkeyActionLocation.palette,
          layoutModes: {LdMonkeyEffectiveLayoutMode.sideBySide},
        ),
        LdMonkeyActionVisibility<TestItem, int>(
          location: LdMonkeyActionLocation.masterAppBar,
          layoutModes: {LdMonkeyEffectiveLayoutMode.sideBySide},
        ),
      },
    );

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Material(
            child: ValueListenableBuilder<LdMonkeyEffectiveLayoutMode>(
              valueListenable: layout,
              builder: (context, layoutMode, _) {
                return wrapMonkeyActionBuild(
                  repository: createTestListController(),
                  shellState: TestSortAndFilterState<TestItem, int>(),
                  location: LdMonkeyActionLocation.masterAppBar,
                  layoutMode: layoutMode,
                  actions: [action],
                  child: LdCommandScopeHost(
                    controller: controller,
                    child: LdMonkeyActionPaletteScope<TestItem, int>(
                      id: 'test',
                      title: 'Test actions',
                      child: const SizedBox.shrink(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_items(controller), isEmpty);

    layout.value = LdMonkeyEffectiveLayoutMode.sideBySide;
    await tester.pump();

    expect(_items(controller).map((item) => item.titleText), contains('Side by side only'));
  });
}

bool _neverVisible(LdMonkeyActionContext<TestItem, int> context) => false;
