import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:material_ui/material_ui.dart';

LdSubmitCommand<int> _submitCommand({
  String id = 'submit',
  String title = 'Submit',
  String? subtitle,
  Set<ShortcutActivator> shortcuts = const {},
  required Future<int> Function(LdCommandInvocation? invocation) action,
  String? loadingText,
  bool allowCancel = false,
  VoidCallback? onCanceled,
  LdRetryConfig? retryConfig,
  bool allowResubmit = true,
  LdCommandDisposition resultDisposition = LdCommandDisposition.dismiss,
  LdSubmitResultBuilder<int, LdCommandInvocation>? resultBuilder,
}) {
  return LdSubmitCommand<int>(
    id: id,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    shortcuts: shortcuts,
    resultDisposition: resultDisposition,
    resultBuilder: resultBuilder,
    config: LdSubmitConfig<int, LdCommandInvocation>(
      action: action,
      withHaptics: false,
      loadingText: loadingText,
      allowCancel: allowCancel,
      onCanceled: onCanceled,
      retryConfig: retryConfig,
      allowResubmit: allowResubmit,
    ),
  );
}

LdCommandScope _scopeWith(List<LdCommandItem> items) {
  return LdCommandScope(
    id: 'root',
    title: 'Root',
    groups: [
      LdCommandGroup(id: 'root', title: 'Root', items: items),
    ],
  );
}

LdCommandPaletteController _controllerWith(List<LdCommandItem> items) {
  final controller = LdCommandPaletteController();
  controller.registerScope(_scopeWith(items), depth: 1);
  return controller;
}

Widget _harness(
  LdCommandPaletteController controller, {
  LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
}) {
  return ldFrame(
    size: LdThemeSize.m,
    child: LdCommandPalette(
      controller: controller,
      shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      presentation: presentation,
      child: const LdScaffold(body: Center(child: Text('Page'))),
    ),
  );
}

Future<void> _openPalette(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _activateSelected(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

Finder _row(String id) => find.byKey(ValueKey<String>('LdCommandPalette.row.$id'));

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  testWidgets(
    'loading replaces the shortcut, shows loading text, blocks activation and cancels',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final completer = Completer<int>();
      var runs = 0;
      var cancelCalls = 0;
      final controller = _controllerWith([
        _submitCommand(
          title: 'Slow command',
          subtitle: 'Original subtitle',
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.keyD, meta: true),
          },
          action: (_) {
            runs++;
            return completer.future;
          },
          loadingText: 'Working…',
          allowCancel: true,
          onCanceled: () => cancelCalls++,
        ),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_harness(controller));
      await _openPalette(tester);

      expect(find.byType(LdShortcutIndicator), findsOneWidget);
      expect(find.text('Original subtitle'), findsOneWidget);

      await tester.tap(find.text('Slow command'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(runs, 1);
      expect(
        find.descendant(of: _row('submit'), matching: find.byType(LdLoader)),
        findsOneWidget,
      );
      expect(find.text('Working…'), findsOneWidget);
      expect(find.text('Original subtitle'), findsNothing);
      expect(
        find.descendant(
          of: _row('submit'),
          matching: find.byType(LdShortcutIndicator),
        ),
        findsNothing,
      );
      expect(find.text('Cancel'), findsOneWidget);

      // The loading row and keyboard activation must not start a second run.
      await tester.tap(find.text('Slow command'));
      await _activateSelected(tester);
      expect(runs, 1);

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      final submit = controller.submitControllerForId('submit')!;
      expect(cancelCalls, 1);
      expect(submit.state.type, LdSubmitStateType.idle);
      expect(find.byType(LdLoader), findsNothing);
      expect(find.text('Working…'), findsNothing);
      expect(find.text('Original subtitle'), findsOneWidget);
      expect(find.byType(LdShortcutIndicator), findsOneWidget);
      expect(controller.isOpen, isTrue);

      completer.complete(1);
      await tester.pump();
    },
  );

  testWidgets('failure renders a horizontal exception view and retry dismisses', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final first = Completer<int>();
    final second = Completer<int>();
    var attempts = 0;
    final controller = _controllerWith([
      _submitCommand(
        action: (_) {
          attempts++;
          return attempts == 1 ? first.future : second.future;
        },
        retryConfig: const LdRetryConfig(maxAttempts: 2),
      ),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        presentation: LdCommandPalettePresentation.dock,
      ),
    );
    await _openPalette(tester);
    await tester.tap(find.text('Submit'));
    await tester.pump();

    first.completeError(LdLocalizedException(message: 'Boom'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.isOpen, isTrue);
    final exceptionView = tester.widget<LdExceptionView>(find.byType(LdExceptionView));
    expect(exceptionView.direction, Axis.horizontal);
    expect(find.text('Boom'), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(attempts, 2);
    expect(
      find.descendant(of: _row('submit'), matching: find.byType(LdLoader)),
      findsOneWidget,
    );
    expect(find.byType(LdExceptionView), findsNothing);

    second.complete(5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(TextField), findsNothing);
    expect(controller.isOpen, isFalse);
    expect(controller.selection?.command.id, 'submit');
    expect(controller.selection?.value, 5);
    expect(controller.submitResultEpoch('submit'), 1);
  });

  testWidgets('automatic retry countdown is rendered and can be cancelled', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final first = Completer<int>();
    final controller = _controllerWith([
      _submitCommand(
        action: (_) => first.future,
        retryConfig: LdRetryConfig(
          maxAttempts: 2,
          enableAutomaticRetries: true,
          baseDelay: const Duration(seconds: 2),
        ),
      ),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);
    await tester.tap(find.text('Submit'));
    await tester.pump();

    first.completeError(LdLocalizedException(message: 'Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.textContaining('Retry in 2s'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Retry in 1s'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.textContaining('Retry in'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
  });

  testWidgets('stayOpen result builder renders in spotlight and dock and supports resubmit', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> verifyPresentation(
      LdCommandPalettePresentation presentation,
    ) async {
      final first = Completer<int>();
      final second = Completer<int>();
      var runs = 0;
      var resultBuilds = 0;
      final controller = _controllerWith([
        _submitCommand(
          action: (_) {
            runs++;
            return runs == 1 ? first.future : second.future;
          },
          loadingText: 'Running…',
          resultDisposition: LdCommandDisposition.stayOpen,
          resultBuilder: (context, result, submitController) {
            resultBuilds++;
            return Text('Result: $result');
          },
        ),
        const LdCommand(id: 'next', title: Text('Next')),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_harness(controller, presentation: presentation));
      await _openPalette(tester);
      await tester.tap(find.text('Submit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        find.descendant(of: _row('submit'), matching: find.byType(LdLoader)),
        findsOneWidget,
      );
      expect(find.text('Running…'), findsOneWidget);

      first.complete(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(controller.isOpen, isTrue);
      expect(find.text('Result: 1'), findsOneWidget);
      expect(find.byType(LdLoader), findsNothing);
      expect(controller.selectedItem?.id, 'submit');
      expect(resultBuilds, 1);

      // Unrelated controller notifications must not rebuild the result edge.
      final submit = controller.submitControllerForId('submit')!;
      submit.disabled = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(resultBuilds, 1);
      expect(find.text('Result: 1'), findsOneWidget);
      submit.disabled = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(resultBuilds, 1);

      // Selection still moves away from a row with an inline result.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(controller.selectedItem?.id, 'next');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(controller.selectedItem?.id, 'submit');

      await tester.tap(find.text('Submit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(runs, 2);
      expect(find.text('Result: 1'), findsNothing);
      expect(
        find.descendant(of: _row('submit'), matching: find.byType(LdLoader)),
        findsOneWidget,
      );

      second.complete(2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.text('Result: 2'), findsOneWidget);
      expect(controller.submitResultEpoch('submit'), 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(TextField), findsNothing);
    }

    await verifyPresentation(LdCommandPalettePresentation.spotlight);
    await verifyPresentation(LdCommandPalettePresentation.dock);
  });

  testWidgets('stayOpen without a result builder returns to idle and blocks resubmit', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final completer = Completer<int>();
    var runs = 0;
    final controller = _controllerWith([
      _submitCommand(
        subtitle: 'Ready',
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyR, control: true),
        },
        action: (_) {
          runs++;
          return completer.future;
        },
        resultDisposition: LdCommandDisposition.stayOpen,
        allowResubmit: false,
      ),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);
    await tester.tap(find.text('Submit'));
    await tester.pump();

    completer.complete(9);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.isOpen, isTrue);
    expect(find.byType(LdLoader), findsNothing);
    expect(find.byType(LdExceptionView), findsNothing);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.byType(LdShortcutIndicator), findsOneWidget);

    await tester.tap(find.text('Submit'));
    await _activateSelected(tester);
    expect(runs, 1);
    expect(controller.submitResultEpoch('submit'), 1);
  });

  testWidgets('error state survives completing and navigating in another tier', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final completer = Completer<int>();
    final controller = _controllerWith([
      _submitCommand(action: (_) => completer.future),
      const LdCommand(
        id: 'parent',
        title: Text('Parent'),
        children: [
          LdCommand(id: 'child', title: Text('Child')),
        ],
      ),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);
    await tester.tap(find.text('Submit'));
    await tester.pump();
    await tester.tap(find.text('Parent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.currentTier?.id, 'parent');
    expect(find.byType(LdExceptionView), findsNothing);

    completer.completeError(LdLocalizedException(message: 'Still broken'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.isOpen, isTrue);
    expect(controller.currentTier?.id, 'parent');
    expect(find.byType(LdExceptionView), findsNothing);

    controller.popTier();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byType(LdExceptionView), findsOneWidget);
    expect(find.text('Still broken'), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
  });
}
