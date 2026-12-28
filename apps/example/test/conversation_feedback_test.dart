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
  });
}
