import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

LdCommand _command(
  String id, {
  String? title,
  String? subtitle,
  List<String> keywords = const [],
  List<LdCommandItem> children = const [],
  bool disabled = false,
  FutureOr<LdCommandDisposition> Function(LdCommandInvocation invocation)? invoke,
}) {
  return LdCommand(
    id: id,
    title: Text(title ?? id),
    subtitle: subtitle == null ? null : Text(subtitle),
    keywords: keywords,
    children: children,
    disabled: disabled,
    invoke: invoke,
  );
}

LdCommandGroup _group(String id, List<LdCommandItem> items) {
  return LdCommandGroup(id: id, title: id, items: items);
}

LdCommandScope _scope(
  String id, {
  LdScopeMode mode = LdScopeMode.inherit,
  List<LdCommandGroup> groups = const [],
}) {
  return LdCommandScope(id: id, title: id, mode: mode, groups: groups);
}

List<String> _visibleIds(LdCommandPaletteController controller) =>
    [for (final item in controller.visibleItems) item.id];

void main() {
  group('scope composition', () {
    test('appends inherited scopes in depth order regardless of registration order', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      final child = _scope('child', groups: [
        _group('child-group', [_command('child-command')]),
      ]);
      final root = _scope('root', groups: [
        _group('root-group', [_command('root-command')]),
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
      expect(_visibleIds(controller), ['root-command', 'child-command']);
    });

    test('replace clears everything accumulated so far', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        _scope('root', groups: [
          _group('root', [_command('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('replacement', mode: LdScopeMode.replace, groups: [
          _group('replacement', [_command('replacement-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        _scope('leaf', groups: [
          _group('leaf', [_command('leaf-command')]),
        ]),
        depth: 3,
      );

      expect(
        controller.composedGroups.map((group) => group.id),
        ['replacement', 'leaf'],
      );
      expect(_visibleIds(controller), ['replacement-command', 'leaf-command']);
    });

    test('dedupes commands by id with the deeper scope winning', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        _scope('root', groups: [
          _group('root', [
            _command('shared', title: 'Root version'),
            _command('root-only'),
          ]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('child', groups: [
          _group('child', [
            _command('shared', title: 'Child version'),
            _command('child-only'),
          ]),
        ]),
        depth: 2,
      );

      expect(_visibleIds(controller), ['shared', 'root-only', 'child-only']);
      expect(controller.visibleItems.first.titleText, 'Child version');
    });

    test('keeps sibling scopes in tree order', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        _scope('first', groups: [
          _group('first', [_command('first-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('second', groups: [
          _group('second', [_command('second-command')]),
        ]),
        depth: 1,
      );

      expect(_visibleIds(controller), ['first-command', 'second-command']);
    });

    test('open mode overrides composition for an isolated opening', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(
        _scope('root', groups: [
          _group('root', [_command('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('child', groups: [
          _group('child', [_command('child-command')]),
        ]),
        depth: 2,
      );

      controller.open(mode: LdScopeMode.replace);
      expect(_visibleIds(controller), ['child-command']);

      controller.open();
      expect(_visibleIds(controller), ['root-command', 'child-command']);
    });

    test('opening restores scopes dismissed in a previous opening', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(
        _scope('root', groups: [
          _group('root', [_command('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('child', groups: [
          _group('child', [_command('child-command')]),
        ]),
        depth: 2,
      );

      controller.dismissScope('child');
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);

      controller.open();
      expect(controller.activeScopes.map((scope) => scope.id), ['root', 'child']);
      expect(_visibleIds(controller), ['root-command', 'child-command']);
    });
  });

  group('scope dismissal', () {
    test('removes the scope and its deeper descendants', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      controller.registerScope(
        _scope('root', groups: [
          _group('root', [_command('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('child', groups: [
          _group('child', [_command('child-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        _scope('grandchild', groups: [
          _group('grandchild', [_command('grandchild-command')]),
        ]),
        depth: 3,
      );

      controller.dismissScope('child');

      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
      expect(_visibleIds(controller), ['root-command']);
    });

    test('keeps sibling subtrees at the same depth', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);

      // Registered in mount (tree) order.
      controller.registerScope(
        _scope('root', groups: [
          _group('root', [_command('root-command')]),
        ]),
        depth: 1,
      );
      controller.registerScope(
        _scope('child-a', groups: [
          _group('child-a', [_command('child-a-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        _scope('grandchild-a', groups: [
          _group('grandchild-a', [_command('grandchild-a-command')]),
        ]),
        depth: 3,
      );
      controller.registerScope(
        _scope('child-b', groups: [
          _group('child-b', [_command('child-b-command')]),
        ]),
        depth: 2,
      );
      controller.registerScope(
        _scope('grandchild-b', groups: [
          _group('grandchild-b', [_command('grandchild-b-command')]),
        ]),
        depth: 3,
      );

      controller.dismissScope('child-a');

      expect(
        controller.activeScopes.map((scope) => scope.id),
        ['root', 'child-b', 'grandchild-b'],
      );
      expect(
        _visibleIds(controller),
        ['root-command', 'child-b-command', 'grandchild-b-command'],
      );
    });

    test('is observable through the change notifier', () {
      final controller = LdCommandPaletteController();
      addTearDown(controller.dispose);
      controller.registerScope(_scope('root'), depth: 1);
      controller.registerScope(_scope('child'), depth: 2);

      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.dismissScope('child');

      expect(notifications, 1);
      expect(controller.activeScopes.map((scope) => scope.id), ['root']);
    });
  });

  group('filtering', () {
    late LdCommandPaletteController controller;

    setUp(() {
      controller = LdCommandPaletteController();
      controller.registerScope(
        _scope('root', groups: [
          _group('main', [
            _command('alpha', title: 'Alpha', subtitle: 'First letter'),
            _command('beta', title: 'Beta', keywords: ['second', 'letter']),
            _command('gamma', title: 'Gamma', subtitle: 'Third letter'),
          ]),
          _group('empty-after-filter', [
            _command('delta', title: 'Delta'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('empty query keeps every group and item', () {
      expect(controller.visibleGroups.map((group) => group.id), ['main', 'empty-after-filter']);
      expect(_visibleIds(controller), ['alpha', 'beta', 'gamma', 'delta']);
    });

    test('matches title, subtitle and keywords case-insensitively', () {
      controller.setQuery('ALPHA');
      expect(_visibleIds(controller), ['alpha']);

      controller.setQuery('third');
      expect(_visibleIds(controller), ['gamma']);

      controller.setQuery('SeCoNd');
      expect(_visibleIds(controller), ['beta']);
    });

    test('omits groups with no matching items', () {
      controller.setQuery('alpha');
      expect(controller.visibleGroups.map((group) => group.id), ['main']);
    });

    test('keeps a parent when a child matches', () {
      controller.registerScope(
        _scope('tiers', groups: [
          _group('tiers', [
            _command(
              'parent',
              title: 'Parent',
              children: [
                _command('child-deploy', title: 'Deploy production'),
              ],
            ),
            _command('unrelated', title: 'Unrelated'),
          ]),
        ]),
        depth: 2,
      );

      controller.setQuery('production');

      expect(_visibleIds(controller), ['parent']);
    });

    test('matches descendants at any depth', () {
      controller.registerScope(
        _scope('tiers', groups: [
          _group('tiers', [
            _command(
              'parent',
              title: 'Parent',
              children: [
                _command(
                  'child',
                  title: 'Child',
                  children: [
                    _command('grandchild', title: 'Quarterly report'),
                  ],
                ),
              ],
            ),
          ]),
        ]),
        depth: 2,
      );

      controller.setQuery('quarterly');

      expect(_visibleIds(controller), ['parent']);
    });

    test('derives search text from Text.rich and honors searchText override', () {
      final richController = LdCommandPaletteController();
      addTearDown(richController.dispose);

      richController.registerScope(
        _scope('root', groups: [
          _group('root', [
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
      expect(_visibleIds(richController), ['rich']);

      richController.setQuery('alias');
      expect(_visibleIds(richController), ['composed']);

      // The override replaces extraction from the composed title.
      richController.setQuery('composed');
      expect(_visibleIds(richController), isEmpty);
    });
  });

  group('tiers', () {
    late LdCommandPaletteController controller;
    late int invocations;

    setUp(() {
      invocations = 0;
      controller = LdCommandPaletteController();
      controller.registerScope(
        _scope('root', groups: [
          _group('root', [
            _command(
              'parent',
              title: 'Parent',
              invoke: (_) {
                invocations++;
                return LdCommandDisposition.dismiss;
              },
              children: [
                _command('child-a', title: 'Child A', keywords: ['first']),
                _command(
                  'child-b',
                  title: 'Child B',
                  children: [
                    _command('grandchild', title: 'Grandchild'),
                  ],
                ),
              ],
            ),
            _command('other', title: 'Other'),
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
      expect(_visibleIds(controller), ['child-a', 'child-b']);
    });

    test('tier groups expose the tier title and filter children', () {
      controller.activate(controller.visibleItems.first);
      controller.setQuery('first');

      expect(controller.visibleGroups.single.title, 'Parent');
      expect(_visibleIds(controller), ['child-a']);
    });

    test('pop returns to the previous level and clears the tier query', () {
      controller.activate(controller.visibleItems.first);
      controller.setQuery('child');
      controller.popTier();

      expect(controller.tiers, isEmpty);
      expect(controller.currentTier, isNull);
      expect(controller.tierTitle, isNull);
      expect(controller.query, isEmpty);
      expect(_visibleIds(controller), ['parent', 'other']);
    });

    test('tiers can nest', () {
      controller.activate(controller.visibleItems.first);
      controller.activate(
        controller.visibleItems.firstWhere((item) => item.id == 'child-b'),
      );

      expect(controller.tiers.map((item) => item.id), ['parent', 'child-b']);
      expect(controller.tierTitle, 'Child B');
      expect(_visibleIds(controller), ['grandchild']);

      controller.popTier();
      expect(controller.tiers.map((item) => item.id), ['parent']);
      expect(_visibleIds(controller), ['child-a', 'child-b']);
    });
  });

  group('selection', () {
    late LdCommandPaletteController controller;

    setUp(() {
      controller = LdCommandPaletteController();
      controller.registerScope(
        _scope('root', groups: [
          _group('root', [
            _command('alpha', title: 'Alpha'),
            _command('beta', title: 'Beta', disabled: true),
            _command('gamma', title: 'Gamma'),
            _command('delta', title: 'Delta'),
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
        _scope('root', groups: [
          _group('root', [
            _command('disabled-a', disabled: true),
            _command('disabled-b', disabled: true),
            _command('enabled', title: 'Enabled'),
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
      final extra = _scope('extra', groups: [
        _group('extra', [_command('extra-command')]),
      ]);
      final token = controller.registerScope(extra, depth: 2);
      controller.open();
      controller.selectIndex(4);
      expect(controller.selectedItem?.id, 'extra-command');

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
        _scope('root', groups: [
          _group('root', [
            _command(
              'parent',
              title: 'Parent',
              children: [
                _command('child', title: 'Child'),
              ],
            ),
            _command('plain', title: 'Plain'),
          ]),
        ]),
        depth: 1,
      );
    });

    tearDown(() => controller.dispose());

    test('exposes query and selected ids to invoke', () async {
      late LdCommandInvocation invocation;
      final command = _command(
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
      final command = _command(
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
      final command = _command(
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
      final other = _command(
        'other',
        title: 'Other tier',
        children: [_command('other-child')],
      );
      final command = _command(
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

      final popper = _command(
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
      final command = _command('async', invoke: (_) => completer.future);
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
