import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:material_ui/material_ui.dart';

import 'command_palette_test_support.dart';

void main() {
  setUp(() => ldDisableAnimations = true);
  tearDown(() => ldDisableAnimations = false);

  testWidgets('opens from a configurable shortcut, autofocuses and filters', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('main', [
          cpCommand('alpha', title: 'Alpha'),
          cpCommand('beta', title: 'Beta'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        child: const Text('Page'),
      ),
    );

    await cpOpenPalette(tester);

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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('first', [
          cpCommand('alpha', title: 'Alpha'),
          cpCommand('parent', title: 'Parent', children: [
            cpCommand('child-a', title: 'Child A'),
            cpCommand('child-b', title: 'Child B'),
          ]),
        ]),
        cpGroup('second', [
          cpCommand('gamma', title: 'Gamma'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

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

    final controller = cpControllerWithScopes([
      cpScope('root', title: 'Root', searchHint: 'Search root…', groups: [
        cpGroup('root', [
          cpCommand('parent', title: 'Parent', children: [
            cpCommand('child-command', title: 'Child command'),
          ]),
        ]),
      ]),
      cpScope('child', title: 'Child', searchHint: 'Search child…', groups: [
        cpGroup('child', [cpCommand('child-only', title: 'Child only')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

    // The deepest scope drives the placeholder.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.hintText, 'Search child…');
    expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);

    // The deepest scope's command is selected first; move to the root
    // scope's parent command to enter its tier.
    expect(controller.selectedItem?.id, 'child-only');
    controller.selectIndex(1);
    await tester.pump();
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

  testWidgets('scope stack sits above the palette, fans out and dismisses scopes', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      cpScope('root', title: 'Root', groups: [
        cpGroup('root', [cpCommand('root-command', title: 'Root command')]),
      ]),
      cpScope('child', title: 'A much longer child scope', groups: [
        cpGroup('child', [cpCommand('child-command', title: 'Child command')]),
      ]),
      cpScope('grandchild', title: 'An even longer grandchild scope', groups: [
        cpGroup('grandchild', [
          cpCommand('grandchild-command', title: 'Grandchild command'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

    final stack = find.byKey(LdCommandPalette.scopeStackKey);
    expect(stack, findsOneWidget);
    expect(find.byKey(LdCommandPalette.scopeStackCollapsedKey), findsOneWidget);
    expect(find.text('An even longer grandchild scope'), findsOneWidget);

    // The deck floats above the palette surface, not inside the search bar.
    final stackRect = tester.getRect(stack);
    final panelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
    expect(stackRect.bottom, lessThanOrEqualTo(panelRect.top + 1));
    expect(
      tester.getRect(find.byKey(LdCommandPalette.scopeCardKey('grandchild'))).center.dx,
      closeTo(panelRect.center.dx, 1),
    );

    await tester.tap(stack);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final expandedPanelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
    expect(expandedPanelRect.top, greaterThan(panelRect.top));
    final expandedStackRect = tester.getRect(stack);
    expect(expandedStackRect.top, greaterThanOrEqualTo(16));
    expect(expandedStackRect.bottom, lessThanOrEqualTo(expandedPanelRect.top - 8));
    expect(find.byKey(LdCommandPalette.scopeStackExpandedKey), findsOneWidget);
    for (final (id, title) in [
      ('root', 'Root'),
      ('child', 'A much longer child scope'),
      ('grandchild', 'An even longer grandchild scope'),
    ]) {
      expect(find.text(title), findsOneWidget);
      final renderedTitle = tester
          .widgetList<RichText>(
            find.descendant(
              of: find.byKey(LdCommandPalette.scopeCardKey(id)),
              matching: find.byType(RichText),
            ),
          )
          .firstWhere((text) => text.text.toPlainText() == title);
      expect(
        renderedTitle.text.style?.decoration,
        isNot(TextDecoration.underline),
      );
    }

    final rootRect = tester.getRect(find.byKey(LdCommandPalette.scopeCardKey('root')));
    final childRect = tester.getRect(find.byKey(LdCommandPalette.scopeCardKey('child')));
    final grandchildRect = tester.getRect(find.byKey(LdCommandPalette.scopeCardKey('grandchild')));
    expect(rootRect.top, lessThan(childRect.top));
    expect(childRect.top, lessThan(grandchildRect.top));
    for (final cardRect in [rootRect, childRect, grandchildRect]) {
      expect(cardRect.center.dx, closeTo(expandedPanelRect.center.dx, 1));
    }

    // Dismissing a scope fades it out and removes everything nested below it.
    await tester.tap(find.byKey(LdCommandPalette.scopeCardDismissKey('child')));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    expect(find.text('A much longer child scope'), findsNothing);
    expect(find.text('An even longer grandchild scope'), findsNothing);
    expect(find.text('Root command'), findsOneWidget);

    // The remaining expanded card does not trap Escape.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(LdCommandPalette.panelKey), findsNothing);
  });

  testWidgets('expanded scope stacks stay visible in dock and console', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final presentation in [
      LdCommandPalettePresentation.dock,
      LdCommandPalettePresentation.console,
    ]) {
      final controller = cpControllerWithScopes([
        for (final (id, title) in [
          ('root', 'Root'),
          ('child', 'Child'),
          ('grandchild', 'Grandchild'),
        ])
          cpScope(id, title: title, groups: [
            cpGroup(id, [cpCommand('$id-command', title: '$title command')]),
          ]),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        cpHarness(controller, presentation: presentation),
      );
      await cpOpenPalette(tester);

      final collapsedPanelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
      await tester.tap(find.byKey(LdCommandPalette.scopeStackKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final panelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
      final stackRect = tester.getRect(find.byKey(LdCommandPalette.scopeStackKey));
      expect(panelRect.top, greaterThan(collapsedPanelRect.top));
      expect(stackRect.top, greaterThanOrEqualTo(16));
      expect(stackRect.bottom, lessThanOrEqualTo(panelRect.top - 8));
      for (final id in ['root', 'child', 'grandchild']) {
        final cardRect = tester.getRect(find.byKey(LdCommandPalette.scopeCardKey(id)));
        expect(cardRect.center.dx, closeTo(panelRect.center.dx, 1));
      }

      controller.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(LdCommandPalette.panelKey), findsNothing);
    }
  });

  testWidgets('scope cards fade out when dismissed', (tester) async {
    ldDisableAnimations = false;
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      cpScope('root', title: 'Root', groups: [
        cpGroup('root', [cpCommand('root-command', title: 'Root command')]),
      ]),
      cpScope('child', title: 'Child scope', groups: [
        cpGroup('child', [cpCommand('child-command', title: 'Child command')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(cpHarness(controller));
    await cpOpenPalette(tester);

    await tester.tap(find.byKey(LdCommandPalette.scopeStackKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(LdCommandPalette.scopeCardDismissKey('child')));
    await tester.pump();
    expect(
      tester.getRect(find.byKey(LdCommandPalette.scopeStackKey)).top,
      greaterThanOrEqualTo(0),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // The dismissed card is still fading out.
    expect(find.text('Child scope'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(LdCommandPalette.scopeStackKey)).top,
      greaterThanOrEqualTo(0),
    );

    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Child scope'), findsNothing);
    expect(controller.activeScopes.map((scope) => scope.id), ['root']);

    // Removing the last scope also fades in place before the deck disappears.
    await tester.tap(find.byKey(LdCommandPalette.scopeCardDismissKey('root')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Root'), findsOneWidget);
    expect(find.byKey(LdCommandPalette.scopeStackExpandedKey), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(LdCommandPalette.scopeStackKey), findsNothing);
    expect(controller.activeScopes, isEmpty);
  });

  testWidgets('collapsed stack clears scopes beyond the visible depth', (tester) async {
    ldDisableAnimations = false;
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      for (var i = 0; i < 7; i++)
        cpScope('scope-$i', title: 'Scope $i', groups: [
          cpGroup('scope-$i', [cpCommand('command-$i', title: 'Command $i')]),
        ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(cpHarness(controller));
    await cpOpenPalette(tester);
    expect(find.byKey(LdCommandPalette.scopeStackCollapsedKey), findsOneWidget);

    controller.dismissScope('scope-0');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(controller.activeScopes, isEmpty);
    expect(find.byKey(LdCommandPalette.scopeStackKey), findsNothing);
  });

  testWidgets('close button and scrim dismiss without a selection', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [cpCommand('alpha', title: 'Alpha')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );

    await cpOpenPalette(tester);
    expect(find.byType(TextField), findsOneWidget);

    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Close'), findsAtLeastNWidgets(1));
    semantics.dispose();

    await tester.tap(find.byKey(LdCommandPalette.closeButtonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(LdCommandPalette.scopeStackKey), findsNothing);
    expect(controller.isOpen, isFalse);

    await cpOpenPalette(tester);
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
    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [
          cpCommand('disabled', title: 'Disabled', disabled: true),
          cpCommand('beta', title: 'Beta'),
          cpCommand('gamma', title: 'Gamma'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        onResult: (value) => selection = value,
      ),
    );
    await cpOpenPalette(tester);

    // The initial selection skips the disabled first row.
    expect(controller.selectedItem?.id, 'beta');

    final disabledRow = find.byKey(
      const ValueKey<String>('LdCommandPalette.row.disabled'),
    );
    expect(disabledRow, findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('LdCommandPalette.disabledSemantics.disabled')),
      findsOneWidget,
    );
    final listItem = tester.widget<LdListItem>(
      find.descendant(of: disabledRow, matching: find.byType(LdListItem)),
    );
    expect(listItem.disabled, isTrue);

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

  testWidgets('disabled rows expose disabled semantics', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [
          cpCommand('disabled', title: 'Disabled', disabled: true),
          cpCommand('enabled', title: 'Enabled'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

    final semantics = tester.ensureSemantics();

    final disabledSemantics = find.byKey(
      const ValueKey<String>('LdCommandPalette.disabledSemantics.disabled'),
    );
    expect(disabledSemantics, findsOneWidget);

    final disabledNode = tester.getSemantics(disabledSemantics);
    expect(disabledNode.flagsCollection.isEnabled, Tristate.isFalse);

    expect(
      find.byKey(
        const ValueKey<String>('LdCommandPalette.disabledSemantics.enabled'),
      ),
      findsNothing,
    );

    semantics.dispose();
  });

  testWidgets('spotlight and dock share behavior and differ only in geometry', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> verifyPresentation(
      LdCommandPalettePresentation presentation,
    ) async {
      final controller = cpControllerWithScopes([
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand('alpha', title: 'Alpha'),
            cpCommand('beta', title: 'Beta'),
          ]),
        ]),
      ]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        cpHarness(
          controller,
          presentation: presentation,
          shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
        ),
      );
      await cpOpenPalette(tester);

      final rect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
      if (presentation == LdCommandPalettePresentation.dock) {
        expect(rect.width, 420);
        expect(rect.right, 1000 - 24);
        // The dock leaves room above its panel for the scope card stack.
        expect(rect.top, 112);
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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [cpCommand('root-command', title: 'Root command')]),
      ]),
      cpScope('child', groups: [
        cpGroup('child', [cpCommand('child-command', title: 'Child command')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        mode: LdScopeMode.replace,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [cpCommand('alpha', title: 'Alpha')]),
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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [
          for (var i = 0; i < 40; i++) cpCommand('command-$i', title: 'Command $i'),
        ]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [cpCommand('alpha', title: 'Alpha')]),
      ]),
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      cpHarness(
        controller,
        presentation: LdCommandPalettePresentation.dock,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

    expect(find.byKey(LdCommandPalette.scrimKey), findsNothing);
    final panelRect = tester.getRect(find.byKey(LdCommandPalette.panelKey));
    expect(panelRect.width, 390);
    expect(panelRect.height, closeTo(844 * 0.8, 1));

    // The scope deck rides above the sheet as well.
    final stackRect = tester.getRect(find.byKey(LdCommandPalette.scopeStackKey));
    expect(stackRect.bottom, lessThanOrEqualTo(panelRect.top + 1));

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

    final controller = cpControllerWithScopes([
      cpScope('root', groups: [
        cpGroup('root', [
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
      cpHarness(
        controller,
        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, control: true),
      ),
    );
    await cpOpenPalette(tester);

    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.text('A descriptive subtitle'), findsOneWidget);
    expect(find.byType(LdShortcutIndicator), findsOneWidget);
  });
}
