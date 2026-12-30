import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/components/interaction/conversation.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_feedback.dart';

const _fileActionKey = ValueKey('conversation-reference-file');
const _dismissKey = ValueKey('ld-reference-chip-dismiss');
const _seededExcerptStart = 'Version 23.0.0 adds conversation UI pieces';

Widget _app(LdFeedbackController feedbackController) {
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
      home: ConversationDemo(feedbackController: feedbackController),
    ),
  );
}

void _setSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

LdReferenceEditingController _composeController(WidgetTester tester) {
  final field = tester.widget<TextField>(find.byType(TextField));
  return field.controller! as LdReferenceEditingController;
}

Finder _seededFinder() =>
    find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains(_seededExcerptStart));

Future<RenderParagraph> _seededParagraph(WidgetTester tester) async {
  final finder = _seededFinder();
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  return tester.renderObject<RenderParagraph>(finder);
}

Offset _offsetFor(RenderParagraph paragraph, int index) {
  const caret = Rect.fromLTWH(0, 0, 2, 20);
  final local = paragraph.getOffsetForCaret(TextPosition(offset: index), caret);
  return paragraph.localToGlobal(local + const Offset(0, 1));
}

Future<void> _selectSeededText(WidgetTester tester) async {
  final paragraph = await _seededParagraph(tester);
  final end = paragraph.text.toPlainText().indexOf('animation.') + 'animation.'.length;
  final gesture = await tester.startGesture(_offsetFor(paragraph, 0), kind: PointerDeviceKind.mouse);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(_offsetFor(paragraph, end));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

Future<void> _pressCaptureChord(WidgetTester tester) async {
  final modifier = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

void _setPlatform(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets('desktop: file action inserts a dismissible chip and quoted text '
      'captures via the shortcut into the compose field', (tester) async {
    _setPlatform(TargetPlatform.macOS);
    _setSurface(tester, const Size(1280, 900));

    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);
    await tester.pumpWidget(_app(feedback));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_fileActionKey));
    await tester.pump();

    final controller = _composeController(tester);
    expect(controller.text, contains('@lib/src/event.tl:19'));
    expect(find.text('event.tl (19)'), findsOneWidget);
    expect(find.byType(LdReferenceChip), findsOneWidget);

    await _selectSeededText(tester);
    await _pressCaptureChord(tester);
    await tester.pump();

    expect(controller.text, contains('#ld-ref:a1'));
    expect(controller.references, hasLength(2));
    expect(controller.references.last, isA<LdTextReference>());
    expect(find.byType(LdReferenceChip), findsNWidgets(2));

    await tester.tap(find.byKey(_dismissKey).first);
    await tester.pump();
    expect(controller.text, isNot(contains('@lib/src/event.tl:19')));
    expect(controller.text, contains('#ld-ref:a1'));

    await tester.tap(find.byKey(_dismissKey).first);
    await tester.pump();
    expect(controller.text.trim(), isEmpty);
    expect(find.byType(LdReferenceChip), findsNothing);
  });

  testWidgets('mobile: context menu adds selected reply text as a chip', (tester) async {
    _setPlatform(TargetPlatform.android);
    _setSurface(tester, const Size(390, 844));

    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);
    await tester.pumpWidget(_app(feedback));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _selectSeededText(tester);
    final paragraph = await _seededParagraph(tester);
    await tester.tapAt(_offsetFor(paragraph, 8), buttons: kSecondaryButton);
    await tester.pumpAndSettle();

    expect(find.text('Add reference'), findsOneWidget);
    await tester.tap(find.text('Add reference'));
    await tester.pump();

    final controller = _composeController(tester);
    expect(controller.text, contains('#ld-ref:a1'));
    expect(find.byType(LdReferenceChip), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sending both reference kinds renders chips in the user bubble', (tester) async {
    _setPlatform(TargetPlatform.macOS);
    _setSurface(tester, const Size(1280, 900));

    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);
    await tester.pumpWidget(_app(feedback));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_fileActionKey));
    await tester.pump();
    await _selectSeededText(tester);
    await _pressCaptureChord(tester);
    await tester.pump();
    expect(_composeController(tester).references, hasLength(2));

    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(LdUserBubble), findsNWidgets(2));
    final sentBubble = find.byType(LdUserBubble).last;
    expect(find.descendant(of: sentBubble, matching: find.byType(LdReferenceChip)), findsNWidgets(2));
    expect(_composeController(tester).text, isEmpty);

    // Stop the simulated agent turn and let its pending delay elapse.
    await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
