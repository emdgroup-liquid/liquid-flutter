import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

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

class _TrackingController extends LdMarkdownEditingController {
  _TrackingController({super.text});

  final Map<VoidCallback, int> _listenerCounts = <VoidCallback, int>{};

  int get listenerCount =>
      _listenerCounts.values.fold(0, (total, count) => total + count);

  @override
  void addListener(VoidCallback listener) {
    _listenerCounts[listener] = (_listenerCounts[listener] ?? 0) + 1;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    final count = _listenerCounts[listener] ?? 0;
    if (count <= 1) {
      _listenerCounts.remove(listener);
    } else {
      _listenerCounts[listener] = count - 1;
    }
    super.removeListener(listener);
  }
}

void main() {
  group('LdMarkdownEditingController — flat-text invariant', () {
    Future<void> checkInvariant(
      WidgetTester tester,
      LdMarkdownEditingController ctrl,
    ) async {
      late TextSpan span;
      await tester.pumpWidget(
        _withTheme(
          Builder(
            builder: (context) {
              span = ctrl.buildTextSpan(
                context: context,
                style: const TextStyle(),
                withComposing: false,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final flattened = _flattenSpan(span);
      expect(
        flattened.length,
        ctrl.text.length,
        reason:
            'Flattened span length ${flattened.length} != source length ${ctrl.text.length}.\n'
            'Source: ${ctrl.text.replaceAll('\n', '⏎')}\n'
            'Flat:   ${flattened.replaceAll('\n', '⏎')}',
      );
    }

    testWidgets('invariant holds for heading + paragraph + bold', (
      tester,
    ) async {
      final ctrl = LdMarkdownEditingController(
        text: '# Heading\n\nA paragraph with **bold** text.\n',
      );
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for empty string', (tester) async {
      final ctrl = LdMarkdownEditingController(text: '');
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for hr', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'Above\n\n---\n\nBelow\n');
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for inline code', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'Use `foo()` here\n');
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for italic', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'Hello *world* end\n');
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for simple table', (tester) async {
      const src =
          '| Name | Age |\n| --- | --- |\n| Alice | 30 |\n| Bob | 25 |\n';
      final ctrl = LdMarkdownEditingController(text: src);
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for table row with inline formatting', (
      tester,
    ) async {
      const src = '| **Bold** | *Italic* | `Code` |\n| --- | --- | --- |\n';
      final ctrl = LdMarkdownEditingController(text: src);
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for table separator row', (tester) async {
      const src = '| :--- | ---: | :---: |\n';
      final ctrl = LdMarkdownEditingController(text: src);
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for table mixed with other elements', (
      tester,
    ) async {
      const src =
          '# Heading\n\n| Col1 | Col2 |\n| --- | --- |\n| val | val |\n\nParagraph\n';
      final ctrl = LdMarkdownEditingController(text: src);
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for footnote ref', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'See this.[^1]\n');
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for footnote definition', (tester) async {
      final ctrl = LdMarkdownEditingController(
        text: 'See this.[^1]\n\n[^1]: The footnote body.\n',
      );
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('invariant holds for indented footnote continuation', (
      tester,
    ) async {
      final ctrl = LdMarkdownEditingController(
        text:
            'See this.[^bignote]\n'
            '\n'
            '[^bignote]: First paragraph.\n'
            '\n'
            '    Second paragraph stays in the footnote.\n'
            '\n'
            '    `{ my code }`\n',
      );
      addTearDown(ctrl.dispose);
      await checkInvariant(tester, ctrl);
    });

    testWidgets('enumerates matching footnotes as widget spans off-focus', (
      tester,
    ) async {
      final ctrl = LdMarkdownEditingController(
        text:
            'Here is a simple footnote,[^1] and a named one.[^bignote]\n'
            '\n'
            '[^1]: First footnote body.\n'
            '\n'
            '[^bignote]: Named footnote body.\n',
      );
      addTearDown(ctrl.dispose);
      ctrl.isEditing = false;

      late TextSpan span;
      await tester.pumpWidget(
        _withTheme(
          Builder(
            builder: (context) {
              span = ctrl.buildTextSpan(
                context: context,
                style: const TextStyle(),
                withComposing: false,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(_flattenSpan(span).length, ctrl.text.length);
      // Two inline refs + two definition markers.
      expect(_widgetSpanCount(span), 4);
    });
  });

  group('LdMarkdownEditor widget', () {
    testWidgets('renders without error', (tester) async {
      await tester.pumpWidget(
        _withTheme(LdMarkdownEditor(initialValue: '# Hello\n\nWorld')),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('onChanged is called when text changes', (tester) async {
      String? changed;
      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(initialValue: '', onChanged: (v) => changed = v),
        ),
      );
      await tester.enterText(find.byType(TextField), 'hello');
      expect(changed, 'hello');
    });

    testWidgets('controller is used when provided', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'initial');
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(_withTheme(LdMarkdownEditor(controller: ctrl)));

      expect(ctrl.text, 'initial');
    });

    testWidgets('swapping controllers detaches listeners from the old one', (
      tester,
    ) async {
      final oldController = _TrackingController(text: 'old');
      final newController = _TrackingController(text: 'new');
      addTearDown(oldController.dispose);
      addTearDown(newController.dispose);
      final undoController = UndoHistoryController();
      addTearDown(undoController.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: oldController,
            undoController: undoController,
            onChanged: changes.add,
          ),
        ),
      );
      await tester.pump();
      expect(oldController.listenerCount, greaterThan(0));

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: newController,
            undoController: undoController,
            onChanged: changes.add,
          ),
        ),
      );
      await tester.pump();

      expect(oldController.listenerCount, 0);
      expect(newController.listenerCount, greaterThan(0));
      expect(oldController.onChanged, isNull);
      expect(oldController.onCheckboxChanged, isNull);
      expect(oldController.onLinkTap, isNull);
      expect(oldController.onHashtagTap, isNull);
      expect(oldController.imageBuilder, isNull);

      oldController.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );
      oldController.toggleBold();
      await tester.pump();
      expect(oldController.text, '**old**');
      expect(changes, isEmpty);
      expect(undoController.value.canUndo, isFalse);

      oldController.text = 'old mutated';
      await tester.pump();
      expect(newController.text, 'new');
      expect(changes, isEmpty);
      expect(undoController.value.canUndo, isFalse);

      newController.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );
      newController.toggleBold();
      await tester.pump();
      expect(newController.text, '**new**');
      expect(changes, ['**new**']);
      expect(undoController.value.canUndo, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(newController.listenerCount, 0);
      expect(newController.onChanged, isNull);
      expect(newController.onCheckboxChanged, isNull);
      expect(newController.onLinkTap, isNull);
      expect(newController.onHashtagTap, isNull);
      expect(newController.imageBuilder, isNull);

      oldController.text = 'old mutated again';
      newController.text = 'new mutated after unmount';
      await tester.pump();
      expect(changes, ['**new**']);
      expect(oldController.text, 'old mutated again');

      newController.selection = const TextSelection.collapsed(offset: 0);
      newController.toggleBold();
      await tester.pump();
      expect(changes, ['**new**']);
    });

    testWidgets(
      'swapping an external controller to null uses a managed internal controller',
      (tester) async {
        final oldController = _TrackingController(text: 'external');
        addTearDown(oldController.dispose);
        final changes = <String>[];

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(controller: oldController, onChanged: changes.add),
          ),
        );
        await tester.pump();
        expect(oldController.onChanged, isNotNull);
        expect(oldController.onCheckboxChanged, isNotNull);

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(initialValue: 'managed', onChanged: changes.add),
          ),
        );
        await tester.pump();

        expect(oldController.listenerCount, 0);
        expect(oldController.onChanged, isNull);
        expect(oldController.onCheckboxChanged, isNull);
        expect(oldController.onLinkTap, isNull);
        expect(oldController.onHashtagTap, isNull);
        expect(oldController.imageBuilder, isNull);

        oldController.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 8,
        );
        oldController.toggleBold();
        await tester.pump();
        expect(oldController.text, '**external**');
        expect(changes, isEmpty);

        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.controller.text, 'managed');

        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'managed changed');
        await tester.pump();
        expect(changes, ['managed changed']);
      },
    );

    testWidgets('enables suggestions by default for mobile autocomplete', (
      tester,
    ) async {
      await tester.pumpWidget(
        _withTheme(const LdMarkdownEditor(initialValue: 'hello')),
      );

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.enableSuggestions, isTrue);
      expect(editable.autocorrect, isFalse);
    });
  });

  group('LdMarkdownEditor task list checkbox', () {
    ({LdMarkdownEditingController controller, List<String> changes})
    createTaskEditorFixture({
      required String source,
      TextSelection? selection,
      TextRange? composing,
    }) {
      final controller = LdMarkdownEditingController(text: source);
      addTearDown(controller.dispose);

      if (selection != null || composing != null) {
        controller.value = TextEditingValue(
          text: source,
          selection: selection ?? const TextSelection.collapsed(offset: 0),
          composing: composing ?? TextRange.empty,
        );
      }

      return (controller: controller, changes: <String>[]);
    }

    Future<({LdMarkdownEditingController controller, List<String> changes})>
    pumpTaskEditor(
      WidgetTester tester, {
      required String source,
      FocusNode? focusNode,
      TextSelection? selection,
      TextRange? composing,
      bool disabled = false,
    }) async {
      final fixture = createTaskEditorFixture(
        source: source,
        selection: selection,
        composing: composing,
      );

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: fixture.controller,
            focusNode: focusNode,
            disabled: disabled,
            onChanged: fixture.changes.add,
          ),
        ),
      );

      return fixture;
    }

    testWidgets(
      'tapping an unchecked rendered checkbox updates its source and notifies once',
      (tester) async {
        final fixture = await pumpTaskEditor(tester, source: '- [ ] task');

        expect(find.byType(LdCheckbox), findsOneWidget);
        await tester.tap(find.byType(LdCheckbox));
        await tester.pump();

        expect(fixture.controller.text, '- [x] task');
        expect(fixture.changes, ['- [x] task']);
      },
    );

    testWidgets(
      'tapping a checked rendered checkbox clears its source and notifies once',
      (tester) async {
        final fixture = await pumpTaskEditor(tester, source: '* [X] done');

        expect(find.byType(LdCheckbox), findsOneWidget);
        await tester.tap(find.byType(LdCheckbox));
        await tester.pump();

        expect(fixture.controller.text, '* [ ] done');
        expect(fixture.changes, ['* [ ] done']);
      },
    );

    testWidgets(
      'only the tapped duplicate item changes and the selection is preserved',
      (tester) async {
        const source = '  + [ ] same\n  + [ ] same\nTail';
        const selection = TextSelection.collapsed(offset: source.length);
        final fixture = await pumpTaskEditor(
          tester,
          source: source,
          selection: selection,
        );

        expect(find.byType(LdCheckbox), findsNWidgets(2));
        await tester.tap(find.byType(LdCheckbox).at(1));
        await tester.pump();

        expect(fixture.controller.text, '  + [ ] same\n  + [x] same\nTail');
        expect(fixture.controller.selection, selection);
        expect(fixture.changes, ['  + [ ] same\n  + [x] same\nTail']);
        expect(
          tester.widget<LdCheckbox>(find.byType(LdCheckbox).at(0)).checked,
          isFalse,
        );
        expect(
          tester.widget<LdCheckbox>(find.byType(LdCheckbox).at(1)).checked,
          isTrue,
        );
      },
    );

    testWidgets('toggling preserves selection and composing state', (
      tester,
    ) async {
      const source = 'Intro\n- [x] task';
      const selection = TextSelection(baseOffset: 0, extentOffset: 2);
      const composing = TextRange(start: 0, end: 5);
      final fixture = await pumpTaskEditor(
        tester,
        source: source,
        selection: selection,
        composing: composing,
      );

      expect(find.byType(LdCheckbox), findsOneWidget);
      await tester.tap(find.byType(LdCheckbox));
      await tester.pump();

      expect(fixture.controller.text, 'Intro\n- [ ] task');
      expect(fixture.controller.selection, selection);
      expect(fixture.controller.value.composing, composing);
    });

    testWidgets(
      'tapping a checkbox on the selected line keeps it rendered when unfocused',
      (tester) async {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        const selection = TextSelection.collapsed(offset: 0);
        final fixture = await pumpTaskEditor(
          tester,
          source: '- [ ] task',
          focusNode: focusNode,
        );

        // Focus and blur through the public FocusNode API so the editor
        // updates controller.isEditing via its focus listener.
        focusNode.requestFocus();
        await tester.pump();
        focusNode.unfocus();
        await tester.pump();
        fixture.controller.selection = selection;
        await tester.pump();

        expect(fixture.controller.isEditing, isFalse);
        expect(find.byType(LdCheckbox), findsOneWidget);
        await tester.tap(find.byType(LdCheckbox));
        await tester.pumpAndSettle();

        expect(fixture.controller.text, '- [x] task');
        expect(fixture.controller.selection, selection);
        expect(focusNode.hasFocus, isFalse);
        expect(fixture.controller.isEditing, isFalse);
        expect(find.byType(LdCheckbox), findsOneWidget);
      },
    );

    testWidgets(
      'tapping a checkbox on another line keeps focus and raw markdown on the focused line',
      (tester) async {
        const source = '- [ ] first\n- [ ] second';
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        final fixture = await pumpTaskEditor(
          tester,
          source: source,
          focusNode: focusNode,
        );

        focusNode.requestFocus();
        await tester.pump();
        // Keep the caret at the end of the focused line so the platform's
        // collapsed selection handle does not overlap the checkbox below it.
        final selection = TextSelection.collapsed(offset: source.indexOf('\n'));
        fixture.controller.selection = selection;
        await tester.pump();

        // The focused line stays raw markdown; the other line is rendered.
        expect(find.byType(LdCheckbox), findsOneWidget);

        await tester.tap(find.byType(LdCheckbox));
        await tester.pump();

        expect(fixture.controller.text, '- [ ] first\n- [x] second');
        expect(fixture.changes, ['- [ ] first\n- [x] second']);
        expect(focusNode.hasFocus, isTrue);
        expect(fixture.controller.isEditing, isTrue);
        expect(fixture.controller.selection, selection);
        expect(find.byType(LdCheckbox), findsOneWidget);
      },
    );

    testWidgets('a disabled editor does not toggle rendered checkboxes', (
      tester,
    ) async {
      final fixture = await pumpTaskEditor(
        tester,
        source: '- [ ] task',
        disabled: true,
      );

      await tester.tap(find.byType(LdCheckbox), warnIfMissed: false);
      await tester.pump();

      expect(fixture.controller.text, '- [ ] task');
      expect(fixture.changes, isEmpty);
    });
  });

  group('LdMarkdownEditor — swipe to indent', () {
    Future<void> pumpEditor(
      WidgetTester tester, {
      required LdMarkdownEditingController ctrl,
      required FocusNode focusNode,
      LdPlatform platform = LdPlatform.ios,
      bool enableSwipeToIndent = true,
    }) async {
      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: ctrl,
            focusNode: focusNode,
            enableSwipeToIndent: enableSwipeToIndent,
          ),
          platform: platform,
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
    }

    testWidgets('swipe right indents and swipe left unindents', (tester) async {
      final ctrl = LdMarkdownEditingController(text: '- item');
      addTearDown(ctrl.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await pumpEditor(tester, ctrl: ctrl, focusNode: focusNode);
      ctrl.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();

      await tester.fling(find.byType(TextField), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(ctrl.text, '  - item');

      await tester.fling(find.byType(TextField), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(ctrl.text, '- item');
    });

    testWidgets('Tab indents all lines touched by a selection', (tester) async {
      final ctrl = LdMarkdownEditingController(text: 'one\ntwo');
      addTearDown(ctrl.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await pumpEditor(tester, ctrl: ctrl, focusNode: focusNode);
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 7);
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(ctrl.text, '  one\n  two');
    });

    testWidgets('is disabled on desktop platforms', (tester) async {
      final ctrl = LdMarkdownEditingController(text: '- item');
      addTearDown(ctrl.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await pumpEditor(
        tester,
        ctrl: ctrl,
        focusNode: focusNode,
        platform: LdPlatform.macos,
      );
      ctrl.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();

      await tester.fling(find.byType(TextField), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(ctrl.text, '- item');
    });

    testWidgets('can be disabled explicitly', (tester) async {
      final ctrl = LdMarkdownEditingController(text: '- item');
      addTearDown(ctrl.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await pumpEditor(
        tester,
        ctrl: ctrl,
        focusNode: focusNode,
        enableSwipeToIndent: false,
      );
      ctrl.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();

      await tester.fling(find.byType(TextField), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(ctrl.text, '- item');
    });
  });

  group('LdMarkdownEditingController — soft tab backspace', () {
    void backspaceAtCursor(LdMarkdownEditingController ctrl) {
      final pos = ctrl.selection.baseOffset;
      final text = ctrl.text;
      ctrl.value = TextEditingValue(
        text: text.substring(0, pos - 1) + text.substring(pos),
        selection: TextSelection.collapsed(offset: pos - 1),
      );
    }

    test('removes a two-space leading indent with one backspace', () {
      final ctrl = LdMarkdownEditingController(text: '  item');
      addTearDown(ctrl.dispose);
      ctrl.selection = const TextSelection.collapsed(offset: 2);

      backspaceAtCursor(ctrl);

      expect(ctrl.text, 'item');
      expect(ctrl.selection.baseOffset, 0);
    });

    test('removes one indent level from four spaces', () {
      final ctrl = LdMarkdownEditingController(text: '    item');
      addTearDown(ctrl.dispose);
      ctrl.selection = const TextSelection.collapsed(offset: 4);

      backspaceAtCursor(ctrl);

      expect(ctrl.text, '  item');
      expect(ctrl.selection.baseOffset, 2);
    });

    test('does not collapse double spaces mid-line', () {
      final ctrl = LdMarkdownEditingController(text: 'foo  bar');
      addTearDown(ctrl.dispose);
      ctrl.selection = const TextSelection.collapsed(offset: 5);

      backspaceAtCursor(ctrl);

      expect(ctrl.text, 'foo bar');
      expect(ctrl.selection.baseOffset, 4);
    });

    test('does not collapse a lone leading space', () {
      final ctrl = LdMarkdownEditingController(text: ' item');
      addTearDown(ctrl.dispose);
      ctrl.selection = const TextSelection.collapsed(offset: 1);

      backspaceAtCursor(ctrl);

      expect(ctrl.text, 'item');
      expect(ctrl.selection.baseOffset, 0);
    });
  });

  group('LdMarkdownEditingController — list rendering', () {
    Future<String> renderedText(
      WidgetTester tester,
      LdMarkdownEditingController ctrl,
    ) async {
      late TextSpan span;
      await tester.pumpWidget(
        _withTheme(
          Builder(
            builder: (context) {
              span = ctrl.buildTextSpan(
                context: context,
                style: const TextStyle(),
                withComposing: false,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return _flattenSpan(span);
    }

    testWidgets('renders bullets for unfocused *, -, + list items', (
      tester,
    ) async {
      final ctrl = LdMarkdownEditingController(
        text: '* one\n- two\n+ three\n  * nested',
      );
      addTearDown(ctrl.dispose);
      ctrl.isEditing = false;

      expect(
        await renderedText(tester, ctrl),
        '• one\n• two\n• three\n  • nested',
      );
    });

    testWidgets('keeps raw marker on focused list item', (tester) async {
      final ctrl = LdMarkdownEditingController(text: '* one\n* two');
      addTearDown(ctrl.dispose);
      ctrl.selection = const TextSelection.collapsed(offset: 0);

      expect(await renderedText(tester, ctrl), '* one\n• two');
    });
  });

  group(
    'LdMarkdownEditingController — list continuation (value setter intercept)',
    () {
      void insertNewlineAtCursor(LdMarkdownEditingController ctrl) {
        final pos = ctrl.selection.baseOffset;
        final text = ctrl.text;
        ctrl.value = TextEditingValue(
          text: '${text.substring(0, pos)}\n${text.substring(pos)}',
          selection: TextSelection.collapsed(offset: pos + 1),
        );
      }

      test('continues unordered list with -', () {
        final ctrl = LdMarkdownEditingController(text: '- item');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 6);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '- item\n- ');
      });

      test('removes empty unordered list item', () {
        final ctrl = LdMarkdownEditingController(text: '- ');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 2);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '');
      });

      test('continues unordered list with *', () {
        final ctrl = LdMarkdownEditingController(text: '* item');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 6);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '* item\n* ');
      });

      test('continues unchecked task list with -', () {
        final ctrl = LdMarkdownEditingController(text: '- [ ] something');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 15);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '- [ ] something\n- [ ] ');
        expect(ctrl.selection.baseOffset, 22);
      });

      test('continues checked task list with -', () {
        final ctrl = LdMarkdownEditingController(text: '- [x] something');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 15);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '- [x] something\n- [x] ');
        expect(ctrl.selection.baseOffset, 22);
      });

      test('continues task list with * and + markers', () {
        final star = LdMarkdownEditingController(text: '* [ ] star');
        addTearDown(star.dispose);
        star.selection = const TextSelection.collapsed(offset: 10);
        insertNewlineAtCursor(star);
        expect(star.text, '* [ ] star\n* [ ] ');

        final plus = LdMarkdownEditingController(text: '+ [x] plus');
        addTearDown(plus.dispose);
        plus.selection = const TextSelection.collapsed(offset: 10);
        insertNewlineAtCursor(plus);
        expect(plus.text, '+ [x] plus\n+ [x] ');
      });

      test('continues indented task list item preserving indentation', () {
        final ctrl = LdMarkdownEditingController(text: '  - [ ] nested');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 14);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '  - [ ] nested\n  - [ ] ');
      });

      test('removes empty unchecked task list item', () {
        final ctrl = LdMarkdownEditingController(text: '- [ ] ');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 6);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '');
      });

      test('removes empty checked task list item', () {
        final ctrl = LdMarkdownEditingController(text: '- [x] ');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 6);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '');
      });

      test('continues ordered list', () {
        final ctrl = LdMarkdownEditingController(text: '1. item');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 7);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '1. item\n2. ');
      });

      test('removes empty ordered list item', () {
        final ctrl = LdMarkdownEditingController(text: '1. ');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 3);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '');
      });

      test('continues blockquote', () {
        final ctrl = LdMarkdownEditingController(text: '> quote');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 7);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '> quote\n> ');
      });

      test('removes empty blockquote', () {
        final ctrl = LdMarkdownEditingController(text: '> ');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 2);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '');
      });

      test('does not continue horizontal rule', () {
        final ctrl = LdMarkdownEditingController(text: '---');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 3);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '---\n');
      });

      test('continues indented list item', () {
        final ctrl = LdMarkdownEditingController(text: '  - item');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 8);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, '  - item\n  - ');
      });

      test('non-list newline is not modified', () {
        final ctrl = LdMarkdownEditingController(text: 'hello world');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 11);

        insertNewlineAtCursor(ctrl);

        expect(ctrl.text, 'hello world\n');
      });
    },
  );
}

String _flattenSpan(InlineSpan span) {
  if (span is TextSpan) {
    final buf = StringBuffer();
    if (span.text != null) buf.write(span.text);
    if (span.children != null) {
      for (final child in span.children!) {
        buf.write(_flattenSpan(child));
      }
    }
    return buf.toString();
  }
  if (span is WidgetSpan) {
    return '\uFFFC';
  }
  return '';
}

int _widgetSpanCount(InlineSpan span) {
  if (span is WidgetSpan) return 1;
  if (span is TextSpan) {
    var count = 0;
    for (final child in span.children ?? const <InlineSpan>[]) {
      count += _widgetSpanCount(child);
    }
    return count;
  }
  return 0;
}
