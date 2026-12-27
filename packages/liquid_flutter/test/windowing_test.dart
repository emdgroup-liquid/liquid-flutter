// ignore_for_file: implementation_imports, invalid_use_of_internal_member, invalid_use_of_protected_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/src/widgets/_window.dart' as fw;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/windowing_dialog_positioner.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:provider/single_child_widget.dart';

class _FakeWindowHandle implements LdWindowHandle {
  final Completer<void> _closed = Completer<void>();
  bool _isClosed = false;

  Rect? lastAnchor;

  @override
  bool get isClosed => _isClosed;

  @override
  Future<void> get closed => _closed.future;

  @override
  void updateAnchor(Rect anchorRect) {
    lastAnchor = anchorRect;
  }

  @override
  void close() {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    _closed.complete();
  }
}

class _FakeWindowingAdapter implements LdWindowingAdapter {
  bool available = true;
  int popupCalls = 0;
  int tooltipCalls = 0;
  int dialogCalls = 0;
  Size? lastDialogSize;
  bool? lastBarrierDismissible;
  _FakeWindowHandle? lastHandle;
  WidgetBuilder? lastPopupBuilder;
  WidgetBuilder? lastTooltipBuilder;

  @override
  bool isAvailable(BuildContext context) => available;

  @override
  LdWindowHandle? showPopup({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  }) {
    popupCalls++;
    lastPopupBuilder = builder;
    return lastHandle = _FakeWindowHandle();
  }

  @override
  LdWindowHandle? showTooltip({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  }) {
    tooltipCalls++;
    lastTooltipBuilder = builder;
    return lastHandle = _FakeWindowHandle();
  }

  @override
  Route<T>? createDialogRoute<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required Size size,
    String? title,
    RouteSettings? settings,
    List<SingleChildWidget> providers = const [],
    Color? barrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
  }) {
    dialogCalls++;
    lastDialogSize = size;
    lastBarrierDismissible = barrierDismissible;
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    );
  }
}

Widget _frame({
  required Widget child,
  required LdWindowingAdapter adapter,
}) {
  return LdWindowingScope(
    adapter: adapter,
    child: ldFrame(child: child),
  );
}

Widget _nativeApp(Widget home) {
  return LdWindowingScope(
    child: LdThemeProvider(
      child: MaterialApp(
        localizationsDelegates: liquidLocalizationsDelegates,
        home: home,
      ),
    ),
  );
}

Widget _nativeHost({required Widget child, bool center = true}) {
  return LdWindowRoot(
    title: 'Test',
    size: const Size(800, 600),
    child: _nativeApp(
      Scaffold(body: center ? Center(child: child) : child),
    ),
  );
}

Future<void> _disposeNativeHost(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

bool _isWindowActive(fw.BaseWindowController controller) {
  return switch (controller) {
    final fw.WindowController controller => controller.isActivated,
    final fw.DialogWindowController controller => controller.isActivated,
    final fw.SatelliteWindowController controller => controller.isActivated,
    _ => false,
  };
}

Size _renderViewSizeOf(BuildContext context) {
  final int viewId = View.of(context).viewId;
  for (final RenderView renderView in RendererBinding.instance.renderViews) {
    if (renderView.flutterView.viewId == viewId) {
      return renderView.size;
    }
  }
  throw StateError('No render view found for view $viewId');
}

class _PopScopeDialog extends StatefulWidget {
  @override
  State<_PopScopeDialog> createState() => _PopScopeDialogState();
}

class _PopScopeDialogState extends State<_PopScopeDialog> {
  bool _allowPop = false;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      child: SizedBox(
        width: 240,
        height: 180,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              key: const Key('dialogMaybePop'),
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Close'),
            ),
            ElevatedButton(
              key: const Key('allowPop'),
              onPressed: () => setState(() => _allowPop = true),
              child: const Text('Allow'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NativePageHost extends StatefulWidget {
  const _NativePageHost({super.key});

  @override
  State<_NativePageHost> createState() => _NativePageHostState();
}

class _NativePageHostState extends State<_NativePageHost> {
  bool _open = false;
  int removedPages = 0;

  bool get isOpen => _open;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      pages: <Page<void>>[
        MaterialPage<void>(
          key: const ValueKey<String>('home'),
          child: Builder(
            builder: (context) {
              return Center(
                child: ElevatedButton(
                  key: const Key('openPage'),
                  onPressed: () => setState(() => _open = true),
                  child: const Text('Open page'),
                ),
              );
            },
          ),
        ),
        if (_open)
          LdModalPage<void>(
            key: const ValueKey<String>('dialogPage'),
            builder: (context) {
              return LdModalRoute<void>(
                context: context,
                modalTypeMode: LdModalTypeMode.dialog,
                dialogSize: LdSize.s,
                pageBuilder: (context) => const SizedBox(
                  key: Key('pageDialogContent'),
                  width: 240,
                  height: 180,
                ),
              );
            },
          ),
      ],
      onDidRemovePage: (Page<Object?> page) {
        if (page.key == const ValueKey<String>('dialogPage')) {
          removedPages++;
          setState(() => _open = false);
        }
      },
    );
  }
}

void main() {
  testWidgets('LdTooltip falls back to Material Tooltip without windowing', (tester) async {
    await tester.pumpWidget(
      ldFrame(
        child: const LdTooltip(
          message: 'Help',
          child: Text('Hover me'),
        ),
      ),
    );

    expect(find.byType(Tooltip), findsOneWidget);
  });

  testWidgets('LdTooltip uses a native tooltip window when available', (tester) async {
    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: const Center(
          child: LdTooltip(
            message: 'Help',
            waitDuration: Duration.zero,
            child: SizedBox(width: 80, height: 32, child: Text('Hover me')),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final center = tester.getCenter(find.text('Hover me'));
    await gesture.addPointer(location: center);
    await tester.pump();
    await gesture.moveTo(center + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 1));

    expect(adapter.tooltipCalls, 1);
    expect(adapter.lastHandle?.isClosed, isFalse);

    await gesture.removePointer();
    await tester.pump();
    expect(adapter.lastHandle?.isClosed, isTrue);
  });

  testWidgets('native tooltip content uses the Material tooltip line height', (tester) async {
    final adapter = _FakeWindowingAdapter();
    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);
    const waitDuration = Duration.zero;

    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: ValueListenableBuilder<int>(
          valueListenable: refresh,
          builder: (context, _, __) {
            return Stack(
              children: [
                Center(
                  child: const LdTooltip(
                    message: 'Help',
                    waitDuration: waitDuration,
                    child: SizedBox(width: 80, height: 32, child: Text('Hover me')),
                  ),
                ),
                if (adapter.lastTooltipBuilder != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Builder(builder: adapter.lastTooltipBuilder!),
                  ),
              ],
            );
          },
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final center = tester.getCenter(find.text('Hover me'));
    await gesture.addPointer(location: center);
    await tester.pump();
    await gesture.moveTo(center + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(adapter.lastTooltipBuilder, isNotNull);

    refresh.value++;
    await tester.pump();

    final content = tester.widget<Text>(find.text('Help'));
    expect(content.style?.height, isNull);
    expect(content.style?.fontSize, LdTheme().paragraphSize(LdSize.s));

    await gesture.removePointer();
    await tester.pump();
  });

  testWidgets('LdTooltip can opt out of native windows', (tester) async {
    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: const LdTooltip(
          windowMode: LdWindowMode.disabled,
          message: 'Help',
          child: Text('Hover me'),
        ),
      ),
    );

    expect(find.byType(Tooltip), findsOneWidget);
  });

  testWidgets('LdContextMenu opens a native popup when available', (tester) async {
    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Center(
          child: LdContextMenu(
            builder: (context, isShuttle, open, isOpen, child) {
              return GestureDetector(
                onTap: open,
                child: const Text('Open menu'),
              );
            },
            menuBuilder: (context) => const Text('Menu item'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();

    expect(adapter.popupCalls, 1);
    expect(adapter.lastHandle?.isClosed, isFalse);

    adapter.lastHandle!.close();
    await tester.pumpAndSettle();
    expect(adapter.lastHandle?.isClosed, isTrue);
  });

  testWidgets('LdContextMenu opens a native popup from an LdListItem trigger', (tester) async {
    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Center(
          child: LdContextMenu(
            menuBuilder: (context) => const Text('Menu item'),
            child: const LdListItem(
              title: Text('Right click me'),
            ),
            builder: (context, isShuttle, open, isOpen, child) => child!,
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Right click me')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(adapter.popupCalls, 1);
    expect(adapter.lastHandle?.isClosed, isFalse);

    adapter.lastHandle!.close();
    await tester.pumpAndSettle();
  });

  testWidgets('native context menu content provides an Overlay for menu widgets', (tester) async {
    final adapter = _FakeWindowingAdapter();
    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);

    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: ValueListenableBuilder<int>(
          valueListenable: refresh,
          builder: (context, _, __) {
            return Stack(
              children: [
                Center(
                  child: LdContextMenu(
                    builder: (context, isShuttle, open, isOpen, child) {
                      return GestureDetector(
                        onTap: open,
                        child: const Text('Open menu'),
                      );
                    },
                    menuBuilder: (context) => const LdListItem(
                      title: Text('Menu item'),
                    ),
                  ),
                ),
                if (adapter.lastPopupBuilder != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    width: 300,
                    height: 400,
                    // Hide the app's overlay, like a native popup window.
                    child: LookupBoundary(
                      child: Builder(builder: adapter.lastPopupBuilder!),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();
    expect(adapter.lastPopupBuilder, isNotNull);

    refresh.value++;
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Menu item'), findsOneWidget);

    adapter.lastHandle!.close();
    await tester.pumpAndSettle();
  });

  testWidgets('LdContextMenu opts out of native windows', (tester) async {
    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Center(
          child: LdContextMenu(
            windowMode: LdWindowMode.disabled,
            builder: (context, isShuttle, open, isOpen, child) {
              return GestureDetector(
                onTap: open,
                child: const Text('Open menu'),
              );
            },
            menuBuilder: (context) => const Text('Menu item'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();

    expect(adapter.popupCalls, 0);
    expect(find.text('Menu item'), findsOneWidget);
  });

  testWidgets('LdModalRoute creates a native dialog route when available', (tester) async {
    final adapter = _FakeWindowingAdapter();
    late BuildContext hostContext;
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Builder(
          builder: (context) {
            hostContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final route = LdModalRoute<void>(
      context: hostContext,
      modalTypeMode: LdModalTypeMode.dialog,
      pageBuilder: (context) => const Text('Dialog'),
    );

    final nativeRoute = route.createNativeWindowRoute<void>(hostContext);

    expect(nativeRoute, isNotNull);
    expect(adapter.dialogCalls, 1);
  });

  testWidgets('LdModalRoute keeps the overlay route when windowing is disabled', (tester) async {
    final adapter = _FakeWindowingAdapter();
    late BuildContext hostContext;
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Builder(
          builder: (context) {
            hostContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final route = LdModalRoute<void>(
      context: hostContext,
      modalTypeMode: LdModalTypeMode.dialog,
      windowMode: LdWindowMode.disabled,
      pageBuilder: (context) => const Text('Dialog'),
    );

    expect(route.createNativeWindowRoute<void>(hostContext), isNull);
    expect(adapter.dialogCalls, 0);
  });

  testWidgets('choose and picker fields create native dialog windows', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = <(String, Widget, Finder)>[
      (
        'LdChoose',
        LdChoose.fromSelectItems<String>(
          label: 'Pie',
          placeholder: const Text('Choose a pie'),
          items: const [
            LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
          ],
          onChanged: (_) {},
        ),
        find.byKey(const Key('ldChoose_trigger')),
      ),
      (
        'LdDatePicker',
        LdDatePicker(onChanged: (_) {}),
        find.byKey(const Key('date_picker_button')),
      ),
      (
        'LdTimePicker',
        LdTimePicker(onChanged: (_) {}),
        find.byKey(const Key('time_picker_button')),
      ),
      (
        'LdDurationPicker',
        LdDurationPicker(onChanged: (_) {}),
        find.byKey(const Key('duration_picker_button')),
      ),
      (
        'LdRecurrencePicker',
        LdRecurrencePicker(
          config: const LdRecurrenceConfig(showPreview: false),
          onChanged: (_) {},
        ),
        find.byKey(const Key('recurrence_picker_button')),
      ),
      (
        'LdRecurrenceMultiPicker',
        LdRecurrenceMultiPicker(
          config: const LdRecurrenceConfig(showPreview: false),
          onChanged: (_) {},
        ),
        find.byKey(const Key('recurrence_multi_picker_button')),
      ),
    ];

    for (final (name, field, trigger) in cases) {
      final adapter = _FakeWindowingAdapter();
      await tester.pumpWidget(
        _frame(
          adapter: adapter,
          child: Center(child: field),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(trigger);
      await tester.pumpAndSettle();

      expect(
        adapter.dialogCalls,
        1,
        reason: '$name should open a native dialog',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('recurrence multi picker opens nested rule editor in a native dialog', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _FakeWindowingAdapter();
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Center(
          child: LdRecurrenceMultiPicker(
            config: const LdRecurrenceConfig(showPreview: false),
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('recurrence_multi_picker_button')));
    await tester.pumpAndSettle();
    expect(adapter.dialogCalls, 1);

    await tester.tap(find.byKey(const Key('recurrence_multi_add')));
    await tester.pumpAndSettle();
    expect(adapter.dialogCalls, 2);
  });

  testWidgets('LdModalRoute uses a native dialog on narrow windows when auto', (tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _FakeWindowingAdapter();
    late BuildContext hostContext;
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Builder(
          builder: (context) {
            hostContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final route = LdModalRoute<void>(
      context: hostContext,
      modalTypeMode: LdModalTypeMode.auto,
      sheetBreakpoint: 900,
      pageBuilder: (context) => const Text('Dialog'),
    );

    expect(route.createNativeWindowRoute<void>(hostContext), isNotNull);
    expect(adapter.dialogCalls, 1);
    // Native dialogs are external windows and keep their configured size
    // instead of being clamped to the parent window.
    expect(adapter.lastDialogSize, const Size(500, 500));
  });

  testWidgets('LdModalRoute keeps an explicit sheet on the overlay', (tester) async {
    final adapter = _FakeWindowingAdapter();
    late BuildContext hostContext;
    await tester.pumpWidget(
      _frame(
        adapter: adapter,
        child: Builder(
          builder: (context) {
            hostContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final route = LdModalRoute<void>(
      context: hostContext,
      modalTypeMode: LdModalTypeMode.sheet,
      pageBuilder: (context) => const Text('Sheet'),
    );

    expect(route.createNativeWindowRoute<void>(hostContext), isNull);
    expect(adapter.dialogCalls, 0);
  });

  final bool skipNativeWindows = !LdWindowing.isCompiledIn;

  test('native dialog positioner centers over the parent when display rect is empty', () {
    const parent = Rect.fromLTRB(100, 65, 1380, 965);
    const positioner = LdDialogWindowPositioner();

    final target = positioner.placeWindow(
      childSize: const Size(500, 500),
      anchorRect: parent,
      parentRect: parent,
      displayRect: const Rect.fromLTRB(0, 1117, 0, 1117),
    );

    expect(target, const Rect.fromLTWH(490, 265, 500, 500));
  });

  testWidgets('native dialogs size to content and clamp to the configured size', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final (name, requested, expected) in <(String, Size, Size)>[
      ('small', const Size(240, 180), const Size(240, 180)),
      ('oversized', const Size(900, 900), const Size(300, 400)),
    ]) {
      late BuildContext hostContext;
      late NavigatorState navigator;
      await tester.pumpWidget(
        _nativeHost(
          child: Builder(
            builder: (context) {
              hostContext = context;
              navigator = Navigator.of(context);
              return ElevatedButton(
                key: Key('open-$name'),
                onPressed: () {
                  final route = LdModalRoute<void>(
                    context: hostContext,
                    modalTypeMode: LdModalTypeMode.dialog,
                    dialogSize: LdSize.s,
                    pageBuilder: (context) => SizedBox(
                      key: Key('content-$name'),
                      width: requested.width,
                      height: requested.height,
                    ),
                  );
                  final nativeRoute = route.createNativeWindowRoute<void>(hostContext);
                  expect(nativeRoute, isNotNull);
                  navigator.push<void>(nativeRoute!);
                },
                child: const Text('Open'),
              );
            },
          ),
        ),
        wrapWithView: false,
      );
      await tester.pumpAndSettle();
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);

      await tester.tap(find.byKey(Key('open-$name')));
      await tester.pumpAndSettle();
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

      final content = find.byKey(Key('content-$name'));
      final contentContext = tester.element(content);
      expect(tester.getSize(content), expected, reason: '$name dialog content');
      expect(_renderViewSizeOf(contentContext), expected, reason: '$name dialog view');
      expect(
        find.ancestor(of: content, matching: find.byType(UnconstrainedBox)),
        findsOneWidget,
        reason: '$name dialog navigator should shrink-wrap',
      );
      expect(
        fw.WindowScope.maybeOf(contentContext),
        isA<fw.SatelliteWindowController>(),
        reason: '$name dialog should stay modeless over the parent barrier',
      );

      navigator.pop();
      await tester.pumpAndSettle();
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
      expect(content, findsNothing);
      await _disposeNativeHost(tester);
    }
  }, skip: skipNativeWindows);

  testWidgets('native dialog completes its result and restores parent focus', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late BuildContext hostContext;
    late NavigatorState navigator;
    late fw.BaseWindowController parentController;
    Route<String>? nativeRoute;

    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) {
            hostContext = context;
            navigator = Navigator.of(context);
            parentController = fw.WindowScope.of(context);
            return ElevatedButton(
              key: const Key('open'),
              onPressed: () {
                final route = LdModalRoute<String>(
                  context: hostContext,
                  modalTypeMode: LdModalTypeMode.dialog,
                  dialogSize: LdSize.s,
                  barrierLabel: 'Close dialog',
                  pageBuilder: (context) => const SizedBox(
                    key: Key('content'),
                    width: 240,
                    height: 180,
                    child: Text('Dialog'),
                  ),
                );
                nativeRoute = route.createNativeWindowRoute<String>(hostContext);
                expect(nativeRoute, isNotNull);
                navigator.push<String>(nativeRoute!);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);

    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.byKey(const Key('content')), findsOneWidget);
    expect(_isWindowActive(parentController), isFalse);

    final barrierFinder = find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null);
    final barrier = tester.widget<ModalBarrier>(barrierFinder);
    expect(barrier.dismissible, isTrue);
    expect(barrier.semanticsLabel, 'Close dialog');
    expect(barrier.color, isNotNull);
    expect(tester.getSize(barrierFinder), _renderViewSizeOf(hostContext));

    navigator.pop<String>('popped');
    await tester.pumpAndSettle();
    expect(await nativeRoute!.popped, 'popped');
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);
    expect(find.byKey(const Key('content')), findsNothing);
    expect(barrierFinder, findsNothing);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('destroying a native dialog window completes its route and restores focus', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late BuildContext hostContext;
    late NavigatorState navigator;
    late fw.BaseWindowController parentController;
    Route<String>? nativeRoute;

    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) {
            hostContext = context;
            navigator = Navigator.of(context);
            parentController = fw.WindowScope.of(context);
            return ElevatedButton(
              key: const Key('open'),
              onPressed: () {
                final route = LdModalRoute<String>(
                  context: hostContext,
                  modalTypeMode: LdModalTypeMode.dialog,
                  dialogSize: LdSize.s,
                  pageBuilder: (context) => const SizedBox(
                    key: Key('content'),
                    width: 240,
                    height: 180,
                  ),
                );
                nativeRoute = route.createNativeWindowRoute<String>(hostContext);
                expect(nativeRoute, isNotNull);
                navigator.push<String>(nativeRoute!);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    var completed = false;
    Object? result = 'unset';
    unawaited(
      nativeRoute!.popped.then((Object? value) {
        completed = true;
        result = value;
      }),
    );
    final contentContext = tester.element(find.byKey(const Key('content')));
    fw.WindowScope.of(contentContext).destroy();
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(result, isNull);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);
    expect(find.byKey(const Key('content')), findsNothing);
    expect(find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null), findsNothing);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('destroying the parent window closes its native dialog', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late BuildContext hostContext;
    late NavigatorState navigator;
    late fw.BaseWindowController parentController;
    Route<String>? nativeRoute;

    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) {
            hostContext = context;
            navigator = Navigator.of(context);
            parentController = fw.WindowScope.of(context);
            return ElevatedButton(
              key: const Key('open'),
              onPressed: () {
                final route = LdModalRoute<String>(
                  context: hostContext,
                  modalTypeMode: LdModalTypeMode.dialog,
                  dialogSize: LdSize.s,
                  barrierLabel: 'Close dialog',
                  pageBuilder: (context) => const SizedBox(
                    key: Key('content'),
                    width: 240,
                    height: 180,
                  ),
                );
                nativeRoute = route.createNativeWindowRoute<String>(hostContext);
                expect(nativeRoute, isNotNull);
                navigator.push<String>(nativeRoute!);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.byKey(const Key('content')), findsOneWidget);

    parentController.destroy();
    await tester.pumpAndSettle();

    expect(await nativeRoute!.popped, isNull);
    expect(find.byKey(const Key('content'), skipOffstage: false), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 1);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('native dialog barrier blocks parent input and respects dismissibility', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final dismissible in <bool>[false, true]) {
      var parentTaps = 0;
      late BuildContext hostContext;
      late NavigatorState navigator;
      Route<String>? nativeRoute;

      await tester.pumpWidget(
        _nativeHost(
          child: Builder(
            builder: (context) {
              hostContext = context;
              navigator = Navigator.of(context);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    key: const Key('parentAction'),
                    onPressed: () => parentTaps++,
                    child: const Text('Parent'),
                  ),
                  ElevatedButton(
                    key: const Key('open'),
                    onPressed: () {
                      final route = LdModalRoute<String>(
                        context: hostContext,
                        modalTypeMode: LdModalTypeMode.dialog,
                        dialogSize: LdSize.s,
                        barrierDismissible: dismissible,
                        barrierLabel: 'Close dialog',
                        pageBuilder: (context) => const SizedBox(
                          key: Key('content'),
                          width: 240,
                          height: 180,
                        ),
                      );
                      nativeRoute = route.createNativeWindowRoute<String>(hostContext);
                      expect(nativeRoute, isNotNull);
                      navigator.push<String>(nativeRoute!);
                    },
                    child: const Text('Open'),
                  ),
                ],
              );
            },
          ),
        ),
        wrapWithView: false,
      );
      await tester.pumpAndSettle();

      final parentButtonCenter = tester.getCenter(find.byKey(const Key('parentAction')));
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('content')), findsOneWidget);
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

      final barrierFinder = find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null);
      final barrier = tester.widget<ModalBarrier>(barrierFinder);
      expect(barrier.dismissible, dismissible);
      expect(barrier.semanticsLabel, 'Close dialog');

      await tester.tapAt(parentButtonCenter, view: View.of(hostContext));
      await tester.pumpAndSettle();
      expect(parentTaps, 0);

      if (dismissible) {
        expect(find.byKey(const Key('content')), findsNothing);
        expect(await nativeRoute!.popped, isNull);
        expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
        expect(barrierFinder, findsNothing);
        await tester.tap(find.byKey(const Key('parentAction')));
        await tester.pump();
        expect(parentTaps, 1);
      } else {
        expect(find.byKey(const Key('content')), findsOneWidget);
        expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
        expect(barrierFinder, findsOneWidget);
        navigator.pop<String>('done');
        await tester.pumpAndSettle();
        expect(await nativeRoute!.popped, 'done');
        expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
        expect(barrierFinder, findsNothing);
      }
      await _disposeNativeHost(tester);
    }
  }, skip: skipNativeWindows);

  testWidgets('native dialogs close on escape when barrier dismissible', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final dismissible in <bool>[false, true]) {
      late BuildContext hostContext;
      late NavigatorState navigator;
      await tester.pumpWidget(
        _nativeHost(
          child: Builder(
            builder: (context) {
              hostContext = context;
              navigator = Navigator.of(context);
              return ElevatedButton(
                key: const Key('open'),
                onPressed: () {
                  final route = LdModalRoute<void>(
                    context: hostContext,
                    modalTypeMode: LdModalTypeMode.dialog,
                    dialogSize: LdSize.s,
                    barrierDismissible: dismissible,
                    pageBuilder: (context) => const SizedBox(
                      key: Key('content'),
                      width: 240,
                      height: 180,
                    ),
                  );
                  final nativeRoute = route.createNativeWindowRoute<void>(hostContext);
                  expect(nativeRoute, isNotNull);
                  navigator.push<void>(nativeRoute!);
                },
                child: const Text('Open'),
              );
            },
          ),
        ),
        wrapWithView: false,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      if (dismissible) {
        expect(find.byKey(const Key('content')), findsNothing);
        expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
      } else {
        expect(find.byKey(const Key('content')), findsOneWidget);
        navigator.pop();
        await tester.pumpAndSettle();
      }
      await _disposeNativeHost(tester);
    }
  }, skip: skipNativeWindows);

  testWidgets('LdChoose dismiss and Done controls work in a native dialog', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Set<String>? changed;
    await tester.pumpWidget(
      _nativeHost(
        child: LdChoose.fromSelectItems<String>(
          label: 'Pie',
          mode: LdChooseMode.modal,
          value: const {'a'},
          items: const [
            LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
            LdSelectItem(value: 'b', child: Text('Banana bread'), searchString: 'Banana bread'),
          ],
          onChanged: (value) => changed = value,
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    final hostContext = tester.element(find.byKey(const Key('ldChoose_trigger')));
    final parentController = fw.WindowScope.of(hostContext);

    Future<void> openPicker() async {
      await tester.tap(find.byKey(const Key('ldChoose_trigger')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    }

    await openPicker();
    final dismiss = find.byKey(const Key('ldChoose_dismiss'));
    expect(dismiss, findsOneWidget);
    final dialogSize = _renderViewSizeOf(tester.element(dismiss));
    expect(dialogSize.width, lessThanOrEqualTo(500));
    expect(dialogSize.height, lessThanOrEqualTo(500));
    expect(dialogSize.width, greaterThan(0));
    expect(dialogSize.height, greaterThan(0));

    await tester.tap(dismiss);
    await tester.pumpAndSettle();
    expect(changed, isNull);
    expect(find.byKey(const Key('ldChoose_dismiss'), skipOffstage: false), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);

    await openPicker();
    await tester.tap(find.text('Banana bread', skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ldChoose_done'), skipOffstage: false));
    await tester.pumpAndSettle();
    expect(changed, {'b'});
    expect(find.byKey(const Key('ldChoose_done'), skipOffstage: false), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('LdChoose without a dismissible selection keeps its native dialog open', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Set<String>? changed;
    await tester.pumpWidget(
      _nativeHost(
        child: LdChoose.fromSelectItems<String>(
          label: 'Pie',
          mode: LdChooseMode.modal,
          items: const [
            LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
          ],
          onChanged: (value) => changed = value,
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    final appContext = tester.element(find.byKey(const Key('ldChoose_trigger')));
    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.byKey(const Key('ldChoose_dismiss'), skipOffstage: false), findsNothing);
    expect(find.byKey(const Key('ldChoose_done'), skipOffstage: false), findsOneWidget);

    final barrierFinder = find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null);
    expect(tester.widget<ModalBarrier>(barrierFinder).dismissible, isFalse);
    await tester.tapAt(const Offset(10, 10), view: View.of(appContext));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ldChoose_done'), skipOffstage: false), findsOneWidget);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    await tester.tap(find.text('Apple pie', skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ldChoose_done'), skipOffstage: false));
    await tester.pumpAndSettle();
    expect(changed, {'a'});
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('native dialog content can veto maybePop with PopScope', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late BuildContext hostContext;
    late NavigatorState navigator;
    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) {
            hostContext = context;
            navigator = Navigator.of(context);
            return ElevatedButton(
              key: const Key('open'),
              onPressed: () {
                final route = LdModalRoute<void>(
                  context: hostContext,
                  modalTypeMode: LdModalTypeMode.dialog,
                  dialogSize: LdSize.s,
                  pageBuilder: (context) => _PopScopeDialog(),
                );
                final nativeRoute = route.createNativeWindowRoute<void>(hostContext);
                expect(nativeRoute, isNotNull);
                navigator.push<void>(nativeRoute!);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    await tester.tap(find.byKey(const Key('dialogMaybePop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialogMaybePop')), findsOneWidget);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    await tester.tap(find.byKey(const Key('allowPop')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dialogMaybePop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialogMaybePop')), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('native dialogs can be opened from another native dialog', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) => ElevatedButton(
            key: const Key('openOuter'),
            onPressed: () {
              LdModalRoute<void>(
                context: context,
                modalTypeMode: LdModalTypeMode.dialog,
                dialogSize: LdSize.s,
                pageBuilder: (context) => SizedBox(
                  width: 240,
                  height: 180,
                  child: Column(
                    children: [
                      const Text('Outer dialog'),
                      Builder(
                        builder: (context) => TextButton(
                          key: const Key('openInner'),
                          onPressed: () {
                            LdModalRoute<String>(
                              context: context,
                              modalTypeMode: LdModalTypeMode.dialog,
                              dialogSize: LdSize.s,
                              barrierLabel: 'Close inner dialog',
                              pageBuilder: (context) => const SizedBox(
                                key: Key('innerContent'),
                                width: 200,
                                height: 150,
                                child: Text('Inner dialog'),
                              ),
                            ).show(context);
                          },
                          child: const Text('Open inner'),
                        ),
                      ),
                    ],
                  ),
                ),
              ).show(context);
            },
            child: const Text('Open outer'),
          ),
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openOuter')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.text('Outer dialog'), findsOneWidget);

    await tester.tap(find.byKey(const Key('openInner'), skipOffstage: false));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 4);
    expect(find.byKey(const Key('innerContent'), skipOffstage: false), findsOneWidget);

    final innerContext = tester.element(find.byKey(const Key('innerContent'), skipOffstage: false));
    Navigator.of(innerContext).pop('inner');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('innerContent'), skipOffstage: false), findsNothing);
    expect(find.text('Outer dialog'), findsOneWidget);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    final appContext = tester.element(find.byKey(const Key('openOuter')));
    await tester.tapAt(const Offset(10, 10), view: View.of(appContext));
    await tester.pumpAndSettle();
    expect(find.text('Outer dialog'), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('native picker dialogs shrink-wrap to their content', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final cases = <(String, Widget, Key, Key)>[
      (
        'duration',
        LdDurationPicker(onChanged: (_) {}),
        const Key('duration_picker_button'),
        const Key('duration_picker_sheet'),
      ),
      (
        'time',
        LdTimePicker(onChanged: (_) {}),
        const Key('time_picker_button'),
        const Key('time_picker_sheet'),
      ),
    ];

    for (final (name, field, trigger, sheetKey) in cases) {
      await tester.pumpWidget(_nativeHost(child: field), wrapWithView: false);
      await tester.pumpAndSettle();
      final hostContext = tester.element(find.byKey(trigger));
      await tester.tap(find.byKey(trigger));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 3, reason: name);
      final sheet = find.byKey(sheetKey);
      expect(sheet, findsOneWidget, reason: name);
      final viewSize = _renderViewSizeOf(tester.element(sheet));
      expect(viewSize.width, lessThanOrEqualTo(500), reason: name);
      expect(viewSize.height, lessThan(500), reason: '$name should shrink-wrap');
      expect(viewSize.height, greaterThan(100), reason: name);

      final appView = View.of(hostContext);
      await tester.tapAt(const Offset(10, 10), view: appView);
      await tester.pumpAndSettle();
      expect(find.byKey(sheetKey), findsNothing, reason: name);
      expect(WidgetsBinding.instance.platformDispatcher.views.length, 2, reason: name);
      await _disposeNativeHost(tester);
    }
  }, skip: skipNativeWindows);

  testWidgets('Linux keeps a fixed-size modal dialog without shrink-wrap', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late BuildContext hostContext;
    late NavigatorState navigator;
    late fw.BaseWindowController parentController;
    await tester.pumpWidget(
      _nativeHost(
        child: Builder(
          builder: (context) {
            hostContext = context;
            navigator = Navigator.of(context);
            parentController = fw.WindowScope.of(context);
            return ElevatedButton(
              key: const Key('open'),
              onPressed: () {
                final route = LdModalRoute<void>(
                  context: hostContext,
                  modalTypeMode: LdModalTypeMode.dialog,
                  dialogSize: LdSize.s,
                  pageBuilder: (context) => const SizedBox(
                    key: Key('content'),
                    width: 240,
                    height: 180,
                  ),
                );
                final nativeRoute = route.createNativeWindowRoute<void>(hostContext);
                expect(nativeRoute, isNotNull);
                navigator.push<void>(nativeRoute!);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.byKey(const Key('content')), findsOneWidget);
    final contentContext = tester.element(find.byKey(const Key('content')));
    expect(fw.WindowScope.maybeOf(contentContext), isA<fw.DialogWindowController>());
    expect(
      find.ancestor(
        of: find.byKey(const Key('content')),
        matching: find.byType(UnconstrainedBox),
      ),
      findsNothing,
    );

    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('content')), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('page-based native dialog dismisses through the parent barrier', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final hostKey = GlobalKey<_NativePageHostState>();
    await tester.pumpWidget(
      _nativeHost(child: _NativePageHost(key: hostKey)),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);

    await tester.tap(find.byKey(const Key('openPage')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.byKey(const Key('pageDialogContent')), findsOneWidget);

    final appContext = tester.element(find.byKey(const Key('openPage')));
    final parentController = fw.WindowScope.of(appContext);
    await tester.tapAt(const Offset(10, 10), view: View.of(appContext));
    await tester.pumpAndSettle();
    expect(hostKey.currentState!.removedPages, 1);
    expect(hostKey.currentState!.isOpen, isFalse);
    expect(find.byKey(const Key('pageDialogContent')), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(_isWindowActive(parentController), isTrue);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);

  testWidgets('destroying a background page-based native dialog removes its page', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final hostKey = GlobalKey<_NativePageHostState>();
    await tester.pumpWidget(
      _nativeHost(child: _NativePageHost(key: hostKey)),
      wrapWithView: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openPage')));
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);

    final appContext = tester.element(find.byKey(const Key('openPage')));
    final navigator = Navigator.of(appContext);
    final contentContext = tester.element(find.byKey(const Key('pageDialogContent')));
    final dialogController = fw.WindowScope.of(contentContext);
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (context) => const Scaffold(body: Center(child: Text('Above'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 3);
    expect(find.text('Above'), findsOneWidget);

    dialogController.destroy();
    await tester.pumpAndSettle();
    expect(hostKey.currentState!.removedPages, 1);
    expect(hostKey.currentState!.isOpen, isFalse);
    expect(find.byKey(const Key('pageDialogContent'), skipOffstage: false), findsNothing);
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);

    hostKey.currentState!.setState(() {});
    await tester.pumpAndSettle();
    expect(WidgetsBinding.instance.platformDispatcher.views.length, 2);
    expect(find.byKey(const Key('pageDialogContent'), skipOffstage: false), findsNothing);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('Above'), findsNothing);
    await _disposeNativeHost(tester);
  }, skip: skipNativeWindows);
}
