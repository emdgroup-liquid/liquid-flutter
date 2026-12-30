import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'command_palette_test_support.dart';

void main() {
  group('scope composition', () {
    test('appends inherited scopes in depth order regardless of registration order', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      final child = cpScope('child', groups: [
        cpGroup('child-group', [cpCommand('child-command')]),
      ]);
      final root = cpScope('root', groups: [
        cpGroup('root-group', [cpCommand('root-command')]),
      ]);

      // Register the deeper scope first to prove depth, not insertion order,
      // drives composition.
      controller.registerScope(child, depth: 2);
      controller.registerScope(root, depth: 1);

      expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);
      expect(
        controller.composedGroups.map((group) => group.id),
        ['root-group', 'child-group'],
      );
      expect(cpVisibleIds(controller), ['child-command', 'root-command']);
    });

    test('displays the deepest scope first and selects its first command', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root-a', [cpCommand('root-a-command')]),
          cpGroup('root-b', [cpCommand('root-b-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child-a', [cpCommand('child-a-command')]),
          cpGroup('child-b', [cpCommand('child-b-command')]),
        ]),
        depth: 2,
      );

      controller.open();

      // Composition stays root-to-leaf with within-scope group order.
      expect(
        controller.composedGroups.map((group) => group.id),
        ['root-a', 'root-b', 'child-a', 'child-b'],
      );
      // Display leads with the deepest scope, preserving its group order.
      expect(
        controller.visibleGroups.map((group) => group.id),
        ['child-a', 'child-b', 'root-a', 'root-b'],
      );
      expect(
        cpVisibleIds(controller),
        ['child-a-command', 'child-b-command', 'root-a-command', 'root-b-command'],
      );
      expect(controller.selectedItem?.id, 'child-a-command');
    });

    test('replace clears everything accumulated so far', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('replacement', mode: LdScopeMode.replace, groups: [
          cpGroup('replacement', [cpCommand('replacement-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        cpScope('leaf', groups: [
          cpGroup('leaf', [cpCommand('leaf-command')]),
        ]),
        depth: 3,
      );

      expect(
        controller.composedGroups.map((group) => group.id),
        ['replacement', 'leaf'],
      );
      expect(cpVisibleIds(controller), ['leaf-command', 'replacement-command']);
    });

    test('dedupes commands by id with the deeper scope winning', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand('shared', title: 'Root version'),
            cpCommand('root-only'),
          ]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child', [
            cpCommand('shared', title: 'Child version'),
            cpCommand('child-only'),
          ]),
        ]),
        depth: 2,
      );

      expect(cpVisibleIds(controller), ['shared', 'child-only', 'root-only']);
      expect(controller.visibleItems.first.titleText, 'Child version');
    });

    test('keeps sibling scopes in tree order', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('first', groups: [
          cpGroup('first', [cpCommand('first-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('second', groups: [
          cpGroup('second', [cpCommand('second-command')]),
        ]),
        depth: 1,
      );

      expect(cpVisibleIds(controller), ['first-command', 'second-command']);
    });

    test('open mode overrides composition for an isolated opening', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child', [cpCommand('child-command')]),
        ]),
        depth: 2,
      );

      controller.open(mode: LdScopeMode.replace);
      expect(cpVisibleIds(controller), ['child-command']);

      controller.open();
      expect(cpVisibleIds(controller), ['child-command', 'root-command']);
    });

    test('opening restores scopes dismissed in a previous opening', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child', [cpCommand('child-command')]),
        ]),
        depth: 2,
      );

      controller.dismissScope('child');
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);

      controller.open();
      expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);
      expect(cpVisibleIds(controller), ['child-command', 'root-command']);
    });
  });

  group('scope dismissal', () {
    test('removes the scope and its deeper descendants', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child', [cpCommand('child-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        cpScope('grandchild', groups: [
          cpGroup('grandchild', [cpCommand('grandchild-command')]),
        ]),
        depth: 3,
      );

      controller.dismissScope('child');

      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
      expect(cpVisibleIds(controller), ['root-command']);
    });

    test('keeps sibling subtrees at the same depth', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      // Registered in mount (tree) order.
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child-a', groups: [
          cpGroup('child-a', [cpCommand('child-a-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        cpScope('grandchild-a', groups: [
          cpGroup('grandchild-a', [cpCommand('grandchild-a-command')]),
        ]),
        depth: 3,
      );
      controller.registerScope(
        cpScope('child-b', groups: [
          cpGroup('child-b', [cpCommand('child-b-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        cpScope('grandchild-b', groups: [
          cpGroup('grandchild-b', [cpCommand('grandchild-b-command')]),
        ]),
        depth: 3,
      );

      controller.dismissScope('child-a');

      expect(
        controller.activeScopes.map((scope) => scope.id),
        ['root', 'child-b', 'grandchild-b'],
      );
      expect(
        cpVisibleIds(controller),
        ['grandchild-b-command', 'child-b-command', 'root-command'],
      );
    });

    test('is observable through the change notifier', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(cpScope('root'), depth: 1);
      controller.registerScope(cpScope('child'), depth: 2);

      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.dismissScope('child');

      expect(notifications, 1);
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    });
  });

  group('scope activation', () {
    test('narrows commands to the active path without unmounting descendants', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [cpCommand('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('child', groups: [
          cpGroup('child', [cpCommand('child-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        cpScope('grandchild', groups: [
          cpGroup('grandchild', [cpCommand('grandchild-command')]),
        ]),
        depth: 3,
      );

      controller.activateScope('child');

      expect(controller.activeScopeId, 'child');
      expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);
      expect(
        controller.mountedScopes.map((scope) => scope.id),
        ['root', 'child', 'grandchild'],
      );
      expect(cpVisibleIds(controller), ['child-command', 'root-command']);

      controller.activateScope('grandchild');
      expect(
        controller.activeScopes.map((scope) => scope.id),
        ['root', 'child', 'grandchild'],
      );
      expect(
        cpVisibleIds(controller),
        ['grandchild-command', 'child-command', 'root-command'],
      );
    });

    test('can switch between sibling branches', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(cpScope('root'), depth: 1);
      controller.registerScope(cpScope('child-a'), depth: 2);
      controller.registerScope(cpScope('grandchild-a'), depth: 3);
      controller.registerScope(cpScope('child-b'), depth: 2);
      controller.registerScope(cpScope('grandchild-b'), depth: 3);

      controller.activateScope('grandchild-a');
      expect(
        controller.activeScopes.map((scope) => scope.id),
        ['root', 'child-a', 'grandchild-a'],
      );
      expect(controller.mountedScopes, hasLength(5));

      controller.activateScope('child-b');
      expect(
        controller.activeScopes.map((scope) => scope.id),
        ['root', 'child-b'],
      );
      expect(controller.mountedScopes, hasLength(5));
    });

    test('pop stops at the root scope', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(cpScope('root'), depth: 1);
      controller.registerScope(cpScope('child'), depth: 2);

      expect(controller.canPopScope, isTrue);
      controller.popScope();
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
      expect(controller.canPopScope, isFalse);

      controller.popScope();
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    });

    test('multiple parentless roots are not popped or narrowed', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        cpScope('root-a', groups: [
          cpGroup('root-a', [cpCommand('root-a-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        cpScope('root-b', groups: [
          cpGroup('root-b', [cpCommand('root-b-command')]),
        ]),
        depth: 1,
      );

      expect(controller.activeScopes.map((scope) => scope.id), ['root-a', 'root-b']);
      expect(controller.activeScopeId, 'root-b');
      expect(controller.canPopScope, isFalse);

      controller.popScope();

      expect(controller.activeScopes.map((scope) => scope.id), ['root-a', 'root-b']);
      expect(cpVisibleIds(controller), contains('root-a-command'));
      expect(cpVisibleIds(controller), contains('root-b-command'));
    });
  });

  group('filtering', () {
    late LdCommandPaletteController controller;

    setUp(() {
      controller = LdCommandPaletteController();
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('main', [
            cpCommand('alpha', title: 'Alpha', subtitle: 'First letter'),
            cpCommand('beta', title: 'Beta', keywords: ['second', 'letter']),
            cpCommand('gamma', title: 'Gamma', subtitle: 'Third letter'),
          ]),
          cpGroup('empty-after-filter', [
            cpCommand('delta', title: 'Delta'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('empty query keeps every group and item', () {
      expect(controller.visibleGroups.map((group) => group.id), ['main', 'empty-after-filter']);
      expect(cpVisibleIds(controller), ['alpha', 'beta', 'gamma', 'delta']);
    });

    test('matches title, subtitle and keywords case-insensitively', () {
      controller.setQuery('ALPHA');
      expect(cpVisibleIds(controller), ['alpha']);

      controller.setQuery('third');
      expect(cpVisibleIds(controller), ['gamma']);

      controller.setQuery('SeCoNd');
      expect(cpVisibleIds(controller), ['beta']);
    });

    test('omits groups with no matching items', () {
      controller.setQuery('alpha');
      expect(controller.visibleGroups.map((group) => group.id), ['main']);
    });

    test('keeps a parent when a child matches', () {
      controller.registerScope(
        cpScope('tiers', groups: [
          cpGroup('tiers', [
            cpCommand(
              'parent',
              title: 'Parent',
              children: [
                cpCommand('child-deploy', title: 'Deploy production'),
              ],
            ),
            cpCommand('unrelated', title: 'Unrelated'),
          ]),
        ]),
        depth: 2,
      );

      controller.setQuery('production');

      expect(cpVisibleIds(controller), ['parent']);
    });

    test('matches descendants at any depth', () {
      controller.registerScope(
        cpScope('tiers', groups: [
          cpGroup('tiers', [
            cpCommand(
              'parent',
              title: 'Parent',
              children: [
                cpCommand(
                  'child',
                  title: 'Child',
                  children: [
                    cpCommand('grandchild', title: 'Quarterly report'),
                  ],
                ),
              ],
            ),
          ]),
        ]),
        depth: 2,
      );

      controller.setQuery('quarterly');

      expect(cpVisibleIds(controller), ['parent']);
    });

    test('derives search text from Text.rich and honors searchText override', () {
      final richController = LdCommandPaletteController();
      addTearDown(richController.dispose);

      richController.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            LdCommand(
              id: 'rich',
              title: const Text.rich(
                TextSpan(text: 'Hello ', children: [TextSpan(text: 'World')]),
              ),
            ),
            LdCommand(
              id: 'composed',
              title: const Row(children: [Text('Composed title')]),
              searchText: 'special alias',
            ),
          ]),
        ]),
        depth: 1,
      );

      richController.setQuery('world');
      expect(cpVisibleIds(richController), ['rich']);

      richController.setQuery('alias');
      expect(cpVisibleIds(richController), ['composed']);

      // The override replaces extraction from the composed title.
      richController.setQuery('composed');
      expect(cpVisibleIds(richController), isEmpty);
    });
  });

  group('tiers', () {
    late LdCommandPaletteController controller;
    late int invocations;

    setUp(() {
      invocations = 0;
      controller = LdCommandPaletteController();
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand(
              'parent',
              title: 'Parent',
              invoke: (_) {
                invocations++;
                return LdCommandDisposition.dismiss;
              },
              children: [
                cpCommand('child-a', title: 'Child A', keywords: ['first']),
                cpCommand(
                  'child-b',
                  title: 'Child B',
                  children: [
                    cpCommand('grandchild', title: 'Grandchild'),
                  ],
                ),
              ],
            ),
            cpCommand('other', title: 'Other'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('activating a command with children pushes a tier without invoking', () {
      final parent = controller.visibleItems.first;
      controller.setQuery('child');
      controller.activate(parent);

      expect(invocations, 0);
      expect(controller.tiers.map((item) => item.id), ['parent']);
      expect(controller.currentTier?.id, 'parent');
      expect(controller.tierTitle, 'Parent');
      expect(controller.query, isEmpty);
      expect(cpVisibleIds(controller), ['child-a', 'child-b']);
    });

    test('tier groups expose the tier title and filter children', () {
      controller.activate(controller.visibleItems.first);
      controller.setQuery('first');

      expect(controller.visibleGroups.single.title, 'Parent');
      expect(cpVisibleIds(controller), ['child-a']);
    });

    test('pop returns to the previous level and clears the tier query', () {
      controller.activate(controller.visibleItems.first);
      controller.setQuery('child');
      controller.popTier();

      expect(controller.tiers, isEmpty);
      expect(controller.currentTier, isNull);
      expect(controller.tierTitle, isNull);
      expect(controller.query, isEmpty);
      expect(cpVisibleIds(controller), ['parent', 'other']);
    });

    test('tiers can nest', () {
      controller.activate(controller.visibleItems.first);
      controller.activate(
        controller.visibleItems.firstWhere((item) => item.id == 'child-b'),
      );

      expect(controller.tiers.map((item) => item.id), ['parent', 'child-b']);
      expect(controller.tierTitle, 'Child B');
      expect(cpVisibleIds(controller), ['grandchild']);

      controller.popTier();
      expect(controller.tiers.map((item) => item.id), ['parent']);
      expect(cpVisibleIds(controller), ['child-a', 'child-b']);
    });
  });

  group('submit tiers', () {
    test('a loading submit command with children still opens its tier', () async {
      final completer = Completer<int>();
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      final parent = LdSubmitCommand<int>(
        id: 'parent-submit',
        title: const Text('Parent submit'),
        config: LdSubmitConfig<int, LdCommandInvocation>(
          action: (_) => completer.future,
          withHaptics: false,
        ),
        children: [cpCommand('child', title: 'Child')],
      );
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [parent]),
        ]),
        depth: 1,
      );
      controller.open();

      final submit = controller.submitControllerFor(parent);
      final activation = submit.trigger();
      await Future<void>.delayed(Duration.zero);
      expect(submit.state.type, LdSubmitStateType.loading);

      // Tier navigation wins over the loading submit state.
      await controller.activate(parent);
      expect(controller.currentTier?.id, 'parent-submit');

      completer.complete(1);
      await activation;
    });
  });

  group('selection', () {
    late LdCommandPaletteController controller;

    setUp(() {
      controller = LdCommandPaletteController();
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand('alpha', title: 'Alpha'),
            cpCommand('beta', title: 'Beta', disabled: true),
            cpCommand('gamma', title: 'Gamma'),
            cpCommand('delta', title: 'Delta'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('starts on the first enabled item', () {
      controller.open();

      expect(controller.selectedIndex, 0);
      expect(controller.selectedItem?.id, 'alpha');
    });

    test('moves with wrapping and skips disabled commands', () {
      controller.open();

      controller.moveSelection(1);
      expect(controller.selectedItem?.id, 'gamma');

      controller.moveSelection(1);
      expect(controller.selectedItem?.id, 'delta');

      controller.moveSelection(1);
      expect(controller.selectedItem?.id, 'alpha');

      controller.moveSelection(-1);
      expect(controller.selectedItem?.id, 'delta');
    });

    test('supports moving several enabled steps at once', () {
      controller.open();

      controller.moveSelection(2);
      expect(controller.selectedItem?.id, 'delta');

      controller.moveSelection(-2);
      expect(controller.selectedItem?.id, 'alpha');
    });

    test('moves to the first enabled item when the initial items are disabled', () {
      final local = LdCommandPaletteController();
      addTearDown(local.dispose);
      local.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand('disabled-a', disabled: true),
            cpCommand('disabled-b', disabled: true),
            cpCommand('enabled', title: 'Enabled'),
          ]),
        ]),
        depth: 1,
      );

      local.open();

      expect(local.selectedItem?.id, 'enabled');
    });

    test('clamps when filtering shrinks the visible list', () {
      controller.open();
      controller.selectIndex(3);
      expect(controller.selectedItem?.id, 'delta');

      controller.setQuery('alpha');

      expect(controller.selectedIndex, 0);
      expect(controller.selectedItem?.id, 'alpha');
    });

    test('clamps when a scope removal shrinks the visible list', () {
      final extra = cpScope('extra', groups: [
        cpGroup('extra', [cpCommand('extra-command')]),
      ]);
      final token = controller.registerScope(extra, depth: 2);
      controller.open();
      controller.selectIndex(4);
      expect(controller.selectedItem?.id, 'delta');

      controller.unregisterScope(token);

      expect(controller.selectedIndex, 3);
      expect(controller.selectedItem?.id, 'delta');
    });

    test('selecting a disabled row does not make it activatable', () {
      controller.open();
      controller.selectIndex(1);
      expect(controller.selectedItem?.id, 'beta');

      controller.activate();
      expect(controller.isOpen, isTrue);
    });
  });

  group('invocation and selection', () {
    late LdCommandPaletteController controller;

    setUp(() {
      controller = LdCommandPaletteController();
      controller.registerScope(
        cpScope('root', groups: [
          cpGroup('root', [
            cpCommand(
              'parent',
              title: 'Parent',
              children: [
                cpCommand('child', title: 'Child'),
              ],
            ),
            cpCommand('plain', title: 'Plain'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('exposes query and selected ids to invoke', () async {
      late LdCommandInvocation invocation;
      final command = cpCommand(
        'run',
        invoke: (value) {
          invocation = value;
          return LdCommandDisposition.stayOpen;
        },
      );

      controller.open();
      controller.setQuery('query');
      controller.selectedIds = {'one', 'two'};
      await controller.activate(command);

      expect(invocation.query, 'query');
      expect(invocation.selectedIds, {'one', 'two'});
      expect(invocation.command.id, 'run');
      expect(controller.isOpen, isTrue);
    });

    test('null invoke dismisses and returns the command id as value', () async {
      controller.open();
      await controller.activate(controller.visibleItems.firstWhere((item) => item.id == 'plain'));

      final selection = controller.selection;
      expect(controller.isOpen, isFalse);
      expect(selection, isNotNull);
      expect(selection!.command.id, 'plain');
      expect(selection.value, 'plain');
      expect(selection.path.map((item) => item.id), ['plain']);
      expect(selection.scopes.map((scope) => scope.id), ['root']);
    });

    test('dismiss disposition closes with a null value', () async {
      final command = cpCommand(
        'run',
        invoke: (_) => LdCommandDisposition.dismiss,
      );
      controller.open();
      await controller.activate(command);

      expect(controller.isOpen, isFalse);
      expect(controller.selection?.command.id, 'run');
      expect(controller.selection?.value, isNull);
    });

    test('invocation close supplies the selection value', () async {
      final command = cpCommand(
        'run',
        invoke: (invocation) {
          invocation.close('done');
          return LdCommandDisposition.stayOpen;
        },
      );
      controller.open();
      await controller.activate(command);

      expect(controller.isOpen, isFalse);
      expect(controller.selection?.value, 'done');
    });

    test('selection path contains the tier path and selected command', () async {
      controller.open();
      controller.activate(controller.visibleItems.firstWhere((item) => item.id == 'parent'));
      await controller.activate(
        controller.visibleItems.firstWhere((item) => item.id == 'child'),
      );

      expect(
        controller.selection?.path.map((item) => item.id),
        ['parent', 'child'],
      );
      expect(controller.selection?.command.id, 'child');
    });

    test('invocation can drive tiers', () async {
      final other = cpCommand(
        'other',
        title: 'Other tier',
        children: [cpCommand('other-child')],
      );
      final command = cpCommand(
        'open-tier',
        invoke: (invocation) {
          invocation.pushTier(other);
          return LdCommandDisposition.stayOpen;
        },
      );
      controller.open();
      await controller.activate(command);

      expect(controller.tiers.map((item) => item.id), ['other']);
      expect(controller.tierTitle, 'Other tier');
      expect(controller.isOpen, isTrue);

      final popper = cpCommand(
        'pop',
        invoke: (invocation) {
          invocation.popTier();
          return LdCommandDisposition.stayOpen;
        },
      );
      await controller.activate(popper);
      expect(controller.tiers, isEmpty);
    });

    test('async invoke applies the returned disposition', () async {
      final completer = Completer<LdCommandDisposition>();
      final command = cpCommand('async', invoke: (_) => completer.future);
      controller.open();

      final activation = controller.activate(command);
      expect(controller.isOpen, isTrue);

      completer.complete(LdCommandDisposition.dismiss);
      await activation;

      expect(controller.isOpen, isFalse);
      expect(controller.selection?.command.id, 'async');
    });

    test('close dismisses without a selection', () {
      controller.open();
      controller.close();

      expect(controller.isOpen, isFalse);
      expect(controller.selection, isNull);
    });
  });
}
