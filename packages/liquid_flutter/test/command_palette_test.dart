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
  List<String> keywords = const [],
  List<LdCommandItem> children = const [],
  bool disabled = false,
  LdColor? color,
  Set<ShortcutActivator> shortcuts = const {},
  FutureOr<LdCommandDisposition> Function(LdCommandInvocation invocation)? invoke,
}) {
  return LdCommand(
    id: id,
    title: Text(title ?? id),
    subtitle: subtitle == null ? null : Text(subtitle),
    keywords: keywords,
    children: children,
    disabled: disabled,
    color: color,
    shortcuts: shortcuts,
    invoke: invoke,
  );
}

LdCommandGroup _group(String id, List<LdCommandItem> items, {String? title}) {
  return LdCommandGroup(id: id, title: title ?? id, items: items);
}

LdCommandScope _scope(
  String id, {
  String? title,
  String? searchHint,
  LdScopeMode mode = LdScopeMode.inherit,
  List<LdCommandGroup> groups = const [],
}) {
  return LdCommandScope(
    id: id,
    title: title ?? id,
    searchHint: searchHint,
    mode: mode,
    groups: groups,
  );
}

LdCommandPaletteController _controllerWithScopes(
  List<LdCommandScope> scopes,
) {
  final controller = LdCommandPaletteController();
  for (var i = 0; i < scopes.length; i++) {
    controller.registerScope(scopes[i], depth: i + 1);
  }
  return controller;
}

Widget _harness(
  LdCommandPaletteController controller, {
  ShortcutActivator? shortcut,
  Set<ShortcutActivator>? shortcuts,
  LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
  LdScopeMode? mode,
  ValueChanged<LdCommandSelection?>? onResult,
  Widget child = const SizedBox.shrink(),
}) {
  return ldFrame(
    size: LdThemeSize.m,
    child: LdCommandPalette(
      controller: controller,
      shortcut: shortcut,
      shortcuts: shortcuts,
      presentation: presentation,
      mode: mode,
      onResult: onResult,
      child: LdScaffold(body: Center(child: child)),
    ),
  );
}

Future<void> _openWithShortcut(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  testWidgets('opens from a configurable shortcut, autofocuses and filters', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('main', [
          _command('alpha', title: 'Alpha'),
          _command('beta', title: 'Beta'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        child: const Text('Page'),
      ),
    );

    await _openWithShortcut(tester);

    expect(find.byType(TextField), findsOneWidget);
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField), 'alp');
    await tester.pump();

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrow keys, group jumps, tiers and escape are keyboard driven', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('first', [
          _command('alpha', title: 'Alpha'),
          _command('parent', title: 'Parent', children: [
            _command('child-a', title: 'Child A'),
            _command('child-b', title: 'Child B'),
          ]),
        ]),
        _group('second', [
          _command('gamma', title: 'Gamma'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    expect(controller.selectedItem?.id, 'alpha');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(controller.selectedItem?.id, 'parent');

    // Tab jumps to the first row of the next group.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(controller.selectedItem?.id, 'gamma');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(controller.selectedItem?.id, 'alpha');

    // Enter opens the tier instead of invoking the command.
    controller.selectIndex(1);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(controller.currentTier?.id, 'parent');
    expect(controller.query, isEmpty);
    expect(find.text('Parent'), findsWidgets);
    expect(find.text('Child A'), findsOneWidget);

    // Esc backs out of the tier first.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(controller.canPopTier, isFalse);
    expect(find.text('Child A'), findsNothing);

    // At the root Esc closes the palette.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsNothing);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('backspace on an empty query pops tiers then scopes', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', title: 'Root', searchHint: 'Search root…', groups: [
        _group('root', [
          _command('parent', title: 'Parent', children: [
            _command('child-command', title: 'Child command'),
          ]),
        ]),
      ]),
      _scope('child', title: 'Child', searchHint: 'Search child…', groups: [
        _group('child', [_command('child-only', title: 'Child only')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    // The deepest scope drives the placeholder.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.hintText, 'Search child…');
    expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);

    // Enter the tier first.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(controller.currentTier?.id, 'parent');

    // Backspace leaves the tier before touching scopes.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.canPopTier, isFalse);
    expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);

    // Then it pops the deepest scope.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    final rootField = tester.widget<TextField>(find.byType(TextField));
    expect(rootField.decoration?.hintText, 'Search root…');

    // The root scope can be popped as well.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.activeScopes, isEmpty);
  });

  testWidgets('scope chips are capped, fade, scroll and dismiss deeper scopes', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', title: 'Root', groups: [
        _group('root', [_command('root-command', title: 'Root command')]),
      ]),
      _scope('child', title: 'A much longer child scope', groups: [
        _group('child', [_command('child-command', title: 'Child command')]),
      ]),
      _scope('grandchild', title: 'An even longer grandchild scope', groups: [
        _group('grandchild', [
          _command('grandchild-command', title: 'Grandchild command'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    expect(find.byKey(LdCommandPalette.scopeChipsKey), findsOneWidget);
    final horizontal = tester.widget<LdHorizontalScroll>(
      find.descendant(
        of: find.byKey(LdCommandPalette.scopeChipsKey),
        matching: find.byType(LdHorizontalScroll),
      ),
    );
    expect(horizontal.layout, LdHorizontalScrollLayout.scroll);
    expect(horizontal.hint, LdHorizontalScrollHint.edgeFade);
    expect(horizontal.reverse, isTrue);

    final panelWidth = tester.getSize(find.byKey(LdCommandPalette.panelKey)).width;
    final chipsWidth = tester.getSize(find.byKey(LdCommandPalette.scopeChipsKey)).width;
    expect(chipsWidth, lessThanOrEqualTo(panelWidth * 0.3 + 1));

    // Dismissing the middle scope removes it and the deeper scope.
    final childChip = find.ancestor(
      of: find.text('A much longer child scope'),
      matching: find.byType(LdTag),
    );
    expect(childChip, findsOneWidget);
    await tester.ensureVisible(childChip);
    await tester.pump();
    await tester.tap(
      find.descendant(of: childChip, matching: find.byIcon(Icons.clear)),
    );
    await tester.pump();

    expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    expect(find.text('A much longer child scope'), findsNothing);
    expect(find.text('An even longer grandchild scope'), findsNothing);
    expect(find.text('Root command'), findsOneWidget);
  });

  testWidgets('close button and scrim dismiss without a selection', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [_command('alpha', title: 'Alpha')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );

    await _openWithShortcut(tester);
    expect(find.byType(TextField), findsOneWidget);

    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Close'), findsAtLeastNWidgets(1));
    semantics.dispose();

    await tester.tap(find.byKey(LdCommandPalette.closeButtonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsNothing);
    expect(controller.isOpen, isFalse);

    await _openWithShortcut(tester);
    expect(find.byType(TextField), findsOneWidget);

    await tester.tapAt(const Offset(10, 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsNothing);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('disabled rows are dimmed, ignore pointers and are skipped', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    LdCommandSelection? selection;
    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [
          _command('disabled', title: 'Disabled', disabled: true),
          _command('beta', title: 'Beta'),
          _command('gamma', title: 'Gamma'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        onResult: (value) => selection = value,
      ),
    );
    await _openWithShortcut(tester);

    // The initial selection skips the disabled first row.
    expect(controller.selectedItem?.id, 'beta');

    final disabledRow = find.byKey(
      const ValueKey<String>('LdCommandPalette.row.disabled'),
    );
    expect(disabledRow, findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.descendant(of: disabledRow, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, lessThan(1));

    await tester.tap(find.text('Disabled'), warnIfMissed: false);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(selection, isNull);

    // Arrow navigation wraps from the last enabled row to the first enabled
    // row, skipping the disabled one.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(controller.selectedItem?.id, 'gamma');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(controller.selectedItem?.id, 'beta');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(selection?.command.id, 'beta');
  });

  testWidgets('spotlight and dock share behavior and differ only in geometry', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> verifyPresentation(
      LdCommandPalettePresentation presentation,
    ) async {
      final controller = _controllerWithScopes([
        _scope('root', groups: [
          _group('root', [
            _command('alpha', title: 'Alpha'),
            _command('beta', title: 'Beta'),
          ]),
        ]),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _harness(
          controller,
          presentation: presentation,
          shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        ),
      );
      await _openWithShortcut(tester);

      final rect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
      if (presentation == LdCommandPalettePresentation.dock) {
        expect(rect.width, 420);
        expect(rect.right, 1000 - 24);
        expect(rect.top, 24);
        expect(rect.bottom, 800 - 24);
      } else {
        expect(rect.width, 620);
        expect(rect.top, closeTo(800 * 0.13, 1));
        expect(rect.left, closeTo((1000 - 620) / 2, 1));
        expect(rect.height, lessThanOrEqualTo(800 * 0.68 + 1));
      }

      // Same renderer and filtering in both geometries.
      await tester.enterText(find.byType(TextField), 'bet');
      await tester.pump();
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      expect(find.byKey(LdCommandPalette.footerCountKey), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    await verifyPresentation(LdCommandPalettePresentation.spotlight);
    await verifyPresentation(LdCommandPalettePresentation.dock);
  });

  testWidgets('mode overrides composition for an isolated opening', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [_command('root-command', title: 'Root command')]),
      ]),
      _scope('child', groups: [
        _group('child', [_command('child-command', title: 'Child command')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        mode: LdScopeMode.replace,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    expect(find.text('Root command'), findsNothing);
    expect(find.text('Child command'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // The override was scoped to that opening.
    controller.open();
    expect(controller.composedGroups.map((group) => group.id), ['root', 'child']);
  });

  testWidgets('show presents on the root navigator and returns a selection', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [_command('alpha', title: 'Alpha')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    Future<LdCommandSelection?>? result;
    await tester.pumpWidget(
      ldFrame(
        child: Builder(
          builder: (context) => LdButton(
            onPressed: () {
              result = LdCommandPalette.show(
                context,
                controller,
                LdCommandPalettePresentation.dock,
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final panelContext = tester.element(find.byKey(LdCommandPalette.panelKey));
    final route = ModalRoute.of(panelContext)!;
    expect(route, isA<LdModalRoute<LdCommandSelection?>>());
    expect((route as LdModalRoute).modalTypeMode, LdModalTypeMode.palette);
    expect(
      route.navigator,
      same(Navigator.of(panelContext, rootNavigator: true)),
    );

    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final selection = await result;
    expect(selection?.command.id, 'alpha');
    expect(selection?.scopeIds, ['root']);
    expect(selection?.value, 'alpha');
  });

  testWidgets('keyboard selection scrolls the selected row into view', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [
          for (var i = 0; i < 40; i++) _command('command-$i', title: 'Command $i'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 100));

    expect(controller.selectedItem?.id, 'command-20');
    final row = find.byKey(
      const ValueKey<String>('LdCommandPalette.row.command-20'),
    );
    final viewport = find
        .descendant(
          of: find.byKey(LdCommandPalette.panelKey),
          matching: find.byType(SingleChildScrollView),
        )
        .last;
    final rowRect = tester.getRect(row);
    final viewportRect = tester.getRect(viewport);
    expect(rowRect.top, greaterThanOrEqualTo(viewportRect.top - 1));
    expect(rowRect.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));
  });

  testWidgets('palette falls back to the modal sheet on narrow screens', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [_command('alpha', title: 'Alpha')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        presentation: LdCommandPalettePresentation.dock,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    expect(find.byKey(LdCommandPalette.scrimKey), findsNothing);
    final size = tester.getSize(find.byKey(LdCommandPalette.panelKey));
    expect(size.width, 390);
    expect(size.height, closeTo(844 * 0.8, 1));

    // The sheet still hosts the same interactive panel.
    await tester.enterText(find.byType(TextField), 'alp');
    await tester.pump();
    expect(find.text('Alpha'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(LdCommandPalette.panelKey), findsNothing);
  });

  testWidgets('rows render leading, subtitle and shortcut indicators', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithScopes([
      _scope('root', groups: [
        _group('root', [
          LdCommand(
            id: 'rich',
            leading: const Icon(Icons.star),
            title: const Text('Rich command'),
            subtitle: const Text('A descriptive subtitle'),
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.keyD, meta: true),
            },
          ),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _harness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await _openWithShortcut(tester);

    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.text('A descriptive subtitle'), findsOneWidget);
    expect(find.byType(LdShortcutIndicator), findsOneWidget);
  });
}
