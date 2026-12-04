import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:material_ui/material_ui.dart';

LdCommand _command(
  String id, {
  String? title,
  String? subtitle,
  List<LdCommandItem> children = const [],
  bool disabled = false,
  Set<ShortcutActivator> shortcuts = const {},
}) {
  return LdCommand(
    id: id,
    title: Text(title ?? id),
    subtitle: subtitle == null ? null : Text(subtitle),
    children: children,
    disabled: disabled,
    shortcuts: shortcuts,
  );
}

LdCommandGroup _group(
  String id,
  String title,
  List<LdCommandItem> items,
) {
  return LdCommandGroup(id: id, title: title, items: items);
}

LdCommandPaletteController _controllerWithGroups(
  List<LdCommandGroup> groups, {
  String scopeId = 'root',
}) {
  final controller = LdCommandPaletteController();
  controller.registerScope(
    LdCommandScope(id: scopeId, title: scopeId, groups: groups),
    depth: 1,
  );
  return controller;
}

Widget _harness(
  LdCommandPaletteController controller, {
  LdCommandPalettePresentation presentation = LdCommandPalettePresentation.console,
  ValueChanged<LdCommandSelection?>? onResult,
}) {
  return ldFrame(
    size: LdThemeSize.m,
    child: LdCommandPalette(
      controller: controller,
      shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      presentation: presentation,
      onResult: onResult,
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

Future<void> _pumpAfterKey(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _closeWithEscape(
  WidgetTester tester,
  LdCommandPaletteController controller,
) async {
  for (var i = 0; i < 3 && controller.isOpen; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Finder _row(String id) => find.byKey(ValueKey<String>('LdCommandPalette.row.$id'));

Finder _detailText(String text) => find.descendant(
      of: find.byKey(LdCommandPalette.consoleDetailKey),
      matching: find.text(text),
    );

Future<void> _openDirectConsole(
  WidgetTester tester,
  LdCommandPaletteController controller, {
  double sheetBreakpoint = 400,
}) async {
  await tester.pumpWidget(
    ldFrame(
      child: Builder(
        builder: (context) => LdButton(
          onPressed: () {
            controller.open(context: context);
            LdModalRoute<LdCommandSelection?>(
              context: context,
              modalTypeMode: LdModalTypeMode.palette,
              sheetBreakpoint: sheetBreakpoint,
              barrierLabel: 'Close palette',
              pageBuilder: (_) => LdCommandPaletteShell(
                controller: controller,
                presentation: LdCommandPalettePresentation.console,
              ),
            ).show(context, useRootNavigator: true);
          },
          child: const Text('Open console'),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Open console'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  group('controller group filter', () {
    test('narrows visible groups and resets on query changes', () {
      final controller = _controllerWithGroups([
        _group('alpha', 'Alpha', [_command('a1')]),
        _group('beta', 'Beta', [_command('b1')]),
      ]);
      addTearDown(controller.dispose);

      controller.setGroupFilter('beta');
      expect(controller.groupFilterId, 'beta');
      expect(controller.visibleGroups.map((group) => group.id), ['beta']);
      expect(controller.visibleItems.map((item) => item.id), ['b1']);

      controller.setQuery('a');
      expect(controller.groupFilterId, isNull);
      expect(controller.visibleGroups.map((group) => group.id), ['alpha']);
    });

    test('falls back to all groups when the filtered group disappears', () {
      final controller = _controllerWithGroups([
        _group('alpha', 'Alpha', [_command('a1')]),
        _group('beta', 'Beta', [_command('b1')]),
      ]);
      addTearDown(controller.dispose);

      controller.setGroupFilter('beta');
      controller.setQuery('a1');
      expect(controller.groupFilterId, isNull);

      controller.setGroupFilter('beta');
      expect(controller.groupFilterId, 'beta');
      // The query only matches alpha, so the stale filter falls back to the
      // query's groups instead of showing an empty list.
      expect(controller.visibleGroups.map((group) => group.id), ['alpha']);

      controller.setQuery('');
      expect(controller.groupFilterId, isNull);
      expect(controller.visibleGroups.map((group) => group.id), ['alpha', 'beta']);
    });

    test('tier children ignore the group filter', () {
      final controller = _controllerWithGroups([
        _group('alpha', 'Alpha', [
          _command('parent', children: [_command('child')]),
        ]),
        _group('beta', 'Beta', [_command('b1')]),
      ]);
      addTearDown(controller.dispose);

      final parent = controller.composedGroups.first.items.first;
      controller.setGroupFilter('beta');
      controller.activate(parent);
      expect(controller.currentTier?.id, 'parent');
      expect(controller.visibleItems.map((item) => item.id), ['child']);

      controller.popTier();
      expect(controller.groupFilterId, 'beta');
      expect(controller.visibleItems.map((item) => item.id), ['b1']);
    });
  });

  testWidgets('rail filters the command list and All actions restores separators', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      _group('alpha', 'Alpha', [
        _command('a1', title: 'Alpha one'),
        _command('a2', title: 'Alpha two'),
      ]),
      _group('beta', 'Beta', [_command('b1', title: 'Beta one')]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);

    expect(find.byKey(LdCommandPalette.consoleRailKey), findsOneWidget);
    expect(find.byKey(LdCommandPalette.consoleTabsKey), findsNothing);
    expect(find.text('All actions'), findsOneWidget);
    expect(_row('a1'), findsOneWidget);
    expect(_row('b1'), findsOneWidget);
    expect(find.text('ALPHA'), findsOneWidget);
    expect(find.text('BETA'), findsOneWidget);

    await tester.tap(find.byKey(LdCommandPalette.consoleGroupKey('beta')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.groupFilterId, 'beta');
    expect(_row('b1'), findsOneWidget);
    expect(_row('a1'), findsNothing);
    expect(find.text('BETA'), findsNothing);

    await tester.tap(find.byKey(LdCommandPalette.consoleGroupKey('__all__')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.groupFilterId, isNull);
    expect(_row('a1'), findsOneWidget);
    expect(_row('b1'), findsOneWidget);
    expect(find.text('ALPHA'), findsOneWidget);
    expect(find.text('BETA'), findsOneWidget);
  });

  testWidgets('Tab moves groups, arrows navigate, Esc focuses the rail and Enter returns', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      _group('alpha', 'Alpha', [
        _command('a1', title: 'Alpha one'),
        _command('a2', title: 'Alpha two'),
      ]),
      _group('beta', 'Beta', [
        _command('b1', title: 'Beta one'),
        _command('b2', title: 'Beta two'),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);

    expect(controller.groupFilterId, isNull);
    expect(controller.selectedItem?.id, 'a1');

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, 'alpha');
    expect(controller.selectedItem?.id, 'a1');

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, 'beta');
    expect(controller.selectedItem?.id, 'b1');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, 'alpha');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, isNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _pumpAfterKey(tester);
    expect(controller.selectedItem?.id, 'a2');

    // First Esc hands keyboard navigation to the rail.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsOneWidget);

    // Arrows move the rail filter while the list keeps its selection in sync.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, 'alpha');
    expect(controller.selectedItem?.id, 'a1');

    // Enter returns to the list without activating a command.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsNothing);
    expect(controller.isOpen, isTrue);
    expect(controller.groupFilterId, 'alpha');
    expect(controller.selectedItem?.id, 'a1');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _pumpAfterKey(tester);
    expect(controller.selectedItem?.id, 'a2');

    // Esc focuses the rail again, then closes from the rail.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsNothing);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('tier Esc backs out before focusing the rail', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      _group('alpha', 'Alpha', [
        _command('parent', title: 'Parent', children: [
          _command('child', title: 'Child'),
        ]),
      ]),
      _group('beta', 'Beta', [_command('b1', title: 'Beta one')]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _pumpAfterKey(tester);
    expect(controller.currentTier?.id, 'parent');
    expect(_row('child'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    expect(controller.canPopTier, isFalse);
    expect(controller.isOpen, isTrue);
    expect(find.text('List'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.isOpen, isFalse);
  });

  testWidgets('phone console uses a scrollable tab strip with the same shortcuts', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      for (var i = 0; i < 8; i++)
        _group('group-$i', 'Group $i', [
          _command('command-$i', title: 'Command $i'),
        ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);

    expect(find.byKey(LdCommandPalette.consoleTabsKey), findsOneWidget);
    expect(find.byKey(LdCommandPalette.consoleRailKey), findsNothing);
    expect(find.byKey(LdCommandPalette.scrimKey), findsNothing);
    expect(
      tester.getSize(find.byKey(LdCommandPalette.panelKey)).height,
      closeTo(844 * 0.82, 1),
    );

    final tabScroll = tester.widget<SingleChildScrollView>(
      find.descendant(
        of: find.byKey(LdCommandPalette.consoleTabsKey),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(tabScroll.scrollDirection, Axis.horizontal);

    final betaTab = find.byKey(LdCommandPalette.consoleGroupKey('group-1'));
    await tester.ensureVisible(betaTab);
    await tester.pump();
    await tester.tap(betaTab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.groupFilterId, 'group-1');
    expect(_row('command-1'), findsOneWidget);
    expect(_row('command-0'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _pumpAfterKey(tester);
    expect(controller.groupFilterId, 'group-2');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _pumpAfterKey(tester);
    expect(find.text('List'), findsNothing);
    expect(controller.selectedItem?.id, 'command-2');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAfterKey(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.isOpen, isFalse);
  });

  testWidgets('console tabs work in the wide palette canvas', (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      _group('alpha', 'Alpha', [_command('a1', title: 'Alpha one')]),
      _group('beta', 'Beta', [_command('b1', title: 'Beta one')]),
    ]);
    addTearDown(controller.dispose);

    await _openDirectConsole(tester, controller);

    expect(find.byKey(LdCommandPalette.scrimKey), findsOneWidget);
    expect(find.byKey(LdCommandPalette.consoleTabsKey), findsOneWidget);
    expect(find.byKey(LdCommandPalette.consoleRailKey), findsNothing);

    await tester.tap(find.byKey(LdCommandPalette.consoleGroupKey('beta')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.groupFilterId, 'beta');
    expect(_row('b1'), findsOneWidget);
    expect(_row('a1'), findsNothing);
  });

  testWidgets('console detail strip follows the selected command', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithGroups([
      _group('alpha', 'Alpha', [
        _command('a1', title: 'Alpha one', subtitle: 'First command'),
        _command('a2', title: 'Alpha two', subtitle: 'Second command'),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_harness(controller));
    await _openPalette(tester);

    expect(_detailText('Alpha one'), findsOneWidget);
    expect(_detailText('First command'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _pumpAfterKey(tester);

    expect(_detailText('Alpha two'), findsOneWidget);
    expect(_detailText('Second command'), findsOneWidget);
  });

  testWidgets('submit rendering matches across all presentations', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final presentation in LdCommandPalettePresentation.values) {
      final completer = Completer<int>();
      final controller = LdCommandPaletteController();
      controller.registerScope(
        LdCommandScope(
          id: 'root',
          title: 'Root',
          groups: [
            LdCommandGroup(
              id: 'root',
              title: 'Root',
              items: [
                LdSubmitCommand<int>(
                  id: 'submit',
                  title: const Text('Submit'),
                  subtitle: const Text('Ready'),
                  resultDisposition: LdCommandDisposition.stayOpen,
                  resultBuilder: (context, result, submitController) {
                    return Text('Result: $result');
                  },
                  config: LdSubmitConfig<int, LdCommandInvocation>(
                    action: (_) => completer.future,
                    withHaptics: false,
                    loadingText: 'Working…',
                  ),
                ),
              ],
            ),
          ],
        ),
        depth: 1,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_harness(controller, presentation: presentation));
      await _openPalette(tester);

      await tester.tap(
        find.descendant(of: _row('submit'), matching: find.text('Submit')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        find.descendant(of: _row('submit'), matching: find.byType(LdLoader)),
        findsOneWidget,
      );
      expect(find.text('Working…'), findsOneWidget);

      completer.complete(7);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.text('Result: 7'), findsOneWidget);
      expect(controller.isOpen, isTrue);

      await _closeWithEscape(tester, controller);
      expect(controller.isOpen, isFalse);
    }
  });

  testWidgets('console shares filtering and keyboard selection with other presentations', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final presentation in LdCommandPalettePresentation.values) {
      LdCommandSelection? selection;
      final controller = _controllerWithGroups([
        _group('alpha', 'Alpha', [_command('alpha', title: 'Alpha')]),
        _group('beta', 'Beta', [_command('beta', title: 'Beta')]),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _harness(
          controller,
          presentation: presentation,
          onResult: (value) => selection = value,
        ),
      );
      await _openPalette(tester);

      expect(controller.selectedItem?.id, 'alpha');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _pumpAfterKey(tester);
      expect(controller.selectedItem?.id, 'beta');

      await tester.enterText(find.byType(TextField), 'alp');
      await tester.pump();
      expect(_row('alpha'), findsOneWidget);
      expect(_row('beta'), findsNothing);
      expect(controller.selectedItem?.id, 'alpha');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(selection?.command.id, 'alpha');
      expect(controller.isOpen, isFalse);
    }
  });
}
