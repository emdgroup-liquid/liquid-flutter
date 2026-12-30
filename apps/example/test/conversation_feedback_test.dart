import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/components/interaction/conversation.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_feedback.dart';

Widget _app({
  required LdFeedbackController feedbackController,
  LdFeedbackBackend? coreBackend,
}) {
  return LdThemeProvider(
    theme: LdTheme(),
    feedbackBackend: coreBackend,
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
      home: ConversationDemo(feedbackController: feedbackController),
    ),
  );
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
    setResumedLifecycle();
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets('demo provides its feedback controller and wires AI controllers', (tester) async {
    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback));
    await tester.pumpAndSettle();

    final provider = tester.widget<LdFeedbackProvider>(find.byType(LdFeedbackProvider));
    expect(provider.controller, same(feedback));

    final taskPanel = tester.widget<LdAgentTaskPanel>(find.byType(LdAgentTaskPanel));
    expect(taskPanel.controller, isA<LdAgentTaskPanelController>());

    final conversation = tester.widget<LdConversation>(find.byType(LdConversation));
    expect(conversation.controller, isA<LdConversationController>());
    expect(conversation.controller.items, isNotEmpty);

    final composeBar = tester.widget<LdComposeBar>(find.byType(LdComposeBar));
    expect(composeBar.controller, isA<LdComposeBarController>());
    expect(composeBar.controller.textController, isA<LdReferenceEditingController>());
  });

  testWidgets('Sounds and Haptics toggles update the feedback controller', (tester) async {
    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback));
    await tester.pumpAndSettle();

    const soundsKey = ValueKey('conversation-sounds-toggle');
    const hapticsKey = ValueKey('conversation-haptics-toggle');

    expect(tester.widget<LdToggle>(find.byKey(soundsKey)).checked, isTrue);
    expect(tester.widget<LdToggle>(find.byKey(hapticsKey)).checked, isTrue);

    await tester.tap(find.byKey(soundsKey));
    await tester.pump();
    expect(feedback.soundsEnabled, isFalse);
    expect(tester.widget<LdToggle>(find.byKey(soundsKey)).checked, isFalse);

    await tester.tap(find.byKey(hapticsKey));
    await tester.pump();
    expect(feedback.hapticsEnabled, isFalse);
    expect(tester.widget<LdToggle>(find.byKey(hapticsKey)).checked, isFalse);

    await tester.tap(find.byKey(soundsKey));
    await tester.pump();
    expect(feedback.soundsEnabled, isTrue);
  });

  testWidgets('stopping a turn finishes the turn lifecycle and allows a restart', (tester) async {
    final feedback = createTestFeedbackController();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback));
    await tester.pumpAndSettle();

    final conversation = tester.widget<LdConversation>(find.byType(LdConversation));
    final conversationController = conversation.controller;
    final events = <LdConversationEvent>[];
    final sub = conversationController.events.listen(events.add);
    addTearDown(sub.cancel);

    expect(conversationController.isTurnActive, isFalse);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(conversationController.isTurnActive, isTrue);
    expect(find.byKey(const ValueKey('ld-compose-stop')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
    await tester.pump();

    expect(conversationController.isTurnActive, isFalse);
    expect(events.whereType<LdTurnFinished>(), hasLength(1));

    // Drain pending simulated stream delays from the stopped turn.
    await tester.pump(const Duration(seconds: 2));

    await tester.enterText(find.byType(TextField), 'again');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(conversationController.isTurnActive, isTrue);

    await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
    await tester.pump();

    expect(conversationController.isTurnActive, isFalse);
    expect(events.whereType<LdTurnFinished>(), hasLength(2));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('controller transitions emit cues through the demo feedback provider', (tester) async {
    final sound = FakeSoundBackend();
    final feedback = createTestFeedbackController(soundBackend: sound);
    final coreBackend = RecordingFeedbackBackend();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback, coreBackend: coreBackend));
    await tester.pumpAndSettle();

    final taskPanel = tester.widget<LdAgentTaskPanel>(find.byType(LdAgentTaskPanel));
    taskPanel.controller.setTasks(const [
      LdAgentTask(id: 'a', label: 'Search'),
    ]);
    await tester.pump();
    await tester.pump();

    expect(sound.playedKeys, hasLength(1));
    expect(sound.playedKeys.single, startsWith('tap_'));
    expect(coreBackend.haptics, [HapticsType.light]);

    sound.playedKeys.clear();
    coreBackend.haptics.clear();
    final conversationController = tester.widget<LdConversation>(find.byType(LdConversation)).controller;
    conversationController.beginTurn();
    conversationController.finishTurn();
    await tester.pump();
    await tester.pump();

    expect(sound.playedKeys, hasLength(1));
    expect(sound.playedKeys.single, startsWith('thump_'));
    expect(coreBackend.haptics, [HapticsType.medium]);
  });

  testWidgets('busy Stop emits only the cancel cue and ends the turn', (tester) async {
    final sound = FakeSoundBackend();
    final feedback = createTestFeedbackController(soundBackend: sound);
    final coreBackend = RecordingFeedbackBackend();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback, coreBackend: coreBackend));
    await tester.pumpAndSettle();

    final conversationController = tester.widget<LdConversation>(find.byType(LdConversation)).controller;
    final events = <LdConversationEvent>[];
    final sub = conversationController.events.listen(events.add);
    addTearDown(sub.cancel);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(conversationController.isTurnActive, isTrue);
    expect(find.byKey(const ValueKey('ld-compose-stop')), findsOneWidget);

    sound.playedKeys.clear();
    coreBackend.haptics.clear();
    coreBackend.events.clear();
    await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
    await tester.pump();
    await tester.pump();

    expect(conversationController.isTurnActive, isFalse);
    final finished = events.whereType<LdTurnFinished>().toList();
    expect(finished, hasLength(1));
    expect(finished.single.cancelled, isTrue);
    expect(sound.playedKeys, hasLength(1));
    expect(sound.playedKeys.single, startsWith('cancel_'));
    expect(sound.playedKeys.where((key) => key.startsWith('thump_')), isEmpty);
    expect(coreBackend.haptics, [HapticsType.soft]);

    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('busy Send now interrupts silently', (tester) async {
    final sound = FakeSoundBackend();
    final feedback = createTestFeedbackController(soundBackend: sound);
    final coreBackend = RecordingFeedbackBackend();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(_app(feedbackController: feedback, coreBackend: coreBackend));
    await tester.pumpAndSettle();

    final conversationController = tester.widget<LdConversation>(find.byType(LdConversation)).controller;
    final events = <LdConversationEvent>[];
    final sub = conversationController.events.listen(events.add);
    addTearDown(sub.cancel);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(conversationController.isTurnActive, isTrue);

    await tester.enterText(find.byType(TextField), 'interrupt now');
    await tester.pump();
    expect(find.byKey(const ValueKey('ld-compose-send')), findsOneWidget);
    await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ld-compose-menu-send-now')), findsOneWidget);

    sound.playedKeys.clear();
    coreBackend.haptics.clear();
    coreBackend.events.clear();
    final finishedBefore = events.whereType<LdTurnFinished>().length;
    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-send-now')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(sound.playedKeys, isEmpty);
    expect(coreBackend.haptics, isEmpty);
    final finished = events.whereType<LdTurnFinished>().skip(finishedBefore).toList();
    expect(finished, hasLength(1));
    expect(finished.single.cancelled, isTrue);

    // The send-now message starts a fresh turn once submitted.
    await tester.pump(const Duration(milliseconds: 400));
    expect(conversationController.isTurnActive, isTrue);
    await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
