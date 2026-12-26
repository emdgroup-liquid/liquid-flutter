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

LdMarkdownEditingController _controller(String text, {int? base, int? extent}) {
  final controller = LdMarkdownEditingController(text: text);
  if (base != null) {
    controller.selection = extent == null
        ? TextSelection.collapsed(offset: base)
        : TextSelection(baseOffset: base, extentOffset: extent);
  }
  return controller;
}

Finder _toolbarButton(String label) => find.byWidgetPredicate(
  (widget) => widget is LdMarkdownToolbarButton && widget.label == label,
);

Finder _dialogInput(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(EditableText),
);

String _inputText(WidgetTester tester, String key) =>
    tester.widget<EditableText>(_dialogInput(key)).controller.text;

Finder _dialogButton(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(LdButton));

bool _isDisabled(WidgetTester tester, String label) =>
    tester.widget<LdButton>(_dialogButton(label)).disabled == true;

Future<void> _openDialog(WidgetTester tester, String toolbarLabel) async {
  await tester.tap(_toolbarButton(toolbarLabel));
  await tester.pumpAndSettle();
}

void main() {
  group('LdMarkdownToolbar link dialog', () {
    testWidgets(
      'requires URL, prefills label from selection, and inserts on confirm',
      (tester) async {
        final controller = _controller('hello world', base: 6, extent: 11);
        addTearDown(controller.dispose);
        final changes = <String>[];
        controller.onChanged = changes.add;

        await tester.pumpWidget(
          _withTheme(LdMarkdownToolbar(controller: controller)),
        );
        await tester.pump();

        await _openDialog(tester, 'Link');
        expect(find.text('Insert link'), findsOneWidget);
        expect(_inputText(tester, 'ld-markdown-link-label'), 'world');

        // URL is required: confirm is blocked while empty.
        expect(_isDisabled(tester, 'Insert'), isTrue);
        await tester.tap(find.text('Insert'), warnIfMissed: false);
        await tester.pump();
        expect(controller.text, 'hello world');
        expect(changes, isEmpty);

        await tester.enterText(
          _dialogInput('ld-markdown-link-url'),
          'https://example.com',
        );
        await tester.pump();
        expect(_isDisabled(tester, 'Insert'), isFalse);

        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        expect(find.text('Insert link'), findsNothing);
        expect(controller.text, 'hello [world](https://example.com)');
        expect(
          controller.selection,
          TextSelection.collapsed(offset: controller.text.length),
        );
        expect(changes, ['hello [world](https://example.com)']);
      },
    );

    testWidgets('falls back to URL when label is empty', (tester) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Link');
      expect(_inputText(tester, 'ld-markdown-link-label'), '');

      await tester.enterText(
        _dialogInput('ld-markdown-link-url'),
        'https://example.com',
      );
      await tester.pump();
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(
        controller.text,
        'hello[https://example.com](https://example.com)',
      );
    });

    testWidgets('cancel and barrier dismiss leave the document unchanged', (
      tester,
    ) async {
      final controller = _controller('hello world', base: 6, extent: 11);
      addTearDown(controller.dispose);
      final originalSelection = controller.selection;
      var changes = 0;
      controller.onChanged = (_) => changes++;

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Link');
      await tester.enterText(
        _dialogInput('ld-markdown-link-url'),
        'https://example.com',
      );
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Insert link'), findsNothing);
      expect(controller.text, 'hello world');
      expect(controller.selection, originalSelection);
      expect(changes, 0);

      await _openDialog(tester, 'Link');
      await tester.enterText(
        _dialogInput('ld-markdown-link-url'),
        'https://example.com',
      );
      await tester.pump();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.text('Insert link'), findsNothing);
      expect(controller.text, 'hello world');
      expect(controller.selection, originalSelection);
      expect(changes, 0);
    });
  });

  group('LdMarkdownToolbar image dialog', () {
    testWidgets('requires a URL, accepts alt text, and inserts on confirm', (
      tester,
    ) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);
      final changes = <String>[];
      controller.onChanged = changes.add;

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Image');
      expect(find.text('Insert image'), findsOneWidget);
      expect(_inputText(tester, 'ld-markdown-image-alt'), '');

      expect(_isDisabled(tester, 'Insert'), isTrue);
      await tester.tap(find.text('Insert'), warnIfMissed: false);
      await tester.pump();
      expect(controller.text, 'hello');

      await tester.enterText(
        _dialogInput('ld-markdown-image-url'),
        'https://example.com/a.png',
      );
      await tester.enterText(
        _dialogInput('ld-markdown-image-alt'),
        'A picture',
      );
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isFalse);

      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(find.text('Insert image'), findsNothing);
      expect(controller.text, 'hello![A picture](https://example.com/a.png)');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );
      expect(changes, ['hello![A picture](https://example.com/a.png)']);
    });

    testWidgets('allows empty alt text', (tester) async {
      final controller = _controller('', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Image');
      await tester.enterText(
        _dialogInput('ld-markdown-image-url'),
        'https://example.com/a.png',
      );
      await tester.pump();
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(controller.text, '![](https://example.com/a.png)');
    });

    testWidgets('cancel leaves the document unchanged', (tester) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Image');
      await tester.enterText(
        _dialogInput('ld-markdown-image-url'),
        'https://example.com/a.png',
      );
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(controller.text, 'hello');
      expect(controller.selection, const TextSelection.collapsed(offset: 5));
    });
  });

  group('LdMarkdownToolbar table dialog', () {
    testWidgets('defaults to 2x2 and inserts header, separator, and rows', (
      tester,
    ) async {
      final controller = _controller('', base: 0);
      addTearDown(controller.dispose);
      final changes = <String>[];
      controller.onChanged = changes.add;

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Table');
      expect(find.text('Insert table'), findsOneWidget);
      expect(
        tester
            .widget<LdSelect<int>>(
              find.byKey(const Key('ld-markdown-table-rows')),
            )
            .value,
        2,
      );
      expect(
        tester
            .widget<LdSelect<int>>(
              find.byKey(const Key('ld-markdown-table-columns')),
            )
            .value,
        2,
      );
      expect(_isDisabled(tester, 'Insert'), isFalse);

      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(find.text('Insert table'), findsNothing);
      expect(
        controller.text,
        '|  |  |\n'
        '| --- | --- |\n'
        '|  |  |',
      );
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );
      expect(changes, [controller.text]);
    });

    testWidgets('lets the author pick rows and columns', (tester) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Table');
      await tester.tap(find.byKey(const Key('ld-markdown-table-rows')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ld-markdown-table-rows-3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ld-markdown-table-columns')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ld-markdown-table-columns-4')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(
        controller.text,
        'hello\n\n'
        '|  |  |  |  |\n'
        '| --- | --- | --- | --- |\n'
        '|  |  |  |  |\n'
        '|  |  |  |  |',
      );
    });

    testWidgets('cancel leaves the document unchanged', (tester) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Table');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(controller.text, 'hello');
      expect(controller.selection, const TextSelection.collapsed(offset: 5));
    });
  });

  group('LdMarkdownToolbar footnote dialog', () {
    testWidgets(
      'prefills the next unused numeric label and inserts ref and def',
      (tester) async {
        final controller = _controller('hello', base: 5);
        addTearDown(controller.dispose);
        final changes = <String>[];
        controller.onChanged = changes.add;

        await tester.pumpWidget(
          _withTheme(LdMarkdownToolbar(controller: controller)),
        );
        await tester.pump();

        await _openDialog(tester, 'Footnote');
        expect(find.text('Insert footnote'), findsOneWidget);
        expect(
          find.textContaining('Inserts a [^label] reference at the cursor'),
          findsOneWidget,
        );
        expect(_inputText(tester, 'ld-markdown-footnote-label'), '1');

        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        expect(find.text('Insert footnote'), findsNothing);
        expect(controller.text, 'hello[^1]\n\n[^1]: ');
        expect(
          controller.selection,
          TextSelection.collapsed(offset: controller.text.length),
        );
        expect(changes, ['hello[^1]\n\n[^1]: ']);
      },
    );

    testWidgets('skips already used numeric labels and allows editing', (
      tester,
    ) async {
      final controller = _controller('hello\n\n[^1]: one', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      expect(_inputText(tester, 'ld-markdown-footnote-label'), '2');

      await tester.enterText(
        _dialogInput('ld-markdown-footnote-label'),
        'note',
      );
      await tester.pump();
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(controller.text, 'hello[^note]\n\n[^1]: one\n\n[^note]: ');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );
    });

    testWidgets('ignores non-numeric labels when finding the next label', (
      tester,
    ) async {
      final controller = _controller('hello\n\n[^note]: one', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      expect(_inputText(tester, 'ld-markdown-footnote-label'), '1');
    });

    testWidgets(
      'prefills a label above rendered non-numeric footnotes and inserts it',
      (tester) async {
        final controller = _controller(
          'hello\n\n[^1] and [^bignote]\n\n[^1]: one\n\n[^bignote]: two',
          base: 5,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _withTheme(LdMarkdownToolbar(controller: controller)),
        );
        await tester.pump();

        await _openDialog(tester, 'Footnote');
        expect(_inputText(tester, 'ld-markdown-footnote-label'), '3');

        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        expect(
          controller.text,
          'hello[^3]\n\n[^1] and [^bignote]\n\n[^1]: one\n\n[^bignote]: two\n\n[^3]: ',
        );
      },
    );

    testWidgets('rejects a label that is already used', (tester) async {
      final controller = _controller('hello\n\n[^note]: one', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      await tester.enterText(
        _dialogInput('ld-markdown-footnote-label'),
        'NOTE',
      );
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isTrue);
      expect(find.textContaining('already used'), findsOneWidget);

      await tester.tap(find.text('Insert'), warnIfMissed: false);
      await tester.pump();
      expect(controller.text, 'hello\n\n[^note]: one');

      await tester.enterText(_dialogInput('ld-markdown-footnote-label'), '2');
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isFalse);
      expect(find.textContaining('already used'), findsNothing);
    });

    testWidgets('ignores labels in inline code and fenced code blocks', (
      tester,
    ) async {
      final controller = _controller(
        'hello `[^label]: example`\n\n```\n[^note]: fenced\n```',
        base: 5,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      expect(_inputText(tester, 'ld-markdown-footnote-label'), '1');
      await tester.enterText(
        _dialogInput('ld-markdown-footnote-label'),
        'label',
      );
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isFalse);
      expect(find.textContaining('already used'), findsNothing);
    });

    testWidgets('counts whitespace-padded references for the next label', (
      tester,
    ) async {
      final controller = _controller('hello\n\n[^ 1 ]\n\n[^1]: one', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      expect(_inputText(tester, 'ld-markdown-footnote-label'), '2');
    });

    testWidgets('required label validation blocks confirmation', (
      tester,
    ) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      await tester.enterText(_dialogInput('ld-markdown-footnote-label'), '   ');
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isTrue);

      await tester.enterText(
        _dialogInput('ld-markdown-footnote-label'),
        'bad label',
      );
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isTrue);

      await tester.tap(find.text('Insert'), warnIfMissed: false);
      await tester.pump();
      expect(controller.text, 'hello');

      await tester.enterText(_dialogInput('ld-markdown-footnote-label'), 'ok');
      await tester.pump();
      expect(_isDisabled(tester, 'Insert'), isFalse);
    });

    testWidgets('cancel leaves the document unchanged', (tester) async {
      final controller = _controller('hello', base: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      await _openDialog(tester, 'Footnote');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(controller.text, 'hello');
      expect(controller.selection, const TextSelection.collapsed(offset: 5));
    });
  });

  group('Insert dialogs with LdMarkdownEditor', () {
    Future<
      ({
        LdMarkdownEditingController controller,
        FocusNode focusNode,
        UndoHistoryController undoController,
        List<String> changes,
      })
    >
    pumpEditorWithToolbar(
      WidgetTester tester, {
      required String text,
      int? base,
      int? extent,
    }) async {
      final controller = _controller(text, base: base, extent: extent);
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final undoController = UndoHistoryController();
      addTearDown(undoController.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          Column(
            children: [
              LdMarkdownToolbar(controller: controller),
              const SizedBox(height: 60),
              Expanded(
                child: LdMarkdownEditor(
                  controller: controller,
                  focusNode: focusNode,
                  undoController: undoController,
                  onChanged: changes.add,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pump();
      if (base != null) {
        controller.selection = extent == null
            ? TextSelection.collapsed(offset: base)
            : TextSelection(baseOffset: base, extentOffset: extent);
        await tester.pump();
      }
      changes.clear();
      await tester.pump(const Duration(milliseconds: 700));
      expect(focusNode.hasFocus, isTrue);
      return (
        controller: controller,
        focusNode: focusNode,
        undoController: undoController,
        changes: changes,
      );
    }

    testWidgets('cancel and barrier dismiss keep selection and focus', (
      tester,
    ) async {
      final fixture = await pumpEditorWithToolbar(
        tester,
        text: 'hello world',
        base: 6,
        extent: 11,
      );
      final originalSelection = fixture.controller.selection;

      const dialogTitles = <String, String>{
        'Link': 'Insert link',
        'Image': 'Insert image',
        'Table': 'Insert table',
        'Footnote': 'Insert footnote',
      };

      for (final label in dialogTitles.keys) {
        await _openDialog(tester, label);
        if (label == 'Link') {
          await tester.enterText(
            _dialogInput('ld-markdown-link-url'),
            'https://example.com',
          );
        } else if (label == 'Image') {
          await tester.enterText(
            _dialogInput('ld-markdown-image-url'),
            'https://example.com/a.png',
          );
        } else if (label == 'Footnote') {
          await tester.enterText(
            _dialogInput('ld-markdown-footnote-label'),
            '2',
          );
        }
        await tester.pump();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.text(dialogTitles[label]!), findsNothing);
        expect(fixture.controller.text, 'hello world', reason: label);
        expect(fixture.controller.selection, originalSelection, reason: label);
        expect(fixture.focusNode.hasFocus, isTrue, reason: label);
        expect(fixture.changes, isEmpty, reason: label);
        expect(fixture.undoController.value.canUndo, isFalse, reason: label);
      }

      for (final label in ['Link', 'Image', 'Table', 'Footnote']) {
        await _openDialog(tester, label);
        if (label == 'Link') {
          await tester.enterText(
            _dialogInput('ld-markdown-link-url'),
            'https://example.com',
          );
        } else if (label == 'Footnote') {
          await tester.enterText(
            _dialogInput('ld-markdown-footnote-label'),
            '2',
          );
        }
        await tester.pump();
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(fixture.controller.text, 'hello world', reason: label);
        expect(fixture.controller.selection, originalSelection, reason: label);
        expect(fixture.focusNode.hasFocus, isTrue, reason: label);
        expect(fixture.changes, isEmpty, reason: label);
      }
    });

    final insertCases =
        <
          ({
            String name,
            String source,
            int? base,
            int? extent,
            String expected,
            Future<void> Function(WidgetTester tester) configure,
          })
        >[
          (
            name: 'Link',
            source: 'hello world',
            base: 6,
            extent: 11,
            expected: 'hello [world](https://example.com)',
            configure: (tester) async {
              await tester.enterText(
                _dialogInput('ld-markdown-link-url'),
                'https://example.com',
              );
              await tester.pump();
            },
          ),
          (
            name: 'Image',
            source: 'hello',
            base: 5,
            extent: null,
            expected: 'hello![A picture](https://example.com/a.png)',
            configure: (tester) async {
              await tester.enterText(
                _dialogInput('ld-markdown-image-url'),
                'https://example.com/a.png',
              );
              await tester.enterText(
                _dialogInput('ld-markdown-image-alt'),
                'A picture',
              );
              await tester.pump();
            },
          ),
          (
            name: 'Table',
            source: 'hello',
            base: 5,
            extent: null,
            expected:
                'hello\n\n'
                '|  |  |\n'
                '| --- | --- |\n'
                '|  |  |',
            configure: (tester) async {},
          ),
          (
            name: 'Footnote',
            source: 'hello',
            base: 5,
            extent: null,
            expected: 'hello[^1]\n\n[^1]: ',
            configure: (tester) async {},
          ),
        ];

    for (final insertCase in insertCases) {
      testWidgets(
        '${insertCase.name} confirm is one undo step and restores focus',
        (tester) async {
          final fixture = await pumpEditorWithToolbar(
            tester,
            text: insertCase.source,
            base: insertCase.base,
            extent: insertCase.extent,
          );

          await _openDialog(tester, insertCase.name);
          await insertCase.configure(tester);
          await tester.tap(find.text('Insert'));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 700));

          expect(fixture.controller.text, insertCase.expected);
          expect(fixture.changes, [insertCase.expected]);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.undoController.value.canUndo, isTrue);

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, insertCase.source);
          expect(fixture.focusNode.hasFocus, isTrue);

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, insertCase.expected);
          expect(fixture.focusNode.hasFocus, isTrue);
        },
      );
    }

    testWidgets('confirmed insert is immediately undoable without delay', (
      tester,
    ) async {
      final fixture = await pumpEditorWithToolbar(
        tester,
        text: 'hello world',
        base: 6,
        extent: 11,
      );

      await _openDialog(tester, 'Link');
      await tester.enterText(
        _dialogInput('ld-markdown-link-url'),
        'https://example.com',
      );
      await tester.pump();
      await tester.tap(find.text('Insert'));
      await tester.pump();
      await tester.pump();

      const expected = 'hello [world](https://example.com)';
      expect(fixture.controller.text, expected);
      expect(fixture.undoController.value.canUndo, isTrue);

      fixture.undoController.undo();
      await tester.pump();
      expect(fixture.controller.text, 'hello world');

      fixture.undoController.redo();
      await tester.pump();
      expect(fixture.controller.text, expected);
    });
  });
}
