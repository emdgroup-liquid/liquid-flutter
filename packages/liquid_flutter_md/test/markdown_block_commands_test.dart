import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:material_ui/material_ui.dart';

Widget _withTheme(Widget child) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      home: Scaffold(body: child),
    ),
  );
}

LdMarkdownEditingController _controller(String text, {int? base, int? extent}) {
  final controller = LdMarkdownEditingController(text: text);
  if (base != null) {
    controller.selection = extent == null
        ? TextSelection.collapsed(offset: base)
        : TextSelection(baseOffset: base, extentOffset: extent);
  }
  return controller;
}

void main() {
  group('LdMarkdownEditingController — setHeading', () {
    test('adds a heading prefix with the requested level', () {
      final ctrl = _controller('Title', base: 0);
      addTearDown(ctrl.dispose);

      ctrl.setHeading(2);

      expect(ctrl.text, '## Title');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 3));
    });

    test('replaces an existing heading level without duplicate markers', () {
      final ctrl = _controller('### Title', base: 0);
      addTearDown(ctrl.dispose);

      ctrl.setHeading(1);

      expect(ctrl.text, '# Title');
    });

    test('clears a heading to paragraph with null or 0', () {
      final nullCtrl = _controller('# Title', base: 2);
      addTearDown(nullCtrl.dispose);
      nullCtrl.setHeading(null);
      expect(nullCtrl.text, 'Title');
      expect(nullCtrl.selection, const TextSelection.collapsed(offset: 0));

      final zeroCtrl = _controller('###### Title', base: 6);
      addTearDown(zeroCtrl.dispose);
      zeroCtrl.setHeading(0);
      expect(zeroCtrl.text, 'Title');
    });

    test('clearing a paragraph is a no-op', () {
      final ctrl = _controller('Title', base: 2);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.setHeading(null);

      expect(ctrl.text, 'Title');
      expect(notifications, 0);
    });

    test('applies to every line touched by the selection', () {
      final ctrl = _controller('one\ntwo\nthree', base: 1, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.setHeading(2);

      expect(ctrl.text, '## one\n## two\nthree');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'ne\n## two',
      );
    });

    test('replaces mixed heading levels on all touched lines', () {
      final ctrl = _controller('# one\n### two', base: 0, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.setHeading(2);

      expect(ctrl.text, '## one\n## two');
    });

    test('ignores out-of-range heading levels', () {
      final ctrl = _controller('Title', base: 0);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.setHeading(7);
      ctrl.setHeading(-1);

      expect(ctrl.text, 'Title');
      expect(notifications, 0);
    });
  });

  group('LdMarkdownEditingController — heading format state', () {
    test('reports no heading for paragraph text', () {
      final ctrl = _controller('Title', base: 2);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState.heading, LdMarkdownHeadingState.none);
      expect(ctrl.formatState.headingLevel, isNull);
    });

    test('reports the common heading level for touched lines', () {
      final ctrl = _controller('### one\n### two', base: 1, extent: 12);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState.heading, LdMarkdownHeadingState.h3);
      expect(ctrl.formatState.headingLevel, 3);
    });

    test('reports indeterminate for mixed heading levels', () {
      final ctrl = _controller('# one\n## two', base: 0, extent: 11);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState.heading, LdMarkdownHeadingState.indeterminate);
      expect(ctrl.formatState.headingLevel, isNull);
    });

    test('reports indeterminate when heading and paragraph lines mix', () {
      final ctrl = _controller('# one\ntwo', base: 0, extent: 7);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState.heading, LdMarkdownHeadingState.indeterminate);
    });
  });

  group('LdMarkdownEditingController — list and quote toggles', () {
    test('toggleBulletList adds and removes prefixes on touched lines', () {
      final ctrl = _controller('one\ntwo\nthree', base: 0, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBulletList();
      expect(ctrl.text, '- one\n- two\nthree');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'one\n- two',
      );

      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 11);
      ctrl.toggleBulletList();
      expect(ctrl.text, 'one\ntwo\nthree');
    });

    test('toggleBulletList converts mixed lines consistently', () {
      final ctrl = _controller('- one\ntwo', base: 0, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBulletList();

      expect(ctrl.text, '- one\n- two');
    });

    test('toggleBulletList removes task and ordered list markers', () {
      final taskCtrl = _controller('- [x] one', base: 2);
      addTearDown(taskCtrl.dispose);
      taskCtrl.toggleBulletList();
      expect(taskCtrl.text, '- one');

      final orderedCtrl = _controller('1. one', base: 1);
      addTearDown(orderedCtrl.dispose);
      orderedCtrl.toggleBulletList();
      expect(orderedCtrl.text, '- one');
    });

    test('toggleBulletList with collapsed caret touches only its line', () {
      final ctrl = _controller('one\ntwo\nthree', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.toggleBulletList();

      expect(ctrl.text, 'one\n- two\nthree');
    });

    test('toggleOrderedList adds normalized sequential numbering', () {
      final ctrl = _controller('one\ntwo\nthree', base: 0, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleOrderedList();

      expect(ctrl.text, '1. one\n2. two\n3. three');
    });

    test('toggleOrderedList normalizes mixed list lines', () {
      final ctrl = _controller('- a\n1. b\nplain', base: 0, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleOrderedList();

      expect(ctrl.text, '1. a\n2. b\n3. plain');
    });

    test('toggleOrderedList removes ordered prefixes when all are ordered', () {
      final ctrl = _controller('1. one\n5. two', base: 0, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleOrderedList();

      expect(ctrl.text, 'one\ntwo');
    });

    test('toggleOrderedList preserves indentation', () {
      final ctrl = _controller('  one\n  two', base: 0, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.toggleOrderedList();

      expect(ctrl.text, '  1. one\n  2. two');
    });

    test('toggleOrderedList continues numbering below an ordered list', () {
      final ctrl = _controller('1. one\n2. two\n', base: 14);
      addTearDown(ctrl.dispose);

      ctrl.toggleOrderedList();

      expect(ctrl.text, '1. one\n2. two\n3. ');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 17));
    });

    test(
      'toggleOrderedList continues numbering for multiple lines below a list',
      () {
        final ctrl = _controller(
          '1. one\n2. two\nalpha\nbeta',
          base: 14,
          extent: 24,
        );
        addTearDown(ctrl.dispose);

        ctrl.toggleOrderedList();

        expect(ctrl.text, '1. one\n2. two\n3. alpha\n4. beta');
      },
    );

    test(
      'toggleOrderedList does not continue across blank lines or indentation',
      () {
        final blankCtrl = _controller('1. one\n2. two\n\n', base: 15);
        addTearDown(blankCtrl.dispose);
        blankCtrl.toggleOrderedList();
        expect(blankCtrl.text, '1. one\n2. two\n\n1. ');

        final indentCtrl = _controller('1. one\n2. two\n  nested', base: 14);
        addTearDown(indentCtrl.dispose);
        indentCtrl.toggleOrderedList();
        expect(indentCtrl.text, '1. one\n2. two\n  1. nested');
      },
    );

    test('toggleTaskList adds and removes task prefixes', () {
      final ctrl = _controller('one\ntwo', base: 0, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleTaskList();
      expect(ctrl.text, '- [ ] one\n- [ ] two');

      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
      ctrl.toggleTaskList();
      expect(ctrl.text, 'one\ntwo');
    });

    test('toggleTaskList converts bullets and existing checked tasks', () {
      final bulletCtrl = _controller('- one\n- two', base: 0, extent: 11);
      addTearDown(bulletCtrl.dispose);
      bulletCtrl.toggleTaskList();
      expect(bulletCtrl.text, '- [ ] one\n- [ ] two');

      final checkedCtrl = _controller('- [x] one', base: 2);
      addTearDown(checkedCtrl.dispose);
      checkedCtrl.toggleTaskList();
      expect(checkedCtrl.text, 'one');
    });

    test('toggleBlockquote adds and removes quote prefixes', () {
      final ctrl = _controller('one\ntwo', base: 0, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBlockquote();
      expect(ctrl.text, '> one\n> two');

      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
      ctrl.toggleBlockquote();
      expect(ctrl.text, 'one\ntwo');
    });

    test('toggleBlockquote converts mixed lines consistently', () {
      final ctrl = _controller('> one\ntwo', base: 0, extent: 9);
      addTearDown(ctrl.dispose);

      ctrl.toggleBlockquote();

      expect(ctrl.text, '> one\n> two');
    });
  });

  group('LdMarkdownEditingController — block format state', () {
    test('reports bullet list active only when all touched lines match', () {
      final ctrl = _controller('- one\n- two\nplain', base: 0, extent: 11);
      addTearDown(ctrl.dispose);
      expect(
        ctrl.formatState.isBlockActive(LdMarkdownBlockFormat.bulletList),
        isTrue,
      );

      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 17);
      expect(
        ctrl.formatState.isBlockActive(LdMarkdownBlockFormat.bulletList),
        isFalse,
      );
    });

    test('reports ordered, task, and blockquote states', () {
      final ordered = _controller('1. one\n2. two', base: 1, extent: 13);
      addTearDown(ordered.dispose);
      expect(
        ordered.formatState.isBlockActive(LdMarkdownBlockFormat.orderedList),
        isTrue,
      );

      final task = _controller('- [ ] one\n- [x] two', base: 2, extent: 19);
      addTearDown(task.dispose);
      expect(
        task.formatState.isBlockActive(LdMarkdownBlockFormat.taskList),
        isTrue,
      );
      expect(
        task.formatState.isBlockActive(LdMarkdownBlockFormat.bulletList),
        isFalse,
      );

      final quote = _controller('> one\n> two', base: 1, extent: 11);
      addTearDown(quote.dispose);
      expect(
        quote.formatState.isBlockActive(LdMarkdownBlockFormat.blockquote),
        isTrue,
      );
    });

    test('treats fenced code content as source for block format state', () {
      const fenced =
          '```\n# not heading\n- not bullet\n1. not ordered\n'
          '- [ ] not task\n> not quote\n**not bold**\n```';
      final ctrl = LdMarkdownEditingController(text: fenced);
      addTearDown(ctrl.dispose);

      ctrl.selection = TextSelection.collapsed(offset: fenced.indexOf('not'));
      final state = ctrl.formatState;
      expect(state.heading, LdMarkdownHeadingState.none);
      expect(state.activeBlockFormats, {LdMarkdownBlockFormat.codeBlock});
      expect(state.bold, isFalse);

      ctrl.selection = TextSelection(
        baseOffset: fenced.indexOf('# not heading'),
        extentOffset: fenced.indexOf('> not quote') + 1,
      );
      expect(ctrl.formatState.activeBlockFormats, {
        LdMarkdownBlockFormat.codeBlock,
      });
    });

    test('reports codeBlock inactive when selection crosses a fence', () {
      final ctrl = _controller('```\ncode\n```\nafter', base: 4, extent: 15);
      addTearDown(ctrl.dispose);
      expect(
        ctrl.formatState.isBlockActive(LdMarkdownBlockFormat.codeBlock),
        isFalse,
      );
    });

    test('block commands still act on lines inside fenced code', () {
      final ctrl = _controller('```\nfoo\n```', base: 4);
      addTearDown(ctrl.dispose);

      ctrl.toggleBulletList();

      expect(ctrl.text, '```\n- foo\n```');
    });
  });

  group('LdMarkdownEditingController — toggleCodeBlock', () {
    test('wraps touched lines in balanced triple-backtick fences', () {
      final ctrl = _controller('foo', base: 1);
      addTearDown(ctrl.dispose);

      ctrl.toggleCodeBlock();

      expect(ctrl.text, '```\nfoo\n```');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 5));
      expect(
        ctrl.formatState.isBlockActive(LdMarkdownBlockFormat.codeBlock),
        isTrue,
      );
    });

    test('wraps the lines touched by a multi-line selection in place', () {
      final ctrl = _controller('before\none\ntwo\nafter', base: 8, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleCodeBlock();

      expect(ctrl.text, 'before\n```\none\ntwo\n```\nafter');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'ne\ntw',
      );
    });

    test('unwraps the enclosing fence when toggled from inside', () {
      final ctrl = _controller(
        'before\n```\nfoo\nbar\n```\nafter',
        base: 15,
        extent: 18,
      );
      addTearDown(ctrl.dispose);

      ctrl.toggleCodeBlock();

      expect(ctrl.text, 'before\nfoo\nbar\nafter');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'bar',
      );
    });

    test('unwraps a fence selected across multiple content lines', () {
      final ctrl = _controller('```\nfoo\nbar\n```', base: 4, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.toggleCodeBlock();

      expect(ctrl.text, 'foo\nbar');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'foo\nbar',
      );
    });

    final partialOverlapCases = <({String name, TextSelection selection})>[
      (
        name: 'starting outside and ending inside a fence',
        selection: const TextSelection(baseOffset: 0, extentOffset: 9),
      ),
      (
        name: 'starting inside and ending outside a fence',
        selection: const TextSelection(baseOffset: 6, extentOffset: 16),
      ),
      (
        name: 'spanning across a fence into plain text',
        selection: const TextSelection(baseOffset: 0, extentOffset: 16),
      ),
    ];

    for (final scenario in partialOverlapCases) {
      test('no-ops on partial fence overlap (${scenario.name})', () {
        const source = 'a\n```\ncode\n```\nb';
        final ctrl = LdMarkdownEditingController(text: source)
          ..selection = scenario.selection;
        addTearDown(ctrl.dispose);
        var notifications = 0;
        var changes = 0;
        ctrl.addListener(() => notifications++);
        ctrl.onChanged = (_) => changes++;

        ctrl.toggleCodeBlock();

        expect(ctrl.text, source);
        expect(ctrl.selection, scenario.selection);
        expect(notifications, 0);
        expect(changes, 0);
      });
    }
  });

  group('LdMarkdownEditingController — insertLink and insertImage', () {
    test('insertLink inserts [label](url) at the caret', () {
      final ctrl = _controller('hello', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.insertLink('https://example.com', 'Example');

      expect(ctrl.text, 'hello[Example](https://example.com)');
      expect(ctrl.selection, TextSelection.collapsed(offset: ctrl.text.length));
    });

    test('insertLink replaces the selected text', () {
      final ctrl = _controller('hello world', base: 6, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.insertLink('https://example.com', 'there');

      expect(ctrl.text, 'hello [there](https://example.com)');
    });

    test('insertImage inserts ![alt](src) at the caret', () {
      final ctrl = _controller('hello', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.insertImage('https://example.com/a.png', 'A picture');

      expect(ctrl.text, 'hello![A picture](https://example.com/a.png)');
      expect(ctrl.selection, TextSelection.collapsed(offset: ctrl.text.length));
    });

    test('link and image inserts no-op on empty url or src', () {
      final ctrl = _controller('hello', base: 5);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.insertLink('  ', 'Example');
      ctrl.insertImage('', 'Alt');

      expect(ctrl.text, 'hello');
      expect(notifications, 0);
    });
  });

  group('LdMarkdownEditingController — insertTable', () {
    test('inserts a GFM table with header, separator, and empty rows', () {
      final ctrl = _controller('', base: 0);
      addTearDown(ctrl.dispose);

      ctrl.insertTable(2, 2);

      expect(
        ctrl.text,
        '|  |  |\n'
        '| --- | --- |\n'
        '|  |  |',
      );
      expect(ctrl.selection, const TextSelection.collapsed(offset: 2));
      expect(ctrl.formatState.heading, LdMarkdownHeadingState.none);
    });

    test('insertTable supports requested rows and columns', () {
      final ctrl = _controller('', base: 0);
      addTearDown(ctrl.dispose);

      ctrl.insertTable(3, 3);

      expect(
        ctrl.text,
        '|  |  |  |\n'
        '| --- | --- | --- |\n'
        '|  |  |  |\n'
        '|  |  |  |',
      );
    });

    test('insertTable places the table as its own block', () {
      final ctrl = _controller('hello\nworld', base: 6);
      addTearDown(ctrl.dispose);

      ctrl.insertTable(2, 1);

      expect(
        ctrl.text,
        'hello\n\n'
        '|  |\n'
        '| --- |\n'
        '|  |\n\n'
        'world',
      );
      expect(
        ctrl.selection,
        const TextSelection.collapsed(offset: 'hello\n\n| '.length),
      );
    });

    test('insertTable no-ops for non-positive rows or columns', () {
      final ctrl = _controller('', base: 0);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.insertTable(0, 2);
      ctrl.insertTable(2, 0);
      ctrl.insertTable(-1, 2);

      expect(ctrl.text, '');
      expect(notifications, 0);
    });
  });

  group('LdMarkdownEditingController — insertHorizontalRule', () {
    test('inserts --- into an empty document', () {
      final ctrl = _controller('', base: 0);
      addTearDown(ctrl.dispose);

      ctrl.insertHorizontalRule();

      expect(ctrl.text, '---');
      expect(ctrl.selection, TextSelection.collapsed(offset: ctrl.text.length));
    });

    test('inserts --- as its own block after existing text', () {
      final ctrl = _controller('hello', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.insertHorizontalRule();

      expect(ctrl.text, 'hello\n\n---');
    });

    test('inserts --- as its own block between lines', () {
      final ctrl = _controller('hello\nworld', base: 6);
      addTearDown(ctrl.dispose);

      ctrl.insertHorizontalRule();

      expect(ctrl.text, 'hello\n\n---\n\nworld');
    });

    test('does not merge --- into adjacent paragraph text', () {
      final ctrl = _controller('hello world', base: 6);
      addTearDown(ctrl.dispose);

      ctrl.insertHorizontalRule();

      expect(ctrl.text, 'hello \n\n---\n\nworld');
      final lines = ctrl.text.split('\n');
      expect(lines, contains('---'));
    });
  });

  group('LdMarkdownEditingController — insertFootnote', () {
    test(
      'inserts reference and appends definition with caret after prefix',
      () {
        final ctrl = _controller('', base: 0);
        addTearDown(ctrl.dispose);

        ctrl.insertFootnote('1');

        expect(ctrl.text, '[^1]\n\n[^1]: ');
        expect(
          ctrl.selection,
          TextSelection.collapsed(offset: ctrl.text.length),
        );
      },
    );

    test(
      'inserts reference at caret and separates definition by blank line',
      () {
        final ctrl = _controller('hello', base: 5);
        addTearDown(ctrl.dispose);

        ctrl.insertFootnote('note');

        expect(ctrl.text, 'hello[^note]\n\n[^note]: ');
        expect(
          ctrl.selection,
          TextSelection.collapsed(offset: ctrl.text.length),
        );
      },
    );

    test('replaces selection with the footnote reference', () {
      final ctrl = _controller('hello world', base: 6, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.insertFootnote('1');

      expect(ctrl.text, 'hello [^1]\n\n[^1]: ');
    });

    test('normalizes trailing newlines before appending definition', () {
      final ctrl = _controller('hello\n', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.insertFootnote('1');

      expect(ctrl.text, 'hello[^1]\n\n[^1]: ');
    });

    test('insertFootnote no-ops for invalid labels', () {
      final ctrl = _controller('hello', base: 5);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.insertFootnote('');
      ctrl.insertFootnote('bad label');
      ctrl.insertFootnote('bad]');

      expect(ctrl.text, 'hello');
      expect(notifications, 0);
    });

    test('insertFootnote no-ops when label is already used', () {
      final ctrl = _controller('hello[^1]\n\n[^note]: note', base: 5);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.insertFootnote('1');
      ctrl.insertFootnote('NOTE');

      expect(ctrl.text, 'hello[^1]\n\n[^note]: note');
      expect(notifications, 0);
    });

    test('insertFootnote ignores labels inside code spans and fences', () {
      final inline = _controller('hello `[^note]: example`', base: 5);
      addTearDown(inline.dispose);

      inline.insertFootnote('note');

      expect(inline.text, 'hello[^note] `[^note]: example`\n\n[^note]: ');

      final fenced = _controller('hello\n\n```\n[^1]: fenced\n```', base: 5);
      addTearDown(fenced.dispose);

      fenced.insertFootnote('1');

      expect(fenced.text, 'hello[^1]\n\n```\n[^1]: fenced\n```\n\n[^1]: ');
    });
  });

  group('LdMarkdownEditingController — block and insert command contract', () {
    final commands =
        <
          ({
            String name,
            TextSelection selection,
            void Function(LdMarkdownEditingController) invoke,
            String expected,
          })
        >[
          (
            name: 'setHeading',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            invoke: (c) => c.setHeading(1),
            expected: '# hello',
          ),
          (
            name: 'toggleBulletList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleBulletList(),
            expected: '- hello',
          ),
          (
            name: 'toggleOrderedList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleOrderedList(),
            expected: '1. hello',
          ),
          (
            name: 'toggleTaskList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleTaskList(),
            expected: '- [ ] hello',
          ),
          (
            name: 'toggleBlockquote',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleBlockquote(),
            expected: '> hello',
          ),
          (
            name: 'toggleCodeBlock',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            invoke: (c) => c.toggleCodeBlock(),
            expected: '```\nhello\n```',
          ),
          (
            name: 'insertLink',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertLink('https://example.com', 'Link'),
            expected: 'hello[Link](https://example.com)',
          ),
          (
            name: 'insertImage',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertImage('https://example.com/a.png', 'Alt'),
            expected: 'hello![Alt](https://example.com/a.png)',
          ),
          (
            name: 'insertTable',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertTable(2, 2),
            expected:
                'hello\n\n'
                '|  |  |\n'
                '| --- | --- |\n'
                '|  |  |',
          ),
          (
            name: 'insertHorizontalRule',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertHorizontalRule(),
            expected: 'hello\n\n---',
          ),
          (
            name: 'insertFootnote',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertFootnote('1'),
            expected: 'hello[^1]\n\n[^1]: ',
          ),
        ];

    for (final command in commands) {
      test('${command.name} performs exactly one value mutation', () {
        final ctrl = LdMarkdownEditingController(text: 'hello');
        addTearDown(ctrl.dispose);
        ctrl.selection = command.selection;
        final updates = <TextEditingValue>[];
        ctrl.addListener(() => updates.add(ctrl.value));

        command.invoke(ctrl);

        expect(ctrl.text, command.expected);
        expect(updates, hasLength(1));
        expect(ctrl.value.composing, TextRange.empty);
      });

      test('${command.name} is a no-op on an invalid selection', () {
        final ctrl = LdMarkdownEditingController(text: 'hello');
        addTearDown(ctrl.dispose);
        ctrl.value = const TextEditingValue(
          text: 'hello',
          selection: TextSelection(baseOffset: -1, extentOffset: -1),
        );
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        command.invoke(ctrl);

        expect(ctrl.text, 'hello');
        expect(notifications, 0);
      });

      test('${command.name} is a no-op with an out-of-range selection', () {
        final ctrl = LdMarkdownEditingController(text: 'hello');
        addTearDown(ctrl.dispose);
        ctrl.value = const TextEditingValue(
          text: 'hello',
          selection: TextSelection(baseOffset: 10, extentOffset: 12),
        );
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        command.invoke(ctrl);

        expect(ctrl.text, 'hello');
        expect(notifications, 0);
      });

      test('${command.name} is a no-op during active composition', () {
        final ctrl = LdMarkdownEditingController(text: 'hello');
        addTearDown(ctrl.dispose);
        final composingValue = TextEditingValue(
          text: 'hello',
          selection: command.selection,
          composing: const TextRange(start: 0, end: 5),
        );
        ctrl.value = composingValue;
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        command.invoke(ctrl);

        expect(ctrl.value, composingValue);
        expect(notifications, 0);
      });
    }
  });

  group('LdMarkdownEditor — block and insert command contract', () {
    final commands =
        <
          ({
            String name,
            TextSelection selection,
            void Function(LdMarkdownEditingController) invoke,
            String expected,
          })
        >[
          (
            name: 'setHeading',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            invoke: (c) => c.setHeading(2),
            expected: '## hello',
          ),
          (
            name: 'toggleBulletList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleBulletList(),
            expected: '- hello',
          ),
          (
            name: 'toggleOrderedList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleOrderedList(),
            expected: '1. hello',
          ),
          (
            name: 'toggleTaskList',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleTaskList(),
            expected: '- [ ] hello',
          ),
          (
            name: 'toggleBlockquote',
            selection: const TextSelection.collapsed(offset: 0),
            invoke: (c) => c.toggleBlockquote(),
            expected: '> hello',
          ),
          (
            name: 'toggleCodeBlock',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            invoke: (c) => c.toggleCodeBlock(),
            expected: '```\nhello\n```',
          ),
          (
            name: 'insertLink',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertLink('https://example.com', 'Link'),
            expected: 'hello[Link](https://example.com)',
          ),
          (
            name: 'insertImage',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertImage('https://example.com/a.png', 'Alt'),
            expected: 'hello![Alt](https://example.com/a.png)',
          ),
          (
            name: 'insertTable',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertTable(2, 2),
            expected:
                'hello\n\n'
                '|  |  |\n'
                '| --- | --- |\n'
                '|  |  |',
          ),
          (
            name: 'insertHorizontalRule',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertHorizontalRule(),
            expected: 'hello\n\n---',
          ),
          (
            name: 'insertFootnote',
            selection: const TextSelection.collapsed(offset: 5),
            invoke: (c) => c.insertFootnote('1'),
            expected: 'hello[^1]\n\n[^1]: ',
          ),
        ];

    testWidgets(
      'every command fires onChanged once, records one undo step, and '
      'preserves focus',
      (tester) async {
        for (final command in commands) {
          final undoController = UndoHistoryController();
          addTearDown(undoController.dispose);
          final controller = LdMarkdownEditingController(text: 'hello');
          addTearDown(controller.dispose);
          final focusNode = FocusNode();
          addTearDown(focusNode.dispose);
          final changes = <String>[];

          await tester.pumpWidget(
            _withTheme(
              LdMarkdownEditor(
                key: ValueKey(command.name),
                controller: controller,
                focusNode: focusNode,
                undoController: undoController,
                onChanged: changes.add,
              ),
            ),
          );
          focusNode.requestFocus();
          await tester.pump();
          controller.selection = command.selection;
          await tester.pump();
          changes.clear();
          await tester.pump(const Duration(milliseconds: 700));

          command.invoke(controller);
          await tester.pump(const Duration(milliseconds: 700));

          expect(controller.text, command.expected, reason: command.name);
          expect(changes, [command.expected], reason: command.name);
          expect(focusNode.hasFocus, isTrue, reason: command.name);
          expect(undoController.value.canUndo, isTrue, reason: command.name);

          undoController.undo();
          await tester.pump();
          expect(controller.text, 'hello', reason: '${command.name} undo');
          expect(focusNode.hasFocus, isTrue, reason: command.name);

          undoController.redo();
          await tester.pump();
          expect(
            controller.text,
            command.expected,
            reason: '${command.name} redo',
          );
        }
      },
    );
  });
}
