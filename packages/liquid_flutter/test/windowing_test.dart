import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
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
  }) {
    dialogCalls++;
    lastDialogSize = size;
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
}
