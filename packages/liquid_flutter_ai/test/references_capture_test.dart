import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(body: child),
    ),
  );
}

RenderParagraph _paragraphFor(WidgetTester tester, String text) {
  final richText = find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  );
  expect(richText, findsOneWidget);
  return tester.renderObject<RenderParagraph>(richText);
}

Offset _offsetFor(RenderParagraph paragraph, int index) {
  const caret = Rect.fromLTWH(0, 0, 2, 20);
  final local = paragraph.getOffsetForCaret(TextPosition(offset: index), caret);
  return paragraph.localToGlobal(local + const Offset(0, 1));
}

Future<void> _dragSelect(
  WidgetTester tester,
  String text, {
  int start = 0,
  int? end,
}) async {
  final paragraph = _paragraphFor(tester, text);
  final gesture = await tester.startGesture(
    _offsetFor(paragraph, start),
    kind: PointerDeviceKind.mouse,
  );
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(_offsetFor(paragraph, end ?? text.length));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

Future<void> _pressCaptureChord(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  group('LdReferenceCapture', () {
    testWidgets(
      'drag-select then chord fires onAddReference once with messageId and '
      'normalized excerpt',
      (tester) async {
        final captured = <LdTextReference>[];

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 600,
              child: LdAgentMarkdownReply(
                markdown: 'Alpha beta gamma',
                messageId: 'msg-1',
                onAddReference: captured.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _dragSelect(tester, 'Alpha beta gamma');
        await _pressCaptureChord(tester);

        expect(captured, [
          const LdTextReference(
            messageId: 'msg-1',
            excerpt: 'Alpha beta gamma',
          ),
        ]);
      },
    );

    testWidgets('configured activator replaces the default chord', (
      tester,
    ) async {
      final captured = <LdTextReference>[];
      const activator = SingleActivator(LogicalKeyboardKey.keyR, alt: true);

      await tester.pumpWidget(
        _wrap(
          LdReferenceCapture(
            messageId: 'msg-1',
            activator: activator,
            onAddReference: captured.add,
            child: const SizedBox(width: 600, child: Text('Alpha beta gamma')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, 'Alpha beta gamma');
      await _pressCaptureChord(tester);
      expect(captured, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();

      expect(captured, [
        const LdTextReference(messageId: 'msg-1', excerpt: 'Alpha beta gamma'),
      ]);
    });

    testWidgets('context menu has Add reference and captures selection', (
      tester,
    ) async {
      final captured = <LdTextReference>[];

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 600,
            child: LdAgentMarkdownReply(
              markdown: 'Alpha beta gamma',
              messageId: 'msg-7',
              onAddReference: captured.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, 'Alpha beta gamma');
      final paragraph = _paragraphFor(tester, 'Alpha beta gamma');
      await tester.tapAt(_offsetFor(paragraph, 4), buttons: kSecondaryButton);
      await tester.pumpAndSettle();

      expect(find.text('Add reference'), findsOneWidget);
      expect(find.text('Select all'), findsOneWidget);

      await tester.tap(find.text('Add reference'));
      await tester.pump();

      expect(captured, [
        const LdTextReference(messageId: 'msg-7', excerpt: 'Alpha beta gamma'),
      ]);
    });

    testWidgets('empty selection does nothing', (tester) async {
      final captured = <LdTextReference>[];

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 600,
            child: LdAgentMarkdownReply(
              markdown: 'Alpha beta gamma',
              messageId: 'msg-1',
              onAddReference: captured.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _pressCaptureChord(tester);

      expect(captured, isEmpty);
    });

    testWidgets('whitespace-only selection does nothing', (tester) async {
      final captured = <LdTextReference>[];

      await tester.pumpWidget(
        _wrap(
          LdReferenceCapture(
            messageId: 'msg-1',
            onAddReference: captured.add,
            child: const SizedBox(width: 600, child: Text('Alpha   beta')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, 'Alpha   beta', start: 5, end: 8);
      await _pressCaptureChord(tester);

      expect(captured, isEmpty);
    });

    testWidgets('captured excerpt collapses newlines', (tester) async {
      final captured = <LdTextReference>[];
      const text = 'first line\nsecond line';

      await tester.pumpWidget(
        _wrap(
          LdReferenceCapture(
            messageId: 'msg-1',
            onAddReference: captured.add,
            child: const SizedBox(width: 600, child: Text(text)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, text);
      await _pressCaptureChord(tester);

      expect(captured, [
        const LdTextReference(
          messageId: 'msg-1',
          excerpt: 'first line second line',
        ),
      ]);
      expect(captured.single.excerpt, isNot(contains('\n')));
    });

    testWidgets('captured excerpt respects the length cap', (tester) async {
      final captured = <LdTextReference>[];
      final text = 'a' * 250;

      await tester.pumpWidget(
        _wrap(
          LdReferenceCapture(
            messageId: 'msg-1',
            onAddReference: captured.add,
            child: SizedBox(width: 600, child: Text(text)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, text);
      await _pressCaptureChord(tester);

      expect(captured, hasLength(1));
      expect(captured.single.excerpt, '${'a' * 199}…');
      expect(captured.single.excerpt.length, 200);
    });

    testWidgets(
      'agent reply contains exactly one SelectionArea when capture enabled',
      (tester) async {
        final captured = <LdTextReference>[];

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 600,
              child: LdAgentMarkdownReply(
                markdown: 'Alpha beta gamma',
                messageId: 'msg-1',
                onAddReference: captured.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LdReferenceCapture), findsOneWidget);
        expect(find.byType(SelectionArea), findsOneWidget);
      },
    );

    testWidgets('agent reply keeps one SelectionArea without capture', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 600,
            child: LdAgentMarkdownReply(markdown: 'Alpha beta gamma'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LdReferenceCapture), findsNothing);
      expect(find.byType(SelectionArea), findsOneWidget);
    });

    testWidgets('LdConversation auto-wires agent items with item id', (
      tester,
    ) async {
      final captured = <LdTextReference>[];

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 600,
            height: 500,
            child: LdConversation(
              controller: LdConversationController(
                items: const [
                  LdAgentMarkdownItem(
                    id: 'agent-42',
                    markdown: 'Alpha beta gamma',
                  ),
                ],
              ),
              onAddReference: captured.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, 'Alpha beta gamma');
      await _pressCaptureChord(tester);

      expect(captured, [
        const LdTextReference(
          messageId: 'agent-42',
          excerpt: 'Alpha beta gamma',
        ),
      ]);
    });

    testWidgets('chord does not fire capture while compose TextField focused', (
      tester,
    ) async {
      final captured = <LdTextReference>[];
      final controller = TextEditingController();

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              SizedBox(
                width: 600,
                child: LdAgentMarkdownReply(
                  markdown: 'Alpha beta gamma',
                  messageId: 'msg-1',
                  onAddReference: captured.add,
                ),
              ),
              TextField(controller: controller),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _dragSelect(tester, 'Alpha beta gamma');
      await tester.tap(find.byType(TextField));
      await tester.pump();

      await _pressCaptureChord(tester);

      expect(captured, isEmpty);
    });
  });
}
