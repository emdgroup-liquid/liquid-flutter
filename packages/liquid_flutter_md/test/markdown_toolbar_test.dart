import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _withTheme(
  Widget child, {
  LdPlatform? platform,
  TextDirection textDirection = TextDirection.ltr,
}) {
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
      home: Directionality(
        textDirection: textDirection,
        child: Scaffold(body: child),
      ),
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

List<LdMarkdownToolbarButton> _buttons(WidgetTester tester) => tester
    .widgetList<LdMarkdownToolbarButton>(find.byType(LdMarkdownToolbarButton))
    .toList();

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is LdMarkdownToolbarButton && widget.label == label,
);

LdMarkdownToolbarButton _buttonWidget(WidgetTester tester, String label) =>
    tester.widget<LdMarkdownToolbarButton>(_button(label));

LdButton _ldButton(WidgetTester tester, String label) =>
    tester.widget<LdButton>(
      find.descendant(of: _button(label), matching: find.byType(LdButton)),
    );

class _SpyToolbarController extends LdMarkdownEditingController {
  _SpyToolbarController({super.text});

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
  void toggleCodeBlock() {
    calls.add('codeBlock');
    super.toggleCodeBlock();
  }

  @override
  void insertHorizontalRule() {
    calls.add('horizontalRule');
    super.insertHorizontalRule();
  }
}

void main() {
  group('LdMarkdownToolbar', () {
    testWidgets(
      'renders the inline, block, and insert groups in order with dividers',
      (tester) async {
        final controller = _controller('hello', base: 0);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownToolbar(controller: controller),
            platform: LdPlatform.macos,
          ),
        );
        await tester.pumpAndSettle();

        final buttons = _buttons(tester);
        expect(buttons.map((b) => b.label).toList(), [
          'Bold',
          'Italic',
          'Strikethrough',
          'Inline code',
          'Link',
          'Heading',
          'Bullet list',
          'Ordered list',
          'Task list',
          'Blockquote',
          'Code block',
          'Table',
          'Image',
          'Horizontal rule',
          'Footnote',
        ]);
        expect(buttons.map((b) => b.icon).toList(), [
          LucideIcons.bold,
          LucideIcons.italic,
          LucideIcons.strikethrough,
          LucideIcons.code,
          LucideIcons.link,
          LucideIcons.heading,
          LucideIcons.list,
          LucideIcons.listOrdered,
          LucideIcons.listTodo,
          LucideIcons.textQuote,
          LucideIcons.squareCode,
          LucideIcons.table,
          LucideIcons.image,
          LucideIcons.minus,
          LucideIcons.superscript,
        ]);
        expect(find.byType(VerticalDivider), findsNWidgets(2));
      },
    );

    testWidgets('reflects active format state and subscribes to updates', (
      tester,
    ) async {
      final controller = _controller('**bold** text', base: 0, extent: 8);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      expect(_buttonWidget(tester, 'Bold').active, isTrue);
      expect(_ldButton(tester, 'Bold').active, isTrue);
      expect(_buttonWidget(tester, 'Italic').active, isFalse);

      // Selection moves outside the bold span without a parent rebuild.
      controller.selection = const TextSelection.collapsed(offset: 12);
      await tester.pump();

      expect(_buttonWidget(tester, 'Bold').active, isFalse);
      expect(_ldButton(tester, 'Bold').active, isFalse);

      // Text change through the command layer updates block state.
      controller.text = '- item';
      controller.selection = const TextSelection.collapsed(offset: 2);
      await tester.pump();

      expect(_buttonWidget(tester, 'Bullet list').active, isTrue);
      expect(_ldButton(tester, 'Bullet list').active, isTrue);
    });

    testWidgets('heading active state follows common heading level', (
      tester,
    ) async {
      final controller = _controller('# Title', base: 2);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();
      expect(_buttonWidget(tester, 'Heading').active, isTrue);

      controller.text = 'Plain';
      controller.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();
      expect(_buttonWidget(tester, 'Heading').active, isFalse);
    });

    testWidgets('disabled state disables every control and blocks actions', (
      tester,
    ) async {
      final controller = _controller('hello', base: 0, extent: 5);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller, disabled: true)),
      );
      await tester.pump();

      for (final button in _buttons(tester)) {
        expect(button.disabled, isTrue, reason: button.label);
        expect(
          tester
              .widget<LdButton>(
                find.descendant(
                  of: _button(button.label),
                  matching: find.byType(LdButton),
                ),
              )
              .disabled,
          isTrue,
          reason: button.label,
        );
      }

      await tester.tap(_button('Bold'), warnIfMissed: false);
      await tester.pump();
      expect(controller.text, 'hello');

      for (final label in ['Link', 'Table', 'Image', 'Footnote']) {
        await tester.tap(_button(label), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ld-markdown-dialog-cancel')),
          findsNothing,
          reason: label,
        );
      }
    });

    testWidgets('each built-in control invokes its shared command', (
      tester,
    ) async {
      final controller = _SpyToolbarController(text: 'hello')
        ..selection = const TextSelection.collapsed(offset: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      final expectedCalls = <String, String>{
        'Bold': 'bold',
        'Italic': 'italic',
        'Strikethrough': 'strikethrough',
        'Inline code': 'inlineCode',
        'Bullet list': 'bulletList',
        'Ordered list': 'orderedList',
        'Task list': 'taskList',
        'Blockquote': 'blockquote',
        'Code block': 'codeBlock',
        'Horizontal rule': 'horizontalRule',
      };

      for (final entry in expectedCalls.entries) {
        controller.calls.clear();
        controller.text = 'hello';
        controller.selection = const TextSelection.collapsed(offset: 0);
        await tester.pump();
        await tester.tap(_button(entry.key));
        await tester.pump();
        expect(controller.calls, [entry.value], reason: entry.key);
      }
    });

    testWidgets('toolbar taps preserve input focus and selection', (
      tester,
    ) async {
      final controller = _controller('hello world', base: 0, extent: 5);
      addTearDown(controller.dispose);
      final inputController = TextEditingController(text: 'focused input');
      addTearDown(inputController.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _withTheme(
          Column(
            children: [
              TextField(controller: inputController, focusNode: focusNode),
              LdMarkdownToolbar(controller: controller),
            ],
          ),
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await tester.tap(_button('Bold'));
      await tester.pump();

      expect(focusNode.hasFocus, isTrue);
      expect(controller.text, '**hello** world');
      expect(
        controller.text.substring(
          controller.selection.start,
          controller.selection.end,
        ),
        'hello',
      );
    });

    testWidgets('buttons expose semantic labels', (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();

      for (final button in _buttons(tester)) {
        expect(
          find.bySemanticsLabel(button.label),
          findsOneWidget,
          reason: button.label,
        );
      }
      semantics.dispose();
    });

    testWidgets('tooltips show action labels and Apple shortcut hints', (
      tester,
    ) async {
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(controller: controller),
          platform: LdPlatform.macos,
        ),
      );
      await tester.pump();

      expect(_buttonWidget(tester, 'Bold').shortcut, '⌘B');
      expect(_buttonWidget(tester, 'Link').shortcut, '⌘K');
      expect(_buttonWidget(tester, 'Strikethrough').shortcut, '⇧⌘X');
      expect(_buttonWidget(tester, 'Ordered list').shortcut, '⇧⌘7');
      expect(_buttonWidget(tester, 'Blockquote').shortcut, '⇧⌘.');
      expect(_buttonWidget(tester, 'Code block').shortcut, isNull);
      expect(find.byType(LdTooltip), findsNWidgets(15));

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(_button('Bold')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.text('Bold (⌘B)'), findsOneWidget);

      await gesture.moveTo(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      await gesture.moveTo(tester.getCenter(_button('Code block')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      expect(find.text('Code block'), findsWidgets);
    });

    testWidgets('tooltips show Ctrl shortcut hints outside Apple platforms', (
      tester,
    ) async {
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(controller: controller),
          platform: LdPlatform.windows,
        ),
      );
      await tester.pump();

      expect(_buttonWidget(tester, 'Bold').shortcut, 'Ctrl+B');
      expect(_buttonWidget(tester, 'Link').shortcut, 'Ctrl+K');
      expect(_buttonWidget(tester, 'Strikethrough').shortcut, 'Ctrl+Shift+X');
      expect(_buttonWidget(tester, 'Ordered list').shortcut, 'Ctrl+Shift+7');
      expect(_buttonWidget(tester, 'Blockquote').shortcut, 'Ctrl+Shift+.');
    });
  });

  group('LdMarkdownToolbar heading popover', () {
    Future<({LdMarkdownEditingController controller, FocusNode focusNode})>
    pumpToolbarWithInput(
      WidgetTester tester, {
      required String text,
      required int caret,
      required LdPlatform platform,
    }) async {
      final controller = _controller(text, base: caret);
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      // Short text keeps the focused field's selection handle clear of the
      // toolbar so taps on the heading control land on the toolbar.
      final inputController = TextEditingController(text: 'ab');
      addTearDown(inputController.dispose);

      await tester.pumpWidget(
        _withTheme(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: inputController, focusNode: focusNode),
              LdMarkdownToolbar(controller: controller),
            ],
          ),
          platform: platform,
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isTrue);
      return (controller: controller, focusNode: focusNode);
    }

    for (final platform in [LdPlatform.macos, LdPlatform.ios]) {
      testWidgets(
        'opens anchored Paragraph and Headline 1-6 menu with current check on ${platform.name}',
        (tester) async {
          final fixture = await pumpToolbarWithInput(
            tester,
            text: '# Title',
            caret: 2,
            platform: platform,
          );

          await tester.tap(_button('Heading'));
          await tester.pumpAndSettle();

          expect(find.text('Paragraph'), findsOneWidget);
          expect(fixture.focusNode.hasFocus, isTrue);
          for (var level = 1; level <= 6; level++) {
            expect(find.text('Headline $level'), findsOneWidget);
          }
          expect(find.byIcon(LucideIcons.check), findsOneWidget);
          expect(
            find.descendant(
              of: find.ancestor(
                of: find.text('Headline 1'),
                matching: find.byType(LdButton),
              ),
              matching: find.byIcon(LucideIcons.check),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .widget<LdButton>(
                  find.ancestor(
                    of: find.text('Headline 1'),
                    matching: find.byType(LdButton),
                  ),
                )
                .active,
            isTrue,
          );
          expect(
            tester
                .widget<LdButton>(
                  find.ancestor(
                    of: find.text('Paragraph'),
                    matching: find.byType(LdButton),
                  ),
                )
                .active,
            isFalse,
          );

          final triggerRect = tester.getRect(_button('Heading'));
          final menuRect = tester.getRect(find.text('Headline 1'));
          expect(menuRect.top, greaterThanOrEqualTo(triggerRect.bottom - 1));
          expect(
            (menuRect.left - triggerRect.left).abs(),
            lessThan(triggerRect.width),
          );
        },
      );

      testWidgets('heading menu fills the context menu surface', (
        tester,
      ) async {
        final controller = _controller('# Title', base: 2);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _withTheme(LdMarkdownToolbar(controller: controller)),
        );
        await tester.pump();
        await tester.tap(_button('Heading'));
        await tester.pumpAndSettle();

        final menuRect = tester.getRect(
          find.byKey(const ValueKey<String>('ld-markdown-heading-menu')),
        );
        final paragraphRect = tester.getRect(
          find.ancestor(
            of: find.text('Paragraph'),
            matching: find.byType(LdButton),
          ),
        );
        final h6Rect = tester.getRect(
          find.ancestor(
            of: find.text('Headline 6'),
            matching: find.byType(LdButton),
          ),
        );

        expect(paragraphRect.top, menuRect.top);
        expect(paragraphRect.left, menuRect.left);
        expect(paragraphRect.width, menuRect.width);
        expect(h6Rect.bottom, menuRect.bottom);
        expect(h6Rect.width, menuRect.width);
        expect(
          tester.widget<Text>(find.text('Paragraph')).textAlign,
          TextAlign.start,
        );
        expect(
          tester.widget<Text>(find.text('Headline 1')).textAlign,
          TextAlign.start,
        );
      });

      testWidgets(
        'heading menu previews each item with its editor text style',
        (tester) async {
          final controller = _controller('# Title', base: 2);
          addTearDown(controller.dispose);
          final theme = LdTheme();

          await tester.pumpWidget(
            _withTheme(LdMarkdownToolbar(controller: controller)),
          );
          await tester.pump();
          await tester.tap(_button('Heading'));
          await tester.pumpAndSettle();

          final paragraph = tester.widget<Text>(find.text('Paragraph')).style!;
          expect(paragraph.fontSize, theme.paragraphSize(LdSize.m));
          expect(paragraph.fontWeight, FontWeight.w400);

          const sizes = [
            LdSize.l,
            LdSize.m,
            LdSize.s,
            LdSize.xs,
            LdSize.xs,
            LdSize.xs,
          ];
          for (var level = 1; level <= 6; level++) {
            final style = tester
                .widget<Text>(find.text('Headline $level'))
                .style!;
            expect(
              style.fontSize,
              theme.headlineSize(sizes[level - 1]),
              reason: 'Headline $level',
            );
            expect(
              style.fontWeight,
              FontWeight.w700,
              reason: 'Headline $level',
            );
          }
        },
      );

      testWidgets(
        'dismissing the heading popover keeps selection and focus on ${platform.name}',
        (tester) async {
          final fixture = await pumpToolbarWithInput(
            tester,
            text: '# Title',
            caret: 2,
            platform: platform,
          );
          final selection = fixture.controller.selection;

          await tester.tap(_button('Heading'));
          await tester.pumpAndSettle();
          expect(find.text('Paragraph'), findsOneWidget);

          await tester.tapAt(const Offset(700, 500));
          await tester.pumpAndSettle();

          expect(find.text('Paragraph'), findsNothing);
          expect(fixture.controller.selection, selection);
          expect(fixture.focusNode.hasFocus, isTrue);
        },
      );

      testWidgets(
        'choosing a level updates the heading and keeps focus on ${platform.name}',
        (tester) async {
          final fixture = await pumpToolbarWithInput(
            tester,
            text: '# Title',
            caret: 2,
            platform: platform,
          );

          await tester.tap(_button('Heading'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Headline 2'));
          await tester.pumpAndSettle();

          expect(find.text('Headline 2'), findsNothing);
          expect(fixture.controller.text, '## Title');
          expect(
            fixture.controller.selection,
            const TextSelection.collapsed(offset: 3),
          );
          expect(fixture.focusNode.hasFocus, isTrue);
        },
      );
    }

    testWidgets('choosing Paragraph clears the heading to paragraph text', (
      tester,
    ) async {
      final fixture = await pumpToolbarWithInput(
        tester,
        text: '### Heading',
        caret: 4,
        platform: LdPlatform.macos,
      );
      expect(fixture.controller.text, '### Heading');

      await tester.tap(_button('Heading'));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.check), findsOneWidget);

      await tester.tap(find.text('Paragraph'));
      await tester.pumpAndSettle();

      expect(fixture.controller.text, 'Heading');
      expect(find.text('Paragraph'), findsNothing);
      expect(fixture.focusNode.hasFocus, isTrue);
    });

    testWidgets('indeterminate heading state selects no menu level', (
      tester,
    ) async {
      final controller = _controller('# One\ntwo', base: 0, extent: 8);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();
      expect(_buttonWidget(tester, 'Heading').active, isFalse);

      await tester.tap(_button('Heading'));
      await tester.pumpAndSettle();

      expect(find.text('Paragraph'), findsOneWidget);
      expect(find.byIcon(LucideIcons.check), findsNothing);
      for (var level = 1; level <= 6; level++) {
        final button = tester.widget<LdButton>(
          find.ancestor(
            of: find.text('Headline $level'),
            matching: find.byType(LdButton),
          ),
        );
        expect(button.active, isFalse, reason: 'Headline $level');
      }
    });

    testWidgets('heading menu items expose shortcut tooltips', (tester) async {
      final controller = _controller('# Title', base: 2);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(controller: controller),
          platform: LdPlatform.macos,
        ),
      );
      await tester.pump();
      await tester.tap(_button('Heading'));
      await tester.pumpAndSettle();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.text('Headline 1')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.text('Headline 1 (⌥⌘1)'), findsOneWidget);
    });

    testWidgets('open heading popover reflects controller updates', (
      tester,
    ) async {
      final controller = _controller('# Title', base: 2);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller)),
      );
      await tester.pump();
      await tester.tap(_button('Heading'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Headline 1'),
            matching: find.byType(LdButton),
          ),
          matching: find.byIcon(LucideIcons.check),
        ),
        findsOneWidget,
      );

      controller.setHeading(3);
      await tester.pump();

      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Headline 3'),
            matching: find.byType(LdButton),
          ),
          matching: find.byIcon(LucideIcons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Headline 1'),
            matching: find.byType(LdButton),
          ),
          matching: find.byIcon(LucideIcons.check),
        ),
        findsNothing,
      );
    });

    testWidgets('disabled heading control does not open the popover', (
      tester,
    ) async {
      final controller = _controller('# Title', base: 2);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownToolbar(controller: controller, disabled: true)),
      );
      await tester.pump();

      await tester.tap(_button('Heading'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('Paragraph'), findsNothing);
    });
  });

  group('LdMarkdownToolbar slots and builder', () {
    testWidgets('leading and trailing render as own divider-separated groups', (
      tester,
    ) async {
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);
      var leadingPressed = 0;
      var trailingPressed = 0;

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(
            controller: controller,
            leading: [
              LdMarkdownToolbarButton(
                icon: LucideIcons.star,
                label: 'Leading tool',
                onPressed: () => leadingPressed++,
              ),
            ],
            trailing: [
              LdMarkdownToolbarButton(
                icon: LucideIcons.heart,
                label: 'Trailing tool',
                onPressed: () => trailingPressed++,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Leading tool'), findsNothing);
      expect(_button('Leading tool'), findsOneWidget);
      expect(_button('Trailing tool'), findsOneWidget);
      expect(find.byType(VerticalDivider), findsNWidgets(4));

      final labels = _buttons(tester).map((b) => b.label).toList();
      expect(labels.first, 'Leading tool');
      expect(labels.last, 'Trailing tool');

      await tester.tap(_button('Leading tool'));
      await tester.tap(_button('Trailing tool'));
      await tester.pump();
      expect(leadingPressed, 1);
      expect(trailingPressed, 1);
    });

    testWidgets('builder can wrap the generated content', (tester) async {
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(
            controller: controller,
            builder: (context, passedController, defaultContent) {
              expect(identical(passedController, controller), isTrue);
              return Container(
                key: const ValueKey('wrapper'),
                child: defaultContent,
              );
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('wrapper')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('wrapper')),
          matching: find.byType(LdMarkdownToolbarButton),
        ),
        findsNWidgets(15),
      );
    });

    testWidgets('builder can replace the generated content', (tester) async {
      final controller = _controller('hello', base: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbar(
            controller: controller,
            builder: (context, passedController, defaultContent) =>
                const Text('Custom toolbar'),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Custom toolbar'), findsOneWidget);
      expect(find.byType(LdMarkdownToolbarButton), findsNothing);
    });
  });

  group('LdMarkdownToolbarButton', () {
    testWidgets(
      'matches built-in styling and supports active/disabled/tooltip/semantics',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var pressed = 0;

        await tester.pumpWidget(
          _withTheme(
            Column(
              children: [
                LdMarkdownToolbarButton(
                  icon: LucideIcons.star,
                  label: 'Custom tool',
                  shortcut: 'Ctrl+Shift+Y',
                  active: true,
                  onPressed: () => pressed++,
                ),
                LdMarkdownToolbarButton(
                  icon: LucideIcons.heart,
                  label: 'Disabled tool',
                  disabled: true,
                  onPressed: () => pressed++,
                ),
              ],
            ),
            platform: LdPlatform.linux,
          ),
        );
        await tester.pump();

        final activeWidget = tester.widget<LdMarkdownToolbarButton>(
          _button('Custom tool'),
        );
        expect(activeWidget.icon, LucideIcons.star);
        expect(activeWidget.active, isTrue);
        expect(
          find.descendant(
            of: _button('Custom tool'),
            matching: find.byIcon(LucideIcons.star),
          ),
          findsOneWidget,
        );
        final activeButton = _ldButton(tester, 'Custom tool');
        expect(activeButton.mode, LdButtonMode.ghost);
        expect(activeButton.active, isTrue);
        expect(activeButton.noFocusOnTap, isTrue);
        expect(activeButton.size, LdSize.m);

        final disabledButton = _ldButton(tester, 'Disabled tool');
        expect(disabledButton.disabled, isTrue);

        expect(find.bySemanticsLabel('Custom tool'), findsOneWidget);
        expect(find.bySemanticsLabel('Disabled tool'), findsOneWidget);

        await tester.tap(_button('Custom tool'));
        await tester.tap(_button('Disabled tool'), warnIfMissed: false);
        await tester.pump();
        expect(pressed, 1);

        expect(
          tester
              .widget<LdMarkdownToolbarButton>(_button('Custom tool'))
              .tooltip,
          isNull,
        );
        semantics.dispose();
      },
    );

    testWidgets('is focus-preserving for custom tools', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final inputController = TextEditingController(text: 'focused');
      addTearDown(inputController.dispose);
      var pressed = 0;

      await tester.pumpWidget(
        _withTheme(
          Column(
            children: [
              TextField(controller: inputController, focusNode: focusNode),
              LdMarkdownToolbarButton(
                icon: LucideIcons.star,
                label: 'Custom tool',
                onPressed: () => pressed++,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await tester.tap(_button('Custom tool'));
      await tester.pump();

      expect(focusNode.hasFocus, isTrue);
      expect(pressed, 1);
    });

    testWidgets('custom button tooltip carries label and shortcut', (
      tester,
    ) async {
      await tester.pumpWidget(
        _withTheme(
          LdMarkdownToolbarButton(
            icon: LucideIcons.star,
            label: 'Custom tool',
            shortcut: 'Ctrl+Y',
            onPressed: () {},
          ),
          platform: LdPlatform.windows,
        ),
      );
      await tester.pump();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(_button('Custom tool')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.text('Custom tool (Ctrl+Y)'), findsOneWidget);
    });
  });
}
