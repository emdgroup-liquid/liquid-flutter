import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:material_ui/material_ui.dart';

Widget _withTheme(Widget child, {LdPlatform? platform}) {
  ldDisableAnimations = true;
  final theme = LdTheme();
  if (platform != null) theme.platform = platform;
  return LdThemeProvider(
    theme: theme,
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

class _SpyController extends LdMarkdownEditingController {
  _SpyController({super.text});

  final List<String> calls = <String>[];

  @override
  void toggleBold() {
    calls.add('bold');
    super.toggleBold();
  }

  @override
  void toggleItalic() {
    calls.add('italic');
    super.toggleItalic();
  }

  @override
  void toggleStrikethrough() {
    calls.add('strikethrough');
    super.toggleStrikethrough();
  }

  @override
  void toggleInlineCode() {
    calls.add('inlineCode');
    super.toggleInlineCode();
  }

  @override
  void indent() {
    calls.add('indent');
    super.indent();
  }

  @override
  void unindent() {
    calls.add('unindent');
    super.unindent();
  }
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
  group('LdMarkdownEditingController — inline toggle commands', () {
    final wrapCases =
        <
          ({
            String name,
            String marker,
            void Function(LdMarkdownEditingController) invoke,
          })
        >[
          (name: 'bold', marker: '**', invoke: (c) => c.toggleBold()),
          (name: 'italic', marker: '*', invoke: (c) => c.toggleItalic()),
          (
            name: 'strikethrough',
            marker: '~~',
            invoke: (c) => c.toggleStrikethrough(),
          ),
          (
            name: 'inline code',
            marker: '`',
            invoke: (c) => c.toggleInlineCode(),
          ),
        ];

    for (final wrap in wrapCases) {
      test('${wrap.name} wraps the exact selection and preserves it', () {
        final ctrl = _controller('hello world', base: 3, extent: 8);
        addTearDown(ctrl.dispose);

        wrap.invoke(ctrl);

        expect(ctrl.text, 'hel${wrap.marker}lo wo${wrap.marker}rld');
        final selection = ctrl.selection;
        expect(ctrl.text.substring(selection.start, selection.end), 'lo wo');
      });
    }

    test('toggling on preserves a backward selection direction', () {
      final ctrl = _controller('hello world', base: 8, extent: 3);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'hel**lo wo**rld');
      expect(ctrl.selection.baseOffset, 10);
      expect(ctrl.selection.extentOffset, 5);
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'lo wo',
      );
    });

    test(
      'toggling off expands a partial overlap and preserves the selection',
      () {
        final ctrl = _controller('say **hello** world', base: 5, extent: 9);
        addTearDown(ctrl.dispose);
        expect(ctrl.text.substring(5, 9), '*hel');

        ctrl.toggleBold();

        expect(ctrl.text, 'say hello world');
        final selection = ctrl.selection;
        expect(ctrl.text.substring(selection.start, selection.end), 'hel');
      },
    );

    test('toggling off unwraps an exact content selection', () {
      final ctrl = _controller('say **hello** world', base: 6, extent: 11);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'say hello world');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'hello');
    });

    test('toggling off unwraps a selection covering the whole span', () {
      final ctrl = _controller('say **hello** world', base: 4, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'say hello world');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'hello');
    });

    test(
      'toggling off removes nested bold markers and keeps italic markers',
      () {
        final ctrl = _controller('**bold *italic* text**', base: 8, extent: 14);
        addTearDown(ctrl.dispose);
        expect(ctrl.text.substring(8, 14), 'italic');

        ctrl.toggleBold();

        expect(ctrl.text, 'bold *italic* text');
        final selection = ctrl.selection;
        expect(ctrl.text.substring(selection.start, selection.end), 'italic');
      },
    );

    test(
      'toggling off removes inner italic markers and keeps bold markers',
      () {
        final ctrl = _controller('**bold *italic* text**', base: 8, extent: 14);
        addTearDown(ctrl.dispose);

        ctrl.toggleItalic();

        expect(ctrl.text, '**bold italic text**');
        final selection = ctrl.selection;
        expect(ctrl.text.substring(selection.start, selection.end), 'italic');
      },
    );

    test('toggling off bold inside a triple-marker span leaves italic', () {
      final ctrl = _controller('***both***', base: 3, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, '*both*');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'both');
    });

    test('toggling off italic inside a triple-marker span leaves bold', () {
      final ctrl = _controller('***both***', base: 3, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleItalic();

      expect(ctrl.text, '**both**');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'both');
    });

    test('toggling off removes all intersecting spans of the same format', () {
      final ctrl = _controller('**a** x **b**', base: 0, extent: 13);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'a x b');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'a x b');
    });

    test('toggling off supports underscore markers', () {
      final ctrl = _controller('__bold__', base: 2, extent: 6);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'bold');
    });

    test('toggling off strikethrough and inline code', () {
      final strike = _controller('a ~~del~~ b', base: 2, extent: 9);
      addTearDown(strike.dispose);
      strike.toggleStrikethrough();
      expect(strike.text, 'a del b');

      final code = _controller('a `code` b', base: 2, extent: 8);
      addTearDown(code.dispose);
      code.toggleInlineCode();
      expect(code.text, 'a code b');
    });

    test('toggling on wraps a multi-line selection exactly', () {
      final ctrl = _controller('one\ntwo', base: 1, extent: 6);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'o**ne\ntw**o');
    });

    for (final wrap in wrapCases) {
      test('${wrap.name} toggles a multi-line span on and off', () {
        final ctrl = _controller('one\ntwo', base: 1, extent: 6);
        addTearDown(ctrl.dispose);

        wrap.invoke(ctrl);
        expect(ctrl.text, 'o${wrap.marker}ne\ntw${wrap.marker}o');

        wrap.invoke(ctrl);
        expect(ctrl.text, 'one\ntwo');
        final selection = ctrl.selection;
        expect(ctrl.text.substring(selection.start, selection.end), 'ne\ntw');
      });
    }

    for (final wrap in wrapCases) {
      test(
        '${wrap.name} wraps selected text inside fenced code without touching '
        'fences',
        () {
          final ctrl = _controller('```\nfoo\n```', base: 4, extent: 7);
          addTearDown(ctrl.dispose);

          wrap.invoke(ctrl);

          expect(ctrl.text, '```\n${wrap.marker}foo${wrap.marker}\n```');
          expect(
            ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
            'foo',
          );
          expect(ctrl.formatState.codeBlock, isTrue);
        },
      );
    }

    for (final wrap in wrapCases) {
      test(
        '${wrap.name} toggles selected text inside fenced code on and off',
        () {
          final ctrl = _controller('```\nfoo\n```', base: 4, extent: 7);
          addTearDown(ctrl.dispose);

          wrap.invoke(ctrl);

          expect(ctrl.text, '```\n${wrap.marker}foo${wrap.marker}\n```');
          expect(
            ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
            'foo',
          );
          expect(
            ctrl.formatState,
            const LdMarkdownFormatState(codeBlock: true),
          );

          wrap.invoke(ctrl);

          expect(ctrl.text, '```\nfoo\n```');
          expect(
            ctrl.selection,
            const TextSelection(baseOffset: 4, extentOffset: 7),
          );
          expect(
            ctrl.formatState,
            const LdMarkdownFormatState(codeBlock: true),
          );
        },
      );
    }

    test('toggle inside fenced code unwraps existing delimiters', () {
      const source = '```\n**foo**\n```';
      final ctrl = _controller(source, base: 6, extent: 9);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, '```\nfoo\n```');
      expect(
        ctrl.selection,
        const TextSelection(baseOffset: 4, extentOffset: 7),
      );
      expect(ctrl.formatState.bold, isFalse);
      expect(ctrl.formatState.codeBlock, isTrue);
    });

    test('collapsed caret inside fenced delimiters unwraps them', () {
      const source = '```\n**foo**\n```';
      final ctrl = _controller(source, base: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, '```\nfoo\n```');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 5));
      expect(ctrl.formatState.bold, isFalse);
      expect(ctrl.formatState.codeBlock, isTrue);
    });
  });

  group('LdMarkdownEditingController — collapsed caret toggles', () {
    test('unwraps the enclosing span at the caret', () {
      final ctrl = _controller('**hello**', base: 4);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, 'hello');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 2));
    });

    test('unwraps the enclosing italic span at the caret', () {
      final ctrl = _controller('*hello*', base: 4);
      addTearDown(ctrl.dispose);

      ctrl.toggleItalic();

      expect(ctrl.text, 'hello');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 3));
    });

    test('unwraps the enclosing strikethrough span at the caret', () {
      final ctrl = _controller('~~hello~~', base: 4);
      addTearDown(ctrl.dispose);

      ctrl.toggleStrikethrough();

      expect(ctrl.text, 'hello');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 2));
    });

    test('unwraps the enclosing inline code span at the caret', () {
      final ctrl = _controller('`hello`', base: 4);
      addTearDown(ctrl.dispose);

      ctrl.toggleInlineCode();

      expect(ctrl.text, 'hello');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 3));
    });

    test('unwraps the innermost enclosing span when nested', () {
      final ctrl = _controller('**bold *italic* text**', base: 10);
      addTearDown(ctrl.dispose);

      ctrl.toggleItalic();

      expect(ctrl.text, '**bold italic text**');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 9));

      ctrl.toggleBold();

      expect(ctrl.text, 'bold italic text');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 7));
    });

    test('reports and unwraps a multi-line span at the caret', () {
      final ctrl = _controller('**bo\nld**', base: 5);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.toggleBold();

      expect(ctrl.text, 'bo\nld');
      expect(ctrl.selection, const TextSelection.collapsed(offset: 3));
    });

    final collapsedFenceCases =
        <
          ({
            String name,
            String marker,
            void Function(LdMarkdownEditingController) invoke,
          })
        >[
          (name: 'bold', marker: '**', invoke: (c) => c.toggleBold()),
          (name: 'italic', marker: '*', invoke: (c) => c.toggleItalic()),
          (
            name: 'strikethrough',
            marker: '~~',
            invoke: (c) => c.toggleStrikethrough(),
          ),
          (
            name: 'inline code',
            marker: '`',
            invoke: (c) => c.toggleInlineCode(),
          ),
        ];
    for (final wrap in collapsedFenceCases) {
      test('${wrap.name} with collapsed caret inside fenced code inserts empty '
          'delimiters and toggles them back off without touching fences', () {
        final ctrl = _controller('```\nfoo\n```', base: 5);
        addTearDown(ctrl.dispose);

        wrap.invoke(ctrl);

        expect(ctrl.text, '```\nf${wrap.marker}${wrap.marker}oo\n```');
        expect(
          ctrl.selection,
          TextSelection.collapsed(offset: 5 + wrap.marker.length),
        );
        expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

        wrap.invoke(ctrl);

        expect(ctrl.text, '```\nfoo\n```');
        expect(ctrl.selection, const TextSelection.collapsed(offset: 5));
        expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));
      });
    }

    final emptyCases =
        <
          ({
            String name,
            String marker,
            void Function(LdMarkdownEditingController) invoke,
          })
        >[
          (name: 'bold', marker: '****', invoke: (c) => c.toggleBold()),
          (name: 'italic', marker: '**', invoke: (c) => c.toggleItalic()),
          (
            name: 'strikethrough',
            marker: '~~~~',
            invoke: (c) => c.toggleStrikethrough(),
          ),
          (
            name: 'inline code',
            marker: '``',
            invoke: (c) => c.toggleInlineCode(),
          ),
        ];

    for (final empty in emptyCases) {
      test('${empty.name} inserts empty delimiters with caret inside and '
          'toggles them back off', () {
        final ctrl = _controller('hello', base: 2);
        addTearDown(ctrl.dispose);

        empty.invoke(ctrl);

        expect(ctrl.text, 'he${empty.marker}llo');
        expect(
          ctrl.selection,
          TextSelection.collapsed(offset: 2 + empty.marker.length ~/ 2),
        );

        empty.invoke(ctrl);

        expect(ctrl.text, 'hello');
        expect(ctrl.selection, const TextSelection.collapsed(offset: 2));
      });
    }
  });

  group('LdMarkdownEditingController — format state', () {
    test('reports active inline formatting at the caret', () {
      final ctrl = _controller('**bold**', base: 4);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection.collapsed(offset: 0);
      expect(ctrl.formatState, const LdMarkdownFormatState());

      ctrl.selection = const TextSelection.collapsed(offset: 1);
      expect(ctrl.formatState, const LdMarkdownFormatState());

      ctrl.selection = const TextSelection.collapsed(offset: 2);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection.collapsed(offset: 8);
      expect(ctrl.formatState, const LdMarkdownFormatState());
    });

    test('reports multiple nested formats at once', () {
      final ctrl = _controller('***both***', base: 4);
      addTearDown(ctrl.dispose);
      expect(
        ctrl.formatState,
        const LdMarkdownFormatState(bold: true, italic: true),
      );
    });

    test('reports each inline format inside its span', () {
      final strike = _controller('~~del~~', base: 4);
      addTearDown(strike.dispose);
      expect(
        strike.formatState,
        const LdMarkdownFormatState(strikethrough: true),
      );

      final code = _controller('`code`', base: 3);
      addTearDown(code.dispose);
      expect(code.formatState, const LdMarkdownFormatState(inlineCode: true));
    });

    test('does not treat markers inside inline code as bold', () {
      final ctrl = _controller('`**not bold**`', base: 6);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(inlineCode: true));
    });

    test('reports active inline formatting for selections', () {
      final ctrl = _controller('say **hello** world', base: 6, extent: 11);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection(baseOffset: 4, extentOffset: 13);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection(baseOffset: 5, extentOffset: 9);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      expect(ctrl.formatState, const LdMarkdownFormatState());
    });

    test('reports active inline formatting across line breaks', () {
      final ctrl = _controller('o**ne\ntw**o', base: 3, extent: 8);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection.collapsed(offset: 5);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection(baseOffset: 4, extentOffset: 7);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));

      ctrl.selection = const TextSelection.collapsed(offset: 0);
      expect(ctrl.formatState, const LdMarkdownFormatState());
    });

    test('reports active formatting for empty delimiters at the caret', () {
      final ctrl = _controller('he****llo', base: 4);
      addTearDown(ctrl.dispose);
      expect(ctrl.formatState, const LdMarkdownFormatState(bold: true));
    });

    test('treats fenced code content as source for format state', () {
      const fenced = 'before\n```\n**bold** `code` ~~strike~~\n```\nafter';
      final ctrl = LdMarkdownEditingController(text: fenced);
      addTearDown(ctrl.dispose);

      final boldStart = fenced.indexOf('**bold**');
      ctrl.selection = TextSelection.collapsed(offset: boldStart + 3);
      expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

      final codeStart = fenced.indexOf('`code`');
      ctrl.selection = TextSelection.collapsed(offset: codeStart + 2);
      expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

      ctrl.selection = TextSelection(
        baseOffset: boldStart,
        extentOffset: boldStart + '**bold**'.length,
      );
      expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

      ctrl.selection = TextSelection.collapsed(offset: fenced.length - 1);
      expect(ctrl.formatState, const LdMarkdownFormatState());
    });

    test('commands still act on selected text inside fenced code', () {
      final ctrl = _controller('```\nfoo\n```', base: 4, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.toggleBold();

      expect(ctrl.text, '```\n**foo**\n```');
      expect(
        ctrl.text.substring(ctrl.selection.start, ctrl.selection.end),
        'foo',
      );
    });

    test('does not pair italic delimiters across blank lines', () {
      final ctrl = _controller('foo*bar\n\nbaz*qux', base: 5);
      addTearDown(ctrl.dispose);

      expect(ctrl.formatState, const LdMarkdownFormatState());

      ctrl.toggleItalic();

      expect(ctrl.text, 'foo*b**ar\n\nbaz*qux');
    });

    test('does not pair bold delimiters across blank lines', () {
      final ctrl = _controller('**one\n\ntwo**', base: 4);
      addTearDown(ctrl.dispose);

      expect(ctrl.formatState, const LdMarkdownFormatState());

      ctrl.toggleBold();

      expect(ctrl.text, '**on****e\n\ntwo**');
    });

    test(
      'does not pair delimiters across fenced code and ignores fence selection',
      () {
        const source = '**start\n```\ncode\n```\nend**';
        final ctrl = LdMarkdownEditingController(text: source);
        addTearDown(ctrl.dispose);
        final codeStart = source.indexOf('code');

        ctrl.selection = TextSelection(
          baseOffset: codeStart,
          extentOffset: codeStart + 'code'.length,
        );
        expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

        ctrl.selection = TextSelection.collapsed(offset: codeStart + 2);
        expect(ctrl.formatState, const LdMarkdownFormatState(codeBlock: true));

        final startCaret = source.indexOf('start') + 1;
        ctrl.selection = TextSelection.collapsed(offset: startCaret);
        expect(ctrl.formatState, const LdMarkdownFormatState());

        final endCaret = source.indexOf('end') + 1;
        ctrl.selection = TextSelection.collapsed(offset: endCaret);
        expect(ctrl.formatState, const LdMarkdownFormatState());
      },
    );
  });

  group('LdMarkdownEditingController — indent and unindent', () {
    test('indent applies to every line touched by the selection', () {
      final ctrl = _controller('one\ntwo\nthree', base: 1, extent: 7);
      addTearDown(ctrl.dispose);

      ctrl.indent();

      expect(ctrl.text, '  one\n  two\nthree');
    });

    test('indent with a collapsed caret indents only its line', () {
      final ctrl = _controller('one\ntwo\nthree', base: 5);
      addTearDown(ctrl.dispose);

      ctrl.indent();

      expect(ctrl.text, 'one\n  two\nthree');
    });

    test('unindent removes two spaces or one tab from touched lines', () {
      final ctrl = _controller('  one\n\ttwo\nthree', base: 2, extent: 9);
      addTearDown(ctrl.dispose);

      ctrl.unindent();

      expect(ctrl.text, 'one\ntwo\nthree');
      final selection = ctrl.selection;
      expect(ctrl.text.substring(selection.start, selection.end), 'one\ntw');
    });

    test('unindent is a no-op when touched lines have no indentation', () {
      final ctrl = _controller('one\ntwo', base: 0, extent: 7);
      addTearDown(ctrl.dispose);
      var notifications = 0;
      ctrl.addListener(() => notifications++);

      ctrl.unindent();

      expect(ctrl.text, 'one\ntwo');
      expect(notifications, 0);
    });
  });

  group('LdMarkdownEditingController — command contract', () {
    final commands =
        <
          ({
            String name,
            String source,
            TextSelection selection,
            String expected,
            void Function(LdMarkdownEditingController) invoke,
          })
        >[
          (
            name: 'toggleBold',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '**hello**',
            invoke: (c) => c.toggleBold(),
          ),
          (
            name: 'toggleItalic',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '*hello*',
            invoke: (c) => c.toggleItalic(),
          ),
          (
            name: 'toggleStrikethrough',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '~~hello~~',
            invoke: (c) => c.toggleStrikethrough(),
          ),
          (
            name: 'toggleInlineCode',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '`hello`',
            invoke: (c) => c.toggleInlineCode(),
          ),
          (
            name: 'indent',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '  hello',
            invoke: (c) => c.indent(),
          ),
          (
            name: 'unindent',
            source: '  hello',
            selection: const TextSelection.collapsed(offset: 2),
            expected: 'hello',
            invoke: (c) => c.unindent(),
          ),
        ];

    for (final command in commands) {
      test('${command.name} performs exactly one value mutation', () {
        final ctrl = LdMarkdownEditingController(text: command.source);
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
        final ctrl = LdMarkdownEditingController(text: command.source);
        addTearDown(ctrl.dispose);
        ctrl.value = TextEditingValue(
          text: command.source,
          selection: const TextSelection(baseOffset: -1, extentOffset: -1),
        );
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        command.invoke(ctrl);

        expect(ctrl.text, command.source);
        expect(notifications, 0);
      });

      test('${command.name} is a no-op with an out-of-range selection', () {
        final ctrl = LdMarkdownEditingController(text: command.source);
        addTearDown(ctrl.dispose);
        ctrl.value = TextEditingValue(
          text: command.source,
          selection: TextSelection(
            baseOffset: command.source.length + 5,
            extentOffset: command.source.length + 7,
          ),
        );
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        command.invoke(ctrl);

        expect(ctrl.text, command.source);
        expect(notifications, 0);
      });

      test('${command.name} is a no-op during active composition', () {
        final ctrl = LdMarkdownEditingController(text: command.source);
        addTearDown(ctrl.dispose);
        final composingValue = TextEditingValue(
          text: command.source,
          selection: command.selection,
          composing: TextRange(start: 0, end: command.source.length),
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

  group('LdMarkdownEditor — shared commands and undo contract', () {
    Future<
      ({
        LdMarkdownEditingController controller,
        FocusNode focusNode,
        List<String> changes,
      })
    >
    pumpEditor(
      WidgetTester tester, {
      required String source,
      TextSelection? selection,
      bool spy = false,
      UndoHistoryController? undoController,
      LdPlatform? platform,
    }) async {
      final controller = spy
          ? _SpyController(text: source)
          : LdMarkdownEditingController(text: source);
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: controller,
            focusNode: focusNode,
            undoController: undoController,
            onChanged: changes.add,
          ),
          platform: platform,
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      if (selection != null) {
        controller.selection = selection;
        await tester.pump();
      }
      changes.clear();
      return (controller: controller, focusNode: focusNode, changes: changes);
    }

    testWidgets('forwards the optional UndoHistoryController', (tester) async {
      final undoController = UndoHistoryController();
      addTearDown(undoController.dispose);
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        undoController: undoController,
      );

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.undoController, same(undoController));

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: fixture.controller,
            focusNode: fixture.focusNode,
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).undoController,
        isNull,
      );
    });

    testWidgets('controller command fires onChanged exactly once', (
      tester,
    ) async {
      final commands =
          <
            ({
              String source,
              TextSelection selection,
              void Function(LdMarkdownEditingController) invoke,
              String expected,
            })
          >[
            (
              source: 'hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              invoke: (c) => c.toggleBold(),
              expected: '**hello**',
            ),
            (
              source: 'hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              invoke: (c) => c.toggleItalic(),
              expected: '*hello*',
            ),
            (
              source: 'hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              invoke: (c) => c.toggleStrikethrough(),
              expected: '~~hello~~',
            ),
            (
              source: 'hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              invoke: (c) => c.toggleInlineCode(),
              expected: '`hello`',
            ),
            (
              source: 'hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              invoke: (c) => c.indent(),
              expected: '  hello',
            ),
            (
              source: '  hello',
              selection: const TextSelection(baseOffset: 0, extentOffset: 7),
              invoke: (c) => c.unindent(),
              expected: 'hello',
            ),
          ];

      for (final command in commands) {
        final fixture = await pumpEditor(
          tester,
          source: command.source,
          selection: command.selection,
        );

        command.invoke(fixture.controller);
        await tester.pump();

        expect(fixture.controller.text, command.expected);
        expect(fixture.changes, [command.expected]);
      }
    });

    testWidgets('each command records one undo step and preserves focus', (
      tester,
    ) async {
      final undoController = UndoHistoryController();
      addTearDown(undoController.dispose);
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        undoController: undoController,
      );

      await tester.pump(const Duration(milliseconds: 700));
      expect(fixture.controller.text, 'hello');

      fixture.controller.toggleBold();
      await tester.pump(const Duration(milliseconds: 700));
      expect(fixture.controller.text, '**hello**');
      expect(undoController.value.canUndo, isTrue);
      expect(fixture.focusNode.hasFocus, isTrue);
      expect(
        fixture.controller.text.substring(
          fixture.controller.selection.start,
          fixture.controller.selection.end,
        ),
        'hello',
      );

      undoController.undo();
      await tester.pump();
      expect(fixture.controller.text, 'hello');
      expect(fixture.focusNode.hasFocus, isTrue);

      undoController.redo();
      await tester.pump();
      expect(fixture.controller.text, '**hello**');
    });

    testWidgets('two commands are two separate undo steps', (tester) async {
      final undoController = UndoHistoryController();
      addTearDown(undoController.dispose);
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        undoController: undoController,
      );
      await tester.pump(const Duration(milliseconds: 700));

      fixture.controller.toggleBold();
      await tester.pump(const Duration(milliseconds: 700));
      fixture.controller.toggleItalic();
      await tester.pump(const Duration(milliseconds: 700));
      expect(fixture.controller.text, '***hello***');

      undoController.undo();
      await tester.pump();
      expect(fixture.controller.text, '**hello**');

      undoController.undo();
      await tester.pump();
      expect(fixture.controller.text, 'hello');
    });

    testWidgets(
      'command is immediately undoable without waiting for undo throttle',
      (tester) async {
        final undoController = UndoHistoryController();
        addTearDown(undoController.dispose);
        final fixture = await pumpEditor(
          tester,
          source: 'hello',
          selection: const TextSelection(baseOffset: 0, extentOffset: 5),
          undoController: undoController,
        );

        fixture.controller.toggleBold();

        expect(fixture.controller.text, '**hello**');
        expect(undoController.value.canUndo, isTrue);

        undoController.undo();
        await tester.pump();
        expect(fixture.controller.text, 'hello');
        expect(fixture.focusNode.hasFocus, isTrue);
        expect(undoController.value.canRedo, isTrue);

        await tester.pump(const Duration(milliseconds: 700));
        expect(undoController.value.canUndo, isFalse);
        expect(undoController.value.canRedo, isTrue);

        undoController.redo();
        await tester.pump();
        expect(fixture.controller.text, '**hello**');
        expect(undoController.value.canUndo, isTrue);
      },
    );

    testWidgets(
      'back-to-back commands within milliseconds are separate undo steps',
      (tester) async {
        final undoController = UndoHistoryController();
        addTearDown(undoController.dispose);
        final fixture = await pumpEditor(
          tester,
          source: 'hello',
          selection: const TextSelection(baseOffset: 0, extentOffset: 5),
          undoController: undoController,
        );

        fixture.controller.toggleBold();
        await tester.pump(const Duration(milliseconds: 10));
        fixture.controller.toggleItalic();
        await tester.pump(const Duration(milliseconds: 10));

        expect(fixture.controller.text, '***hello***');
        expect(undoController.value.canUndo, isTrue);

        undoController.undo();
        await tester.pump();
        expect(fixture.controller.text, '**hello**');
        expect(undoController.value.canUndo, isTrue);
        expect(undoController.value.canRedo, isTrue);

        undoController.undo();
        await tester.pump();
        expect(fixture.controller.text, 'hello');
        expect(undoController.value.canUndo, isFalse);
        expect(undoController.value.canRedo, isTrue);

        undoController.redo();
        await tester.pump();
        expect(fixture.controller.text, '**hello**');
        undoController.redo();
        await tester.pump();
        expect(fixture.controller.text, '***hello***');
      },
    );

    testWidgets('active composition makes commands a safe no-op', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
      );
      fixture.controller.value = const TextEditingValue(
        text: 'hello',
        selection: TextSelection(baseOffset: 0, extentOffset: 5),
        composing: TextRange(start: 0, end: 5),
      );
      await tester.pump();

      fixture.controller.toggleBold();
      fixture.controller.indent();
      await tester.pump();

      expect(fixture.controller.text, 'hello');
      expect(
        fixture.controller.value.composing,
        const TextRange(start: 0, end: 5),
      );
      expect(fixture.changes, isEmpty);
      expect(fixture.focusNode.hasFocus, isTrue);
    });

    testWidgets('existing shortcuts route through the shared commands', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        spy: true,
      );
      final spy = fixture.controller as _SpyController;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(spy.calls, ['bold']);
      expect(fixture.controller.text, '**hello**');
      expect(fixture.changes, ['**hello**']);
      expect(fixture.focusNode.hasFocus, isTrue);
      expect(
        fixture.controller.text.substring(
          fixture.controller.selection.start,
          fixture.controller.selection.end,
        ),
        'hello',
      );

      spy.calls.clear();
      fixture.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 9,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyI);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyI);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(spy.calls, ['italic']);

      spy.calls.clear();
      fixture.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: fixture.controller.text.length,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyE);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyE);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(spy.calls, ['inlineCode']);
    });

    testWidgets('Tab and Shift+Tab route through indent and unindent', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection.collapsed(offset: 0),
        spy: true,
      );
      final spy = fixture.controller as _SpyController;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(spy.calls, ['indent']);
      expect(fixture.controller.text, '  hello');

      spy.calls.clear();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(spy.calls, ['unindent']);
      expect(fixture.controller.text, 'hello');
    });

    testWidgets('mobile swipe-to-indent routes through indent and unindent', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        source: '- item',
        selection: const TextSelection.collapsed(offset: 0),
        spy: true,
        platform: LdPlatform.ios,
      );
      final spy = fixture.controller as _SpyController;

      await tester.fling(find.byType(TextField), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(spy.calls, ['indent']);
      expect(fixture.controller.text, '  - item');

      spy.calls.clear();
      await tester.fling(find.byType(TextField), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(spy.calls, ['unindent']);
      expect(fixture.controller.text, '- item');
    });
  });
}
