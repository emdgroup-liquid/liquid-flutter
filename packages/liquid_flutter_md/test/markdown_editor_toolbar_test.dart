import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _withTheme(
  Widget child, {
  LdPlatform? platform,
  MediaQueryData? mediaQuery,
}) {
  ldDisableAnimations = true;
  final theme = LdTheme();
  if (platform != null) theme.platform = platform;
  final scaffold = Scaffold(body: child);
  return LdThemeProvider(
    theme: theme,
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      builder: (context, child) => mediaQuery == null
          ? child!
          : MediaQuery(data: mediaQuery, child: child!),
      home: scaffold,
    ),
  );
}

Finder _toolbarButton(String label) => find.byWidgetPredicate(
  (widget) => widget is LdMarkdownToolbarButton && widget.label == label,
);

LdMarkdownToolbarButton _toolbarButtonWidget(
  WidgetTester tester,
  String label,
) => tester.widget<LdMarkdownToolbarButton>(_toolbarButton(label));

List<LdMarkdownToolbarButton> _toolbarButtons(WidgetTester tester) => tester
    .widgetList<LdMarkdownToolbarButton>(find.byType(LdMarkdownToolbarButton))
    .toList();

Finder _dialogInput(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(EditableText),
);

Finder _ldButtonForLabel(String label) =>
    find.descendant(of: _toolbarButton(label), matching: find.byType(LdButton));

Future<
  ({
    LdMarkdownEditingController controller,
    FocusNode focusNode,
    UndoHistoryController undoController,
    List<String> changes,
  })
>
pumpEditor(
  WidgetTester tester, {
  String source = 'hello',
  TextSelection? selection,
  LdPlatform platform = LdPlatform.macos,
  bool disabled = false,
  bool toolbar = true,
  List<Widget> toolbarLeading = const <Widget>[],
  List<Widget> toolbarTrailing = const <Widget>[],
  LdMarkdownToolbarBuilder? toolbarBuilder,
  bool focus = true,
  MediaQueryData? mediaQuery,
  bool clearSelection = false,
}) async {
  final controller = LdMarkdownEditingController(text: source);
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
        toolbar: toolbar,
        toolbarLeading: toolbarLeading,
        toolbarTrailing: toolbarTrailing,
        toolbarBuilder: toolbarBuilder,
        onChanged: changes.add,
      ),
      platform: platform,
      mediaQuery: mediaQuery,
    ),
  );
  await tester.pump();
  if (focus && !disabled) {
    focusNode.requestFocus();
    await tester.pump();
  }
  if (selection != null && !clearSelection) {
    controller.selection = selection;
    await tester.pump();
  }
  if (clearSelection) {
    controller.selection = const TextSelection.collapsed(offset: -1);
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

void main() {
  group('LdMarkdownEditor toolbar opt-in', () {
    testWidgets('defaults toolbar to false and renders no toolbar chrome', (
      tester,
    ) async {
      final controller = LdMarkdownEditingController(text: 'hello');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _withTheme(LdMarkdownEditor(controller: controller)),
      );
      await tester.pump();

      const editor = LdMarkdownEditor(initialValue: 'x');
      expect(editor.toolbar, isFalse);
      expect(find.byType(LdRawAppBar), findsNothing);
      expect(find.byType(LdMarkdownToolbar), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('LdMarkdownEditor adaptive toolbar layout', () {
    testWidgets(
      'desktop renders a top-pinned wrapping toolbar that wraps at narrow width',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final fixture = await pumpEditor(
          tester,
          platform: LdPlatform.macos,
          toolbar: true,
        );

        expect(find.byType(LdRawAppBar), findsOneWidget);
        expect(
          tester.widget<LdRawAppBar>(find.byType(LdRawAppBar)).positionMode,
          LdAppBarPositionMode.adaptive,
        );
        expect(
          find.byKey(const Key('appbar_frame_inside_top')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('appbar_frame_inside_bottom')),
          findsNothing,
        );

        final scroll = tester.widget<LdHorizontalScroll>(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byType(LdHorizontalScroll),
          ),
        );
        expect(scroll.layout, LdHorizontalScrollLayout.adaptive);
        expect(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byType(Wrap),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byKey(LdHorizontalScroll.scrollViewKey),
          ),
          findsNothing,
        );

        final firstRect = tester.getRect(_toolbarButton('Bold'));
        final lastRect = tester.getRect(_toolbarButton('Footnote'));
        expect(
          lastRect.top,
          greaterThan(firstRect.top),
          reason: 'Narrow desktop toolbar should wrap into multiple rows',
        );
        expect(fixture.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      'mobile renders a bottom horizontally scrolling toolbar above keyboard insets',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final fixture = await pumpEditor(
          tester,
          platform: LdPlatform.ios,
          toolbar: true,
          mediaQuery: const MediaQueryData(
            size: Size(360, 640),
            viewInsets: EdgeInsets.only(bottom: 300),
          ),
        );

        expect(
          find.byKey(const Key('appbar_frame_inside_bottom')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('appbar_frame_inside_top')), findsNothing);

        final scroll = tester.widget<LdHorizontalScroll>(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byType(LdHorizontalScroll),
          ),
        );
        expect(scroll.layout, LdHorizontalScrollLayout.adaptive);
        expect(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byKey(LdHorizontalScroll.scrollViewKey),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byType(Wrap),
          ),
          findsNothing,
        );

        final scrollView = tester.widget<SingleChildScrollView>(
          find.descendant(
            of: find.byType(LdMarkdownToolbar),
            matching: find.byKey(LdHorizontalScroll.scrollViewKey),
          ),
        );
        expect(scrollView.controller!.position.maxScrollExtent, greaterThan(0));

        final barRect = tester.getRect(
          find.byKey(const Key('appbar_frame_inside_bottom')),
        );
        expect(
          barRect.bottom,
          lessThanOrEqualTo(640 - 300 + 0.5),
          reason: 'Bottom toolbar must sit above the soft keyboard inset',
        );
        expect(fixture.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      'mobile toolbar stays pinned to the viewport above the keyboard in a scrolling page',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final theme = LdTheme()..platform = LdPlatform.ios;
        final controller = LdMarkdownEditingController(text: 'hello');
        addTearDown(controller.dispose);
        var taps = 0;

        Widget build(MediaQueryData mediaQuery) => LdThemeProvider(
          theme: theme,
          child: MaterialApp(
            localizationsDelegates: const [
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
              LiquidLocalizations.delegate,
            ],
            builder: (context, child) =>
                MediaQuery(data: mediaQuery, child: child!),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LdButton(
                      onPressed: () => taps++,
                      child: const Text('Behind'),
                    ),
                    const SizedBox(height: 80),
                    LdMarkdownEditor(controller: controller, toolbar: true),
                    const SizedBox(height: 1000),
                  ],
                ),
              ),
            ),
          ),
        );

        const base = MediaQueryData(size: Size(360, 640));
        await tester.pumpWidget(build(base));
        await tester.pump();

        final editorRect = tester.getRect(find.byType(LdMarkdownEditor));
        final barFinder = find.byKey(const Key('appbar_frame_inside_bottom'));
        final barRect = tester.getRect(barFinder);
        expect(
          barRect.top,
          greaterThan(editorRect.bottom),
          reason:
              'Toolbar must be pinned to the viewport, not the editor bounds',
        );
        expect(barRect.bottom, lessThanOrEqualTo(640));

        await tester.tap(find.text('Behind'));
        await tester.pump();
        expect(taps, 1, reason: 'Toolbar overlay must not block page content');

        await tester.pumpWidget(
          build(base.copyWith(viewInsets: const EdgeInsets.only(bottom: 260))),
        );
        await tester.pump();
        final raisedRect = tester.getRect(barFinder);
        expect(
          raisedRect.bottom,
          closeTo(640 - 260, 1),
          reason: 'Toolbar must sit above the soft keyboard inset',
        );
      },
    );

    testWidgets(
      'mobile heading popover stays above the software keyboard',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await pumpEditor(
          tester,
          platform: LdPlatform.ios,
          mediaQuery: const MediaQueryData(
            size: Size(360, 640),
            viewInsets: EdgeInsets.only(bottom: 300),
          ),
        );

        await tester.tap(_toolbarButton('Heading'));
        await tester.pumpAndSettle();

        final triggerRect = tester.getRect(_toolbarButton('Heading'));
        final lastItemRect = tester.getRect(find.text('H6'));
        final popoverRect = tester.getRect(
          find.byKey(const ValueKey<String>('ld-markdown-heading-menu')),
        );
        const keyboardTop = 640 - 300;
        expect(
          popoverRect.bottom,
          lessThanOrEqualTo(keyboardTop),
          reason: 'Heading menu must not open underneath the keyboard',
        );
        expect(
          popoverRect.top,
          greaterThanOrEqualTo(0),
          reason: 'Heading menu must stay within the screen',
        );
        expect(
          lastItemRect.bottom,
          lessThanOrEqualTo(popoverRect.bottom + 1),
        );
        expect(
          popoverRect.bottom,
          lessThanOrEqualTo(triggerRect.top),
          reason: 'Heading menu should flip above the bottom toolbar button',
        );
      },
    );

    testWidgets('mobile toolbar fade matches the toolbar surface color', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final theme = LdTheme()..platform = LdPlatform.ios;
      final controller = LdMarkdownEditingController(text: 'hello');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        LdThemeProvider(
          theme: theme,
          child: MaterialApp(
            localizationsDelegates: const [
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
              LiquidLocalizations.delegate,
            ],
            home: Scaffold(
              body: LdMarkdownEditor(controller: controller, toolbar: true),
            ),
          ),
        ),
      );
      await tester.pump();

      final fade = tester.widget<LdScrollEdgeFade>(
        find.descendant(
          of: find.byType(LdMarkdownToolbar),
          matching: find.byType(LdScrollEdgeFade),
        ),
      );
      expect(theme.surface, isNot(theme.background));
      expect(fade.fadeColor, theme.surface);
    });

    testWidgets(
      'desktop toolbar ignores ancestor app bar padding and offsets',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final theme = LdTheme()..platform = LdPlatform.macos;
        final controller = LdMarkdownEditingController(text: 'hello');
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          LdThemeProvider(
            theme: theme,
            child: MaterialApp(
              localizationsDelegates: const [
                DefaultMaterialLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
                LiquidLocalizations.delegate,
              ],
              home: LdScaffold(
                body: LdAppBar(
                  title: const Text('Page'),
                  child: LdScaffoldBody(
                    children: [
                      LdMarkdownEditor(
                        controller: controller,
                        toolbar: true,
                        minLines: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        final editorRect = tester.getRect(find.byType(LdMarkdownEditor));
        final barRect = tester.getRect(
          find.byKey(const Key('appbar_frame_inside_top')),
        );
        final fieldRect = tester.getRect(find.byType(TextField));
        expect(barRect.top, closeTo(editorRect.top, 0.5));
        expect(fieldRect.top, greaterThanOrEqualTo(barRect.bottom));
        expect(fieldRect.top - editorRect.top, lessThan(70));
      },
    );
  });

  group('LdMarkdownEditor toolbar availability', () {
    testWidgets('toolbar is visible and enabled when editor is enabled', (
      tester,
    ) async {
      final fixture = await pumpEditor(tester, toolbar: true);

      expect(find.byType(LdMarkdownToolbar), findsOneWidget);
      expect(_toolbarButtons(tester), hasLength(15));
      for (final label in ['Bold', 'Link', 'Heading', 'Table', 'Footnote']) {
        expect(_toolbarButtonWidget(tester, label).disabled, isFalse);
        expect(
          tester.widget<LdButton>(_ldButtonForLabel(label)).disabled,
          isFalse,
        );
      }
      expect(fixture.focusNode.hasFocus, isTrue);
    });

    testWidgets('enabled toolbar keeps shortcuts working', (tester) async {
      final fixture = await pumpEditor(
        tester,
        source: 'hello',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        platform: LdPlatform.macos,
        toolbar: true,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();

      expect(fixture.controller.text, '**hello**');
      expect(fixture.changes, ['**hello**']);
      expect(fixture.focusNode.hasFocus, isTrue);
    });

    testWidgets('enabled toolbar keeps mobile swipe-to-indent working', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        source: '- item',
        selection: const TextSelection.collapsed(offset: 0),
        platform: LdPlatform.ios,
        toolbar: true,
      );

      await tester.fling(find.byType(TextField), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();

      expect(fixture.controller.text, '  - item');
      expect(fixture.focusNode.hasFocus, isTrue);
    });

    testWidgets('disabled editor renders disabled toolbar controls', (
      tester,
    ) async {
      final fixture = await pumpEditor(
        tester,
        disabled: true,
        toolbar: true,
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
      );

      expect(find.byType(LdMarkdownToolbar), findsOneWidget);
      expect(_toolbarButtons(tester), hasLength(15));
      for (final button in _toolbarButtons(tester)) {
        expect(button.disabled, isTrue, reason: button.label);
        expect(
          tester
              .widget<LdButton>(
                find.descendant(
                  of: _toolbarButton(button.label),
                  matching: find.byType(LdButton),
                ),
              )
              .disabled,
          isTrue,
          reason: button.label,
        );
      }

      await tester.tap(_toolbarButton('Bold'), warnIfMissed: false);
      await tester.tap(_toolbarButton('Link'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(fixture.controller.text, 'hello');
      expect(fixture.changes, isEmpty);
      expect(fixture.focusNode.hasFocus, isFalse);
      expect(find.text('Insert link'), findsNothing);
    });
  });

  group('LdMarkdownEditor unfocused toolbar actions', () {
    testWidgets(
      'tapping a toolbar action while unfocused focuses editor and applies at last selection',
      (tester) async {
        const selection = TextSelection(baseOffset: 6, extentOffset: 11);
        final fixture = await pumpEditor(
          tester,
          source: 'hello world',
          selection: selection,
          toolbar: true,
        );
        fixture.focusNode.unfocus();
        await tester.pump();
        expect(fixture.focusNode.hasFocus, isFalse);
        expect(fixture.controller.selection, selection);
        fixture.changes.clear();

        await tester.tap(_toolbarButton('Bold'));
        await tester.pump();

        expect(fixture.focusNode.hasFocus, isTrue);
        expect(fixture.controller.text, 'hello **world**');
        expect(
          fixture.controller.text.substring(
            fixture.controller.selection.start,
            fixture.controller.selection.end,
          ),
          'world',
        );
        expect(fixture.changes, ['hello **world**']);
      },
    );

    testWidgets(
      'restores the last valid selection when the controller selection is invalid',
      (tester) async {
        const selection = TextSelection(baseOffset: 6, extentOffset: 11);
        final fixture = await pumpEditor(
          tester,
          source: 'hello world',
          selection: selection,
          toolbar: true,
        );
        fixture.focusNode.unfocus();
        await tester.pump();
        fixture.controller.selection = const TextSelection.collapsed(
          offset: -1,
        );
        await tester.pump();
        fixture.changes.clear();

        await tester.tap(_toolbarButton('Italic'));
        await tester.pump();

        expect(fixture.focusNode.hasFocus, isTrue);
        expect(fixture.controller.text, 'hello *world*');
        expect(fixture.changes, ['hello *world*']);
      },
    );

    testWidgets(
      'mobile unfocused toolbar tap focuses editor and opens the keyboard',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const selection = TextSelection(baseOffset: 0, extentOffset: 5);
        final fixture = await pumpEditor(
          tester,
          source: 'hello',
          selection: selection,
          platform: LdPlatform.ios,
          toolbar: true,
          mediaQuery: const MediaQueryData(size: Size(360, 640)),
        );
        fixture.focusNode.unfocus();
        await tester.pump();
        expect(fixture.focusNode.hasFocus, isFalse);
        fixture.changes.clear();

        await tester.tap(_toolbarButton('Bold'));
        await tester.pump();

        expect(fixture.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(fixture.controller.text, '**hello**');
        expect(
          fixture.controller.text.substring(
            fixture.controller.selection.start,
            fixture.controller.selection.end,
          ),
          'hello',
        );
        expect(fixture.changes, ['**hello**']);
      },
    );

    testWidgets(
      'mobile toolbar tap preserves focus, selection, and keyboard insets',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const selection = TextSelection(baseOffset: 6, extentOffset: 11);
        final fixture = await pumpEditor(
          tester,
          source: 'hello world',
          selection: selection,
          platform: LdPlatform.ios,
          toolbar: true,
          mediaQuery: const MediaQueryData(
            size: Size(360, 640),
            viewInsets: EdgeInsets.only(bottom: 300),
          ),
        );
        expect(fixture.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        fixture.changes.clear();

        await tester.tap(_toolbarButton('Bold'));
        await tester.pump();

        expect(fixture.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(fixture.controller.selection.isValid, isTrue);
        expect(
          fixture.controller.text.substring(
            fixture.controller.selection.start,
            fixture.controller.selection.end,
          ),
          'world',
        );
        expect(fixture.changes, ['hello **world**']);
        final barRect = tester.getRect(
          find.byKey(const Key('appbar_frame_inside_bottom')),
        );
        expect(barRect.bottom, lessThanOrEqualTo(640 - 300 + 0.5));
      },
    );
  });

  group('LdMarkdownEditor toolbar slots and builder', () {
    testWidgets(
      'leading and trailing custom tools forward and invoke controller commands',
      (tester) async {
        final controller = LdMarkdownEditingController(text: 'hello');
        addTearDown(controller.dispose);
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        final undoController = UndoHistoryController();
        addTearDown(undoController.dispose);
        final changes = <String>[];
        var leadingPressed = 0;
        var trailingPressed = 0;

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(
              controller: controller,
              focusNode: focusNode,
              undoController: undoController,
              toolbar: true,
              toolbarLeading: [
                LdMarkdownToolbarButton(
                  icon: LucideIcons.star,
                  label: 'Leading tool',
                  onPressed: () {
                    leadingPressed++;
                    controller.toggleBold();
                  },
                ),
              ],
              toolbarTrailing: [
                LdMarkdownToolbarButton(
                  icon: LucideIcons.heart,
                  label: 'Trailing tool',
                  onPressed: () {
                    trailingPressed++;
                    controller.toggleItalic();
                  },
                ),
              ],
              onChanged: changes.add,
            ),
          ),
        );
        await tester.pump();
        focusNode.requestFocus();
        await tester.pump();
        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 5,
        );
        await tester.pump();
        changes.clear();
        await tester.pump(const Duration(milliseconds: 700));

        expect(_toolbarButtons(tester).first.label, 'Leading tool');
        expect(_toolbarButtons(tester).last.label, 'Trailing tool');
        expect(_toolbarButtons(tester), hasLength(17));

        await tester.tap(_toolbarButton('Leading tool'));
        await tester.pump(const Duration(milliseconds: 700));
        expect(leadingPressed, 1);
        expect(controller.text, '**hello**');
        expect(changes, ['**hello**']);
        expect(focusNode.hasFocus, isTrue);
        expect(undoController.value.canUndo, isTrue);
        undoController.undo();
        await tester.pump();
        expect(controller.text, 'hello');

        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 5,
        );
        await tester.pump();
        changes.clear();
        await tester.tap(_toolbarButton('Trailing tool'));
        await tester.pump();
        expect(trailingPressed, 1);
        expect(controller.text, '*hello*');
        expect(changes, ['*hello*']);
        expect(focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      'custom tool tap while unfocused focuses editor and applies at selection',
      (tester) async {
        final controller = LdMarkdownEditingController(text: 'hello');
        addTearDown(controller.dispose);
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        final changes = <String>[];

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(
              controller: controller,
              focusNode: focusNode,
              toolbar: true,
              toolbarLeading: [
                LdMarkdownToolbarButton(
                  icon: LucideIcons.star,
                  label: 'Leading tool',
                  onPressed: controller.toggleBold,
                ),
              ],
              onChanged: changes.add,
            ),
          ),
        );
        await tester.pump();
        focusNode.requestFocus();
        await tester.pump();
        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 5,
        );
        await tester.pump();
        focusNode.unfocus();
        await tester.pump();
        changes.clear();

        await tester.tap(_toolbarButton('Leading tool'));
        await tester.pump();

        expect(focusNode.hasFocus, isTrue);
        expect(controller.text, '**hello**');
        expect(changes, ['**hello**']);
      },
    );

    testWidgets('builder can wrap the generated toolbar content', (
      tester,
    ) async {
      final controller = LdMarkdownEditingController(text: 'hello');
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: controller,
            focusNode: focusNode,
            toolbar: true,
            toolbarBuilder: (context, passedController, defaultContent) {
              expect(identical(passedController, controller), isTrue);
              return Container(
                key: const ValueKey('toolbar-wrapper'),
                child: defaultContent,
              );
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('toolbar-wrapper')), findsOneWidget);
      expect(_toolbarButtons(tester), hasLength(15));
      expect(find.byType(LdRawAppBar), findsOneWidget);
    });

    testWidgets('builder can replace the generated toolbar content', (
      tester,
    ) async {
      final controller = LdMarkdownEditingController(text: 'hello');
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final changes = <String>[];

      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: controller,
            focusNode: focusNode,
            toolbar: true,
            toolbarBuilder: (context, passedController, defaultContent) {
              return LdMarkdownToolbarButton(
                icon: LucideIcons.star,
                label: 'Custom tool',
                onPressed: passedController.toggleBold,
              );
            },
            onChanged: changes.add,
          ),
        ),
      );
      await tester.pump();
      focusNode.requestFocus();
      await tester.pump();
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await tester.pump();
      changes.clear();

      expect(_toolbarButtons(tester), hasLength(1));
      expect(_toolbarButtons(tester).single.label, 'Custom tool');
      expect(find.byType(LdRawAppBar), findsOneWidget);

      await tester.tap(_toolbarButton('Custom tool'));
      await tester.pump();
      expect(controller.text, '**hello**');
      expect(changes, ['**hello**']);
    });
  });

  group('LdMarkdownEditor toolbar actions — onChanged and undo contract', () {
    testWidgets(
      'heading popover action fires onChanged once and is one undo step',
      (tester) async {
        final fixture = await pumpEditor(
          tester,
          source: 'hello',
          selection: const TextSelection.collapsed(offset: 0),
          toolbar: true,
        );

        await tester.tap(_toolbarButton('Heading'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('H2'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 700));

        expect(fixture.controller.text, '## hello');
        expect(fixture.changes, ['## hello']);
        expect(fixture.focusNode.hasFocus, isTrue);
        expect(fixture.undoController.value.canUndo, isTrue);
        fixture.undoController.undo();
        await tester.pump();
        expect(fixture.controller.text, 'hello');
        fixture.undoController.redo();
        await tester.pump();
        expect(fixture.controller.text, '## hello');
      },
    );

    final immediateCases =
        <
          ({
            String label,
            String source,
            TextSelection selection,
            String expected,
          })
        >[
          (
            label: 'Bold',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '**hello**',
          ),
          (
            label: 'Italic',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '*hello*',
          ),
          (
            label: 'Strikethrough',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '~~hello~~',
          ),
          (
            label: 'Inline code',
            source: 'hello',
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
            expected: '`hello`',
          ),
          (
            label: 'Bullet list',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '- hello',
          ),
          (
            label: 'Ordered list',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '1. hello',
          ),
          (
            label: 'Task list',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '- [ ] hello',
          ),
          (
            label: 'Blockquote',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '> hello',
          ),
          (
            label: 'Code block',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 0),
            expected: '```\nhello\n```',
          ),
          (
            label: 'Horizontal rule',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 5),
            expected: 'hello\n\n---',
          ),
        ];

    for (final actionCase in immediateCases) {
      testWidgets(
        '${actionCase.label} fires onChanged once and is one undo step',
        (tester) async {
          final fixture = await pumpEditor(
            tester,
            source: actionCase.source,
            selection: actionCase.selection,
            toolbar: true,
          );

          await tester.tap(_toolbarButton(actionCase.label));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));

          expect(fixture.controller.text, actionCase.expected);
          expect(fixture.changes, [actionCase.expected]);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.undoController.value.canUndo, isTrue);

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, actionCase.source);

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, actionCase.expected);
        },
      );
    }

    testWidgets(
      'toolbar actions are immediately undoable and back-to-back actions are '
      'separate undo steps',
      (tester) async {
        final fixture = await pumpEditor(
          tester,
          source: 'hello',
          selection: const TextSelection(baseOffset: 0, extentOffset: 5),
          toolbar: true,
        );

        await tester.tap(_toolbarButton('Bold'));
        await tester.pump();
        expect(fixture.controller.text, '**hello**');
        expect(fixture.undoController.value.canUndo, isTrue);

        await tester.tap(_toolbarButton('Italic'));
        await tester.pump(const Duration(milliseconds: 10));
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
  });

  group('LdMarkdownEditor toolbar dialogs', () {
    testWidgets('mobile toolbar overlay opens insert dialogs', (tester) async {
      await pumpEditor(tester, platform: LdPlatform.ios, toolbar: true);

      await tester.tap(_toolbarButton('Link'));
      await tester.pumpAndSettle();

      expect(find.text('Insert link'), findsOneWidget);
    });

    final confirmCases =
        <
          ({
            String label,
            String title,
            String source,
            TextSelection selection,
            String expected,
            Future<void> Function(WidgetTester tester) configure,
          })
        >[
          (
            label: 'Link',
            title: 'Insert link',
            source: 'hello world',
            selection: const TextSelection(baseOffset: 6, extentOffset: 11),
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
            label: 'Image',
            title: 'Insert image',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 5),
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
            label: 'Table',
            title: 'Insert table',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 5),
            expected: 'hello\n\n|  |  |\n| --- | --- |\n|  |  |',
            configure: (tester) async {},
          ),
          (
            label: 'Footnote',
            title: 'Insert footnote',
            source: 'hello',
            selection: const TextSelection.collapsed(offset: 5),
            expected: 'hello[^1]\n\n[^1]: ',
            configure: (tester) async {},
          ),
        ];

    for (final dialogCase in confirmCases) {
      testWidgets(
        '${dialogCase.label} confirm fires onChanged once and is one undo step',
        (tester) async {
          final fixture = await pumpEditor(
            tester,
            source: dialogCase.source,
            selection: dialogCase.selection,
            toolbar: true,
          );

          await tester.tap(_toolbarButton(dialogCase.label));
          await tester.pumpAndSettle();
          expect(find.text(dialogCase.title), findsOneWidget);

          await dialogCase.configure(tester);
          await tester.tap(find.text('Insert'));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 700));

          expect(find.text(dialogCase.title), findsNothing);
          expect(fixture.controller.text, dialogCase.expected);
          expect(fixture.changes, [dialogCase.expected]);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.undoController.value.canUndo, isTrue);

          fixture.undoController.undo();
          await tester.pump();
          expect(fixture.controller.text, dialogCase.source);

          fixture.undoController.redo();
          await tester.pump();
          expect(fixture.controller.text, dialogCase.expected);
        },
      );

      testWidgets(
        '${dialogCase.label} cancel leaves document and undo unchanged and restores focus/selection',
        (tester) async {
          final fixture = await pumpEditor(
            tester,
            source: dialogCase.source,
            selection: dialogCase.selection,
            toolbar: true,
          );
          final originalSelection = fixture.controller.selection;

          await tester.tap(_toolbarButton(dialogCase.label));
          await tester.pumpAndSettle();
          expect(find.text(dialogCase.title), findsOneWidget);
          await dialogCase.configure(tester);

          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          expect(find.text(dialogCase.title), findsNothing);
          expect(fixture.controller.text, dialogCase.source);
          expect(fixture.controller.selection, originalSelection);
          expect(fixture.focusNode.hasFocus, isTrue);
          expect(fixture.changes, isEmpty);
          expect(fixture.undoController.value.canUndo, isFalse);
        },
      );
    }

    testWidgets(
      'cancelling a dialog opened from an unfocused toolbar restores editor focus and selection',
      (tester) async {
        const selection = TextSelection(baseOffset: 6, extentOffset: 11);
        final fixture = await pumpEditor(
          tester,
          source: 'hello world',
          selection: selection,
          toolbar: true,
        );
        fixture.focusNode.unfocus();
        await tester.pump();
        fixture.changes.clear();

        await tester.tap(_toolbarButton('Link'));
        await tester.pumpAndSettle();
        expect(find.text('Insert link'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.text('Insert link'), findsNothing);
        expect(fixture.controller.text, 'hello world');
        expect(fixture.controller.selection, selection);
        expect(fixture.focusNode.hasFocus, isTrue);
        expect(fixture.changes, isEmpty);
        expect(fixture.undoController.value.canUndo, isFalse);
      },
    );
  });
}
