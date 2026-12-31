import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

const _screenSize = Size(400, 800);
const _keyboardHeight = 300.0;

Widget _wrap(
  Widget child, {
  LdPlatform platform = LdPlatform.macos,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  final theme = LdTheme()..platform = platform;
  return LdThemeProvider(
    theme: theme,
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      builder: (context, navigator) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(viewInsets: viewInsets),
          child: navigator!,
        );
      },
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Center(child: child),
      ),
    ),
  );
}

void _setViewSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

const _mentionTrigger = LdTypeaheadTrigger(
  characters: ['@'],
  constraint: LdTypeaheadTriggerConstraint.wordStart,
  suggestionGroups: [
    LdTypeaheadSuggestionGroup(
      title: 'People',
      hint: 'Tagging teammates...',
      suggestions: [
        LdTypeaheadSuggestion(title: 'Alice', subtitle: 'Admin', value: 'alice'),
        LdTypeaheadSuggestion(title: 'Bob', subtitle: 'Member', value: 'bob'),
      ],
    ),
  ],
);

const _stateQualifier = LdTypeaheadQualifier(
  id: 'state',
  label: 'State',
  valueSuggestions: [
    LdTypeaheadSuggestion(title: 'Open', value: 'open'),
    LdTypeaheadSuggestion(title: 'Closed', value: 'closed'),
  ],
);

LdTypeaheadTrigger _manySuggestionsTrigger() {
  return LdTypeaheadTrigger(
    characters: const ['@'],
    constraint: LdTypeaheadTriggerConstraint.wordStart,
    suggestionGroups: [
      LdTypeaheadSuggestionGroup(
        title: 'People',
        hint: 'Tagging teammates...',
        suggestions: [
          for (var i = 0; i < 12; i++)
            LdTypeaheadSuggestion(
              title: 'Person $i',
              subtitle: 'Role $i',
              leading: const Icon(Icons.person),
              trailing: i == 0 ? const LdBadge(child: Text('Owner')) : null,
              value: 'person$i',
              filterText: 'person$i',
            ),
        ],
      ),
    ],
  );
}

RenderEditable? _findRenderEditable(WidgetTester tester, Finder finder) {
  final root = tester.renderObject(finder);
  RenderEditable? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node is RenderEditable) {
      found = node;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}

Rect _expectedCaretRect(WidgetTester tester) {
  final editable = _findRenderEditable(tester, find.byType(EditableText));
  expect(editable, isNotNull);
  final textField = tester.widget<TextField>(find.byType(TextField));
  final offset = textField.controller!.selection.extentOffset;
  final localCaret = editable!.getLocalRectForCaret(
    TextPosition(offset: offset),
  );
  final globalTopLeft = editable.localToGlobal(localCaret.topLeft);
  return globalTopLeft & localCaret.size;
}

void main() {
  testWidgets('auto anchor uses the keyboard card for mobile Trigger contexts', (tester) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(triggers: [_mentionTrigger]);
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          controller: controller,
          triggers: const [_mentionTrigger],
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, _screenSize.width - 16);
    expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);
  });

  testWidgets('auto anchor uses the keyboard card for mobile Qualifier contexts', (tester) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Filter issues',
          controller: controller,
          qualifiers: const [_stateQualifier],
        ),
        platform: LdPlatform.android,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state:');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    var menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, _screenSize.width - 16);
    expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);

    // Fresh-token Qualifier context also uses the keyboard card on mobile.
    await tester.enterText(find.byType(TextField), 'sta');
    await tester.pumpAndSettle();
    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, _screenSize.width - 16);
    expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);
  });

  testWidgets('auto anchor stays field-anchored for desktop Qualifiers and caret-anchored for desktop Triggers', (
    tester,
  ) async {
    _setViewSize(tester, const Size(800, 800));
    final qualifierController = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 280,
          child: LdTypeahead(
            hint: 'Filter issues',
            controller: qualifierController,
            qualifiers: const [_stateQualifier],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();
    final fieldRect = tester.getRect(find.byType(LdInput));
    var menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(fieldRect.left, 0.5));
    expect(menuRect.top, fieldRect.bottom + 4);
    expect(menuRect.width, closeTo(fieldRect.width, 0.5));

    final triggerController = LdQueryEditingController(
      triggers: const [_mentionTrigger],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdTypeahead(
            hint: 'Mention someone',
            controller: triggerController,
            triggers: const [_mentionTrigger],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    final caretRect = _expectedCaretRect(tester);
    menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(caretRect.left, 1.5));
    expect(menuRect.top, closeTo(caretRect.bottom + 4, 1.5));
  });

  testWidgets('auto anchor falls back to context anchors on mobile without a soft keyboard', (
    tester,
  ) async {
    _setViewSize(tester, _screenSize);
    final qualifierController = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 280,
          child: LdTypeahead(
            hint: 'Filter issues',
            controller: qualifierController,
            qualifiers: const [_stateQualifier],
          ),
        ),
        platform: LdPlatform.ios,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();
    final fieldRect = tester.getRect(find.byType(LdInput));
    var menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(fieldRect.left, 0.5));
    expect(menuRect.top, fieldRect.bottom + 4);
    expect(menuRect.width, closeTo(fieldRect.width, 0.5));

    final triggerController = LdQueryEditingController(
      triggers: const [_mentionTrigger],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdTypeahead(
            hint: 'Mention someone',
            controller: triggerController,
            triggers: const [_mentionTrigger],
          ),
        ),
        platform: LdPlatform.ios,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    final caretRect = _expectedCaretRect(tester);
    menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, lessThanOrEqualTo(caretRect.left));
    expect(menuRect.width, closeTo(320, 0.5));
    expect(menuRect.top, closeTo(caretRect.bottom + 4, 1.5));
  });

  testWidgets('auto anchor uses the keyboard card on a compact landscape desktop viewport', (
    tester,
  ) async {
    _setViewSize(tester, const Size(800, 400));
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 280,
          child: LdTypeahead(
            hint: 'Filter issues',
            controller: controller,
            qualifiers: const [_stateQualifier],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, 800 - 16);
    expect(menuRect.bottom, 400 - 16);
  });

  testWidgets('auto anchor uses the keyboard card on a compact narrow desktop viewport', (
    tester,
  ) async {
    _setViewSize(tester, const Size(400, 800));
    final controller = LdQueryEditingController(
      triggers: const [_mentionTrigger],
    );
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          controller: controller,
          triggers: const [_mentionTrigger],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, 400 - 16);
    expect(menuRect.bottom, 800 - 16);
  });

  testWidgets('host override forces field anchoring on a compact desktop viewport', (
    tester,
  ) async {
    _setViewSize(tester, const Size(400, 800));
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 280,
          child: LdTypeahead(
            hint: 'Filter issues',
            anchor: LdTypeaheadAnchor.field,
            controller: controller,
            qualifiers: const [_stateQualifier],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();

    final fieldRect = tester.getRect(find.byType(LdInput));
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(fieldRect.left, 0.5));
    expect(menuRect.top, fieldRect.bottom + 4);
    expect(menuRect.width, closeTo(fieldRect.width, 0.5));
  });

  testWidgets('host override forces keyboard anchoring on desktop', (tester) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Filter issues',
          anchor: LdTypeaheadAnchor.keyboard,
          controller: controller,
          qualifiers: const [_stateQualifier],
        ),
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, _screenSize.width - 16);
    expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);
  });

  testWidgets('host override forces caret anchoring on mobile', (tester) async {
    _setViewSize(tester, const Size(800, 800));
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdTypeahead(
            hint: 'Filter issues',
            anchor: LdTypeaheadAnchor.caret,
            controller: controller,
            qualifiers: const [_stateQualifier],
          ),
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();

    final caretRect = _expectedCaretRect(tester);
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(caretRect.left, 1.5));
    expect(menuRect.top, closeTo(caretRect.bottom + 4, 1.5));
  });

  testWidgets('mobile keyboard card shows a hint header, themed shell, about four rows, and scrolls', (
    tester,
  ) async {
    _setViewSize(tester, _screenSize);
    final trigger = _manySuggestionsTrigger();
    final controller = LdQueryEditingController(triggers: [trigger]);
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          keyboardHintHeader: 'Tagging friends...',
          controller: controller,
          triggers: [trigger],
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();

    expect(find.text('Tagging friends...'), findsOneWidget);
    expect(find.text('People'), findsOneWidget);
    expect(find.text('Person 0'), findsOneWidget);
    expect(find.text('Role 0'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.byIcon(Icons.person), findsWidgets);

    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(
      menuRect.height,
      lessThanOrEqualTo(LdTypeaheadMenu.keyboardMaxHeight),
    );
    expect(
      menuRect.height,
      greaterThan(LdTypeaheadMenu.keyboardMaxHeight - 80),
    );

    final shellContainer = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(LdSuggestionMenu),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = shellContainer.decoration! as BoxDecoration;
    final theme = LdTheme.of(tester.element(find.byType(LdSuggestionMenu)));
    expect(decoration.color, theme.surface.withAlpha(255));
    expect(decoration.borderRadius, theme.radius(LdSize.m));
    expect(
      decoration.border,
      Border.all(color: theme.border, width: theme.borderWidth),
    );
    expect(decoration.boxShadow, [ldShadowSticky]);
    expect(shellContainer.clipBehavior, Clip.hardEdge);

    final scrollable = find.descendant(
      of: find.byType(LdSuggestionMenu),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));

    await tester.drag(scrollable, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));

    final lastRowRect = tester.getRect(find.text('Person 11'));
    final cardRect = tester.getRect(find.byType(LdSuggestionMenu));
    expect(lastRowRect.top, greaterThanOrEqualTo(cardRect.top));
    expect(lastRowRect.bottom, lessThanOrEqualTo(cardRect.bottom));
  });

  testWidgets('mobile keyboard card omits the hint header when not configured', (tester) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(triggers: [_mentionTrigger]);
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          controller: controller,
          triggers: const [_mentionTrigger],
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();

    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    expect(
      find.byKey(const ValueKey('typeaheadKeyboardHintHeader')),
      findsNothing,
    );
  });

  testWidgets(
      'Arrow/Tab navigation scrolls the selected row into view inside the mobile keyboard card and Enter accepts', (
    tester,
  ) async {
    _setViewSize(tester, _screenSize);
    final trigger = _manySuggestionsTrigger();
    final controller = LdQueryEditingController(triggers: [trigger]);
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          keyboardHintHeader: 'Tagging friends...',
          controller: controller,
          triggers: [trigger],
          focusNode: focusNode,
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    expect(focusNode.hasFocus, isTrue);

    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final cardRect = tester.getRect(find.byType(LdSuggestionMenu));
    final selectedRect = tester.getRect(find.text('Person 11'));
    expect(selectedRect.top, greaterThanOrEqualTo(cardRect.top));
    expect(selectedRect.bottom, lessThanOrEqualTo(cardRect.bottom));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.text, 'hi @person11 ');
    expect(find.byType(LdTypeaheadMenu), findsNothing);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('Escape closes the mobile keyboard card and tapping a Suggestion keeps the field focused', (
    tester,
  ) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(triggers: [_mentionTrigger]);
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      _wrap(
        LdTypeahead(
          hint: 'Mention someone',
          controller: controller,
          triggers: const [_mentionTrigger],
          focusNode: focusNode,
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    expect(focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(LdTypeaheadMenu), findsNothing);
    expect(controller.text, 'hi @');
    expect(focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), 'hi @ali');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();

    expect(controller.text, 'hi @alice ');
    expect(find.byType(LdTypeaheadMenu), findsNothing);
    expect(focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('auto anchor recomputes when viewInsets change while the menu is open', (
    tester,
  ) async {
    _setViewSize(tester, _screenSize);
    final viewInsets = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
    addTearDown(viewInsets.dispose);
    final controller = LdQueryEditingController(triggers: [_mentionTrigger]);
    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme()..platform = LdPlatform.ios,
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          builder: (context, navigator) {
            return ValueListenableBuilder<EdgeInsets>(
              valueListenable: viewInsets,
              builder: (context, insets, _) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(viewInsets: insets),
                  child: navigator!,
                );
              },
            );
          },
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Center(
              child: LdTypeahead(
                hint: 'Mention someone',
                keyboardHintHeader: 'Tagging friends...',
                controller: controller,
                triggers: const [_mentionTrigger],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    expect(find.text('Tagging friends...'), findsNothing);

    viewInsets.value = const EdgeInsets.only(bottom: _keyboardHeight);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    expect(find.text('Tagging friends...'), findsOneWidget);
    var menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, 16);
    expect(menuRect.right, _screenSize.width - 16);
    expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);

    viewInsets.value = EdgeInsets.zero;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(LdTypeaheadMenu), findsOneWidget);
    expect(find.text('Tagging friends...'), findsNothing);
    menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, isNot(16));
  });

  testWidgets('host override forces field anchoring on mobile', (tester) async {
    _setViewSize(tester, _screenSize);
    final controller = LdQueryEditingController(
      qualifiers: const [_stateQualifier],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 280,
          child: LdTypeahead(
            hint: 'Filter issues',
            anchor: LdTypeaheadAnchor.field,
            controller: controller,
            qualifiers: const [_stateQualifier],
          ),
        ),
        platform: LdPlatform.ios,
        viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'state');
    await tester.pumpAndSettle();

    final fieldRect = tester.getRect(find.byType(LdInput));
    final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
    expect(menuRect.left, closeTo(fieldRect.left, 0.5));
    expect(menuRect.top, fieldRect.bottom + 4);
    expect(menuRect.width, closeTo(fieldRect.width, 0.5));
  });
}
