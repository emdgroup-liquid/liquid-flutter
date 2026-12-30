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
  void setHeading(int? level) {
    calls.add('heading:$level');
    super.setHeading(level);
  }

  @override
  void toggleBulletList() {
    calls.add('bulletList');
    super.toggleBulletList();
  }

  @override
  void toggleOrderedList() {
    calls.add('orderedList');
    super.toggleOrderedList();
  }

  @override
  void toggleTaskList() {
    calls.add('taskList');
    super.toggleTaskList();
  }

  @override
  void toggleBlockquote() {
    calls.add('blockquote');
    super.toggleBlockquote();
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

  @override
  void insertLink(String url, String label) {
    calls.add('link:$url:$label');
    super.insertLink(url, label);
  }
}

bool _isApple(LdPlatform platform) => switch (platform) {
  LdPlatform.macos ||
  LdPlatform.ios ||
  LdPlatform.webMacOS ||
  LdPlatform.webIOS => true,
  _ => false,
};

LogicalKeyboardKey _primaryKey(LdPlatform platform) => _isApple(platform)
    ? LogicalKeyboardKey.metaLeft
    : LogicalKeyboardKey.controlLeft;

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

Future<
  ({
    _SpyController controller,
    FocusNode focusNode,
    UndoHistoryController undoController,
    List<String> changes,
  })
>
pumpEditor(
  WidgetTester tester, {
  String source = 'hello',
  TextSelection? selection,
  LdPlatform platform = LdPlatform.android,
  bool disabled = false,
}) async {
  final controller = _SpyController(text: source);
  addTearDown(controller.dispose);
  final focusNode = FocusNode();
  addTearDown(focusNode.dispose);
  final undoController = UndoHistoryController();
  addTearDown(undoController.dispose);
  final changes = <String>[];

  await tester.pumpWidget(
    _withTheme(
      LdMarkdownEditor(
        controller: controller,
        focusNode: focusNode,
        undoController: undoController,
        disabled: disabled,
        onChanged: changes.add,
      ),
      platform: platform,
    ),
  );
  await tester.pump();
  if (!disabled) {
    focusNode.requestFocus();
    await tester.pump();
  }
  if (selection != null) {
    controller.selection = selection;
    await tester.pump();
  }
  changes.clear();
  await tester.pump(const Duration(milliseconds: 700));
  return (
    controller: controller,
    focusNode: focusNode,
    undoController: undoController,
    changes: changes,
  );
}

Future<void> sendChord(
  WidgetTester tester, {
  required LogicalKeyboardKey key,
  required List<LogicalKeyboardKey> modifiers,
}) async {
  for (final modifier in modifiers) {
    await tester.sendKeyDownEvent(modifier);
  }
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  for (final modifier in modifiers.reversed) {
    await tester.sendKeyUpEvent(modifier);
  }
  await tester.pump();
}

void main() {
  group('LdMarkdownEditor existing shortcuts', () {
    final existingCases =
        <({String name, LogicalKeyboardKey key, String call, String expected})>[
          (
            name: 'bold',
            key: LogicalKeyboardKey.keyB,
            call: 'bold',
            expected: '**hello**',
          ),
          (
            name: 'italic',
            key: LogicalKeyboardKey.keyI,
            call: 'italic',
            expected: '*hello*',
          ),
          (
            name: 'inline code',
            key: LogicalKeyboardKey.keyE,
            call: 'inlineCode',
            expected: '`hello`',
          ),
        ];

    for (final platform in [LdPlatform.macos, LdPlatform.windows]) {
      for (final shortcut in existingCases) {
        testWidgets(
          '${shortcut.name} uses ${_isApple(platform) ? 'Command' : 'Ctrl'} '
          'on ${platform.name} and is one undo step',
          (tester) async {
            final fixture = await pumpEditor(
              tester,
              selection: const TextSelection(baseOffset: 0, extentOffset: 5),
              platform: platform,
            );

            await sendChord(
              tester,
              key: shortcut.key,
              modifiers: [_primaryKey(platform)],
            );
            await tester.pump(const Duration(milliseconds: 700));

            expect(fixture.controller.calls, [shortcut.call]);
            expect(fixture.controller.text, shortcut.expected);
            expect(fixture.changes, [shortcut.expected]);
            expect(fixture.focusNode.hasFocus, isTrue);
            expect(
              fixture.controller.text.substring(
                fixture.controller.selection.start,
                fixture.controller.selection.end,
              ),
              'hello',
            );
            expect(fixture.undoController.value.canUndo, isTrue);

            fixture.undoController.undo();
            await tester.pump();
            expect(fixture.controller.text, 'hello');

            fixture.undoController.redo();
            await tester.pump();
            expect(fixture.controller.text, shortcut.expected);
          },
        );
      }
    }

    for (final platform in [LdPlatform.macos, LdPlatform.windows]) {
      testWidgets(
        'shortcuts are immediately undoable and back-to-back shortcuts are '
        'separate undo steps on ${platform.name}',
        (tester) async {
          final fixture = await pumpEditor(
            tester,
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            platform: platform,
          );
          final primary = _primaryKey(platform);

          await sendChord(
            tester,
            key: LogicalKeyboardKey.keyB,
            modifiers: [primary],
          );
          expect(fixture.controller.text, '**hello**');
          expect(fixture.undoController.value.canUndo, isTrue);

          await sendChord(
            tester,
            key: LogicalKeyboardKey.keyI,
            modifiers: [primary],
          );
          expect(fixture.controller.text, '***hello***');
          expect(fixture.undoController.value.canUndo, isTrue);

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, '**hello**');

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, 'hello');

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, '**hello**');

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, '***hello***');
        },
      );
    }

    for (final platform in [LdPlatform.macos, LdPlatform.linux]) {
      testWidgets('wrong modifier is ignored on ${platform.name}', (
        tester,
      ) async {
        final fixture = await pumpEditor(
          tester,
          selection: const TextSelection(baseOffset: 0, extentOffset: 5),
          platform: platform,
        );
        final wrongPrimary = _isApple(platform)
            ? LogicalKeyboardKey.controlLeft
            : LogicalKeyboardKey.metaLeft;

        await sendChord(
          tester,
          key: LogicalKeyboardKey.keyB,
          modifiers: [wrongPrimary],
        );
        await sendChord(
          tester,
          key: LogicalKeyboardKey.keyX,
          modifiers: [wrongPrimary, LogicalKeyboardKey.shiftLeft],
        );

        expect(fixture.controller.calls, isEmpty);
        expect(fixture.controller.text, 'hello');
        expect(fixture.changes, isEmpty);
      });
    }

    testWidgets('Tab and Shift+Tab still route through indent and unindent', (
      tester,
    ) async {
      final fixture = await pumpEditor(tester);

      await sendChord(tester, key: LogicalKeyboardKey.tab, modifiers: const []);
      await tester.pump(const Duration(milliseconds: 700));
      expect(fixture.controller.calls, ['indent']);
      expect(fixture.controller.text, '  hello');
      expect(fixture.changes, ['  hello']);

      fixture.controller.calls.clear();
      await sendChord(
        tester,
        key: LogicalKeyboardKey.tab,
        modifiers: [LogicalKeyboardKey.shiftLeft],
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(fixture.controller.calls, ['unindent']);
      expect(fixture.controller.text, 'hello');
    });
  });

  group('LdMarkdownEditor new formatting shortcuts', () {
    final newCases =
        <
          ({
            String name,
            LogicalKeyboardKey key,
            bool shift,
            bool alt,
            TextSelection selection,
            String call,
            String expected,
          })
        >[
          (
            name: 'strikethrough',
            key: LogicalKeyboardKey.keyX,
            shift: true,
            alt: false,
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            call: 'strikethrough',
            expected: '~~hello~~',
          ),
          (
            name: 'ordered list',
            key: LogicalKeyboardKey.digit7,
            shift: true,
            alt: false,
            selection: const TextSelection.collapsed(offset: 0),
            call: 'orderedList',
            expected: '1. hello',
          ),
          (
            name: 'bullet list',
            key: LogicalKeyboardKey.digit8,
            shift: true,
            alt: false,
            selection: const TextSelection.collapsed(offset: 0),
            call: 'bulletList',
            expected: '- hello',
          ),
          (
            name: 'task list',
            key: LogicalKeyboardKey.digit9,
            shift: true,
            alt: false,
            selection: const TextSelection.collapsed(offset: 0),
            call: 'taskList',
            expected: '- [ ] hello',
          ),
          for (var level = 1; level <= 6; level++)
            (
              name: 'heading H$level',
              key: switch (level) {
                1 => LogicalKeyboardKey.digit1,
                2 => LogicalKeyboardKey.digit2,
                3 => LogicalKeyboardKey.digit3,
                4 => LogicalKeyboardKey.digit4,
                5 => LogicalKeyboardKey.digit5,
                _ => LogicalKeyboardKey.digit6,
              },
              shift: false,
              alt: true,
              selection: const TextSelection.collapsed(offset: 0),
              call: 'heading:$level',
              expected: '${'#' * level} hello',
            ),
          (
            name: 'blockquote',
            key: LogicalKeyboardKey.period,
            shift: true,
            alt: false,
            selection: const TextSelection.collapsed(offset: 0),
            call: 'blockquote',
            expected: '> hello',
          ),
        ];

    for (final platform in [LdPlatform.macos, LdPlatform.linux]) {
      for (final shortcut in newCases) {
        testWidgets(
          '${shortcut.name} works on ${platform.name} and is one undo step',
          (tester) async {
            final fixture = await pumpEditor(
              tester,
              selection: shortcut.selection,
              platform: platform,
            );
            final modifiers = <LogicalKeyboardKey>[
              if (shortcut.alt) LogicalKeyboardKey.altLeft,
              if (shortcut.shift) LogicalKeyboardKey.shiftLeft,
              _primaryKey(platform),
            ];

            await sendChord(tester, key: shortcut.key, modifiers: modifiers);
            await tester.pump(const Duration(milliseconds: 700));

            expect(fixture.controller.calls, [shortcut.call]);
            expect(fixture.controller.text, shortcut.expected);
            expect(fixture.changes, [shortcut.expected]);
            expect(fixture.focusNode.hasFocus, isTrue);
            expect(fixture.undoController.value.canUndo, isTrue);

            fixture.undoController.undo();
            await tester.pump();
            expect(fixture.controller.text, 'hello');

            fixture.undoController.redo();
            await tester.pump();
            expect(fixture.controller.text, shortcut.expected);
          },
        );
      }
    }
  });

  group('LdMarkdownEditor link shortcut', () {
    for (final platform in [LdPlatform.macos, LdPlatform.windows]) {
      testWidgets(
        '${_isApple(platform) ? 'Command' : 'Ctrl'}+K opens the link dialog '
        'and cancel restores selection and focus on ${platform.name}',
        (tester) async {
          const originalSelection = TextSelection(
            baseOffset: 6,
            extentOffset: 11,
          );
          final fixture = await pumpEditor(
            tester,
            source: 'hello world',
            selection: originalSelection,
            platform: platform,
          );

          await sendChord(
            tester,
            key: LogicalKeyboardKey.keyK,
            modifiers: [_primaryKey(platform)],
          );
          await tester.pumpAndSettle();

          expect(find.text('Insert link'), findsOneWidget);
          expect(_inputText(tester, 'ld-markdown-link-label'), 'world');
          expect(_isDisabled(tester, 'Insert'), isTrue);

          await tester.tap(find.text('Insert'), warnIfMissed: false);
          await tester.pump();
          expect(fixture.controller.text, 'hello world');
          expect(fixture.changes, isEmpty);

          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          expect(find.text('Insert link'), findsNothing);
          expect(fixture.controller.text, 'hello world');
          expect(fixture.controller.selection, originalSelection);
          expect(fixture.controller.calls, isEmpty);
          expect(fixture.changes, isEmpty);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.undoController.value.canUndo, isFalse);
        },
      );

      testWidgets(
        '${_isApple(platform) ? 'Command' : 'Ctrl'}+K confirm inserts once '
        'and is one undo step on ${platform.name}',
        (tester) async {
          const originalSelection = TextSelection(
            baseOffset: 6,
            extentOffset: 11,
          );
          final fixture = await pumpEditor(
            tester,
            source: 'hello world',
            selection: originalSelection,
            platform: platform,
          );

          await sendChord(
            tester,
            key: LogicalKeyboardKey.keyK,
            modifiers: [_primaryKey(platform)],
          );
          await tester.pumpAndSettle();
          expect(find.text('Insert link'), findsOneWidget);

          await tester.enterText(
            _dialogInput('ld-markdown-link-url'),
            'https://example.com',
          );
          await tester.pump();
          expect(_isDisabled(tester, 'Insert'), isFalse);

          await tester.tap(find.text('Insert'));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 700));

          const expected = 'hello [world](https://example.com)';
          expect(find.text('Insert link'), findsNothing);
          expect(fixture.controller.text, expected);
          expect(fixture.controller.calls, ['link:https://example.com:world']);
          expect(fixture.changes, [expected]);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.undoController.value.canUndo, isTrue);

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, 'hello world');
          expect(fixture.focusNode.hasFocus, isTrue);

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, expected);
        },
      );
    }
  });

  group('LdMarkdownEditor shortcut focus and disabled guards', () {
    testWidgets('shortcuts only fire while the editor has focus', (
      tester,
    ) async {
      final controller = _SpyController(text: 'hello');
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final otherFocusNode = FocusNode();
      addTearDown(otherFocusNode.dispose);
      final otherController = TextEditingController();
      addTearDown(otherController.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          Column(
            children: [
              Expanded(
                child: LdMarkdownEditor(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: changes.add,
                ),
              ),
              TextField(focusNode: otherFocusNode, controller: otherController),
            ],
          ),
          platform: LdPlatform.windows,
        ),
      );
      otherFocusNode.requestFocus();
      await tester.pump();
      expect(otherFocusNode.hasFocus, isTrue);

      await sendChord(
        tester,
        key: LogicalKeyboardKey.keyB,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await sendChord(
        tester,
        key: LogicalKeyboardKey.keyK,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await tester.pumpAndSettle();

      expect(controller.calls, isEmpty);
      expect(controller.text, 'hello');
      expect(changes, isEmpty);
      expect(find.text('Insert link'), findsNothing);
    });

    testWidgets('disabled editor ignores every shortcut', (tester) async {
      final fixture = await pumpEditor(
        tester,
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        platform: LdPlatform.windows,
        disabled: true,
      );

      final handler = fixture.focusNode.onKeyEvent;
      expect(handler, isNotNull);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final event = const KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyB,
        logicalKey: LogicalKeyboardKey.keyB,
        timeStamp: Duration.zero,
      );
      final result = handler!(fixture.focusNode, event);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(result, KeyEventResult.ignored);
      expect(fixture.controller.calls, isEmpty);
      expect(fixture.controller.text, 'hello');
      expect(fixture.changes, isEmpty);
    });

    testWidgets('unsupported actions expose no shortcut and have no binding', (
      tester,
    ) async {
      final controller = _SpyController(text: 'hello');
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          Column(
            children: [
              LdMarkdownToolbar(controller: controller),
              Expanded(
                child: LdMarkdownEditor(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: changes.add,
                ),
              ),
            ],
          ),
          platform: LdPlatform.macos,
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pump();
      controller.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      changes.clear();

      final buttons = tester
          .widgetList<LdMarkdownToolbarButton>(
            find.byType(LdMarkdownToolbarButton),
          )
          .toList();
      for (final label in [
        'Code block',
        'Table',
        'Image',
        'Horizontal rule',
        'Footnote',
      ]) {
        final button = buttons.firstWhere((widget) => widget.label == label);
        expect(button.shortcut, isNull, reason: label);
      }

      for (final key in [
        LogicalKeyboardKey.keyC,
        LogicalKeyboardKey.keyT,
        LogicalKeyboardKey.keyM,
        LogicalKeyboardKey.keyH,
        LogicalKeyboardKey.keyF,
      ]) {
        await sendChord(
          tester,
          key: key,
          modifiers: [
            LogicalKeyboardKey.shiftLeft,
            LogicalKeyboardKey.metaLeft,
          ],
        );
      }
      await tester.pumpAndSettle();

      expect(controller.calls, isEmpty);
      expect(controller.text, 'hello');
      expect(changes, isEmpty);
    });
  });
}
