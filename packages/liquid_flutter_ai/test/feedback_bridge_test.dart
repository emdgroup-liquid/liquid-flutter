import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/recording_feedback_backend.dart';

Widget _wrap(Widget child, {RecordingFeedbackBackend? backend}) {
  return LdThemeProvider(
    feedbackBackend: backend,
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  group('LdConversation feedback bridge', () {
    testWidgets('pending approval appended emits one thump', (tester) async {
      final backend = RecordingFeedbackBackend();
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'hello')],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 600,
            child: LdConversation(controller: controller),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      controller.appendItem(
        const LdApprovalItem(id: 'p1', title: 'Allow shell?'),
      );
      await tester.pump();

      expect(backend.events, [LdFeedbackEvent.thump]);
    });

    testWidgets(
      'non-pending approval, resolutions, and other pieces are silent',
      (tester) async {
        final backend = RecordingFeedbackBackend();
        final controller = LdConversationController(
          items: const [LdUserMessageItem(id: 'u1', text: 'hello')],
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 400,
              height: 600,
              child: LdConversation(controller: controller),
            ),
            backend: backend,
          ),
        );
        await tester.pump();

        controller.appendItem(
          const LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
        );
        controller.appendItem(
          const LdApprovalItem(
            id: 'p1',
            title: 'Already approved',
            status: LdApprovalStatus.approved,
          ),
        );
        await tester.pump();
        expect(backend.events, isEmpty);

        controller.appendItem(const LdApprovalItem(id: 'p2', title: 'Pending'));
        await tester.pump();
        expect(backend.events, [LdFeedbackEvent.thump]);
        backend.clear();

        controller.setItems(const [
          LdUserMessageItem(id: 'u1', text: 'hello'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
          LdApprovalItem(
            id: 'p1',
            title: 'Already approved',
            status: LdApprovalStatus.approved,
          ),
          LdApprovalItem(
            id: 'p2',
            title: 'Pending',
            status: LdApprovalStatus.approved,
          ),
        ]);
        await tester.pump();
        expect(backend.events, isEmpty);
      },
    );

    testWidgets(
      'seed history, async first load, prepend, reorder, swap silent',
      (tester) async {
        final backend = RecordingFeedbackBackend();
        final seeded = LdConversationController(
          items: const [
            LdUserMessageItem(id: 'u1', text: 'hello'),
            LdApprovalItem(id: 'p1', title: 'Pending'),
            LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
          ],
        );
        addTearDown(seeded.dispose);

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 400,
              height: 600,
              child: LdConversation(controller: seeded),
            ),
            backend: backend,
          ),
        );
        await tester.pump();
        expect(backend.events, isEmpty);

        seeded.setItems(const [
          LdSystemPromptItem(id: 's1', content: 'older'),
          LdUserMessageItem(id: 'u1', text: 'hello'),
          LdApprovalItem(id: 'p1', title: 'Pending'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
        ]);
        seeded.setItems(const [
          LdSystemPromptItem(id: 's1', content: 'older'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
          LdApprovalItem(id: 'p1', title: 'Pending'),
          LdUserMessageItem(id: 'u1', text: 'hello'),
        ]);
        seeded.setItems(const [
          LdSystemPromptItem(id: 's1', content: 'older'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
          LdApprovalItem(id: 'p1', title: 'Pending'),
          LdSystemPromptItem(id: 's2', content: 'swapped'),
        ]);
        seeded.setItems(const []);
        await tester.pump();
        expect(backend.events, isEmpty);

        final asyncLoad = LdConversationController();
        addTearDown(asyncLoad.dispose);
        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 400,
              height: 600,
              child: LdConversation(controller: asyncLoad),
            ),
            backend: backend,
          ),
        );
        await tester.pump();

        asyncLoad.setItems(const [
          LdApprovalItem(id: 'p1', title: 'Loaded pending approval'),
        ]);
        await tester.pump();
        expect(backend.events, isEmpty);
      },
    );

    testWidgets('finishTurn emits one thump', (tester) async {
      final backend = RecordingFeedbackBackend();
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'hello')],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 600,
            child: LdConversation(controller: controller),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      controller.beginTurn();
      controller.finishTurn();
      controller.finishTurn();
      await tester.pump();

      expect(backend.events, [LdFeedbackEvent.thump]);
    });

    testWidgets('cancelled turn ends silently while normal completion thumps', (
      tester,
    ) async {
      final backend = RecordingFeedbackBackend();
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'hello')],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 600,
            child: LdConversation(controller: controller),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      controller.beginTurn();
      controller.finishTurn(cancelled: true);
      await tester.pump();

      expect(controller.isTurnActive, isFalse);
      expect(backend.events, isEmpty);

      controller.beginTurn();
      controller.finishTurn();
      await tester.pump();

      expect(backend.events, [LdFeedbackEvent.thump]);
    });
  });

  group('LdAgentTaskPanel feedback bridge', () {
    testWidgets('tasks added emit one tap per task', (tester) async {
      final backend = RecordingFeedbackBackend();
      final controller = LdAgentTaskPanelController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 600,
            child: LdAgentTaskPanel(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'Search'),
        LdAgentTask(id: 'b', label: 'Draft'),
        LdAgentTask(id: 'c', label: 'Deliver'),
      ]);
      await tester.pump();

      expect(backend.events, [
        LdFeedbackEvent.tap,
        LdFeedbackEvent.tap,
        LdFeedbackEvent.tap,
      ]);
    });

    testWidgets(
      'done transition emits tap; seed and other transitions silent',
      (tester) async {
        final backend = RecordingFeedbackBackend();
        final controller = LdAgentTaskPanelController(
          tasks: const [
            LdAgentTask(
              id: 'a',
              label: 'Search',
              status: LdAgentTaskStatus.inProgress,
            ),
            LdAgentTask(
              id: 'b',
              label: 'Seed done',
              status: LdAgentTaskStatus.done,
            ),
          ],
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 400,
              height: 600,
              child: LdAgentTaskPanel(
                controller: controller,
                child: const SizedBox.expand(),
              ),
            ),
            backend: backend,
          ),
        );
        await tester.pump();
        expect(backend.events, isEmpty);

        controller.setTasks(const [
          LdAgentTask(
            id: 'a',
            label: 'Search',
            status: LdAgentTaskStatus.failed,
          ),
          LdAgentTask(
            id: 'b',
            label: 'Seed done',
            status: LdAgentTaskStatus.done,
          ),
        ]);
        controller.setTasks(const [
          LdAgentTask(
            id: 'a',
            label: 'Search',
            status: LdAgentTaskStatus.pending,
          ),
          LdAgentTask(
            id: 'b',
            label: 'Seed done',
            status: LdAgentTaskStatus.done,
          ),
        ]);
        await tester.pump();
        expect(backend.events, isEmpty);

        controller.setTasks(const [
          LdAgentTask(id: 'a', label: 'Search', status: LdAgentTaskStatus.done),
          LdAgentTask(
            id: 'b',
            label: 'Seed done',
            status: LdAgentTaskStatus.done,
          ),
        ]);
        await tester.pump();
        expect(backend.events, [LdFeedbackEvent.tap]);
      },
    );
  });

  group('LdComposeBar feedback bridge', () {
    testWidgets('stop button request emits cancel', (tester) async {
      final backend = RecordingFeedbackBackend();
      var stops = 0;
      final controller = LdComposeBarController(
        isBusy: true,
        onStop: () => stops++,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('ld-compose-stop')));
      await tester.pump();

      expect(stops, 1);
      expect(backend.events, [LdFeedbackEvent.cancel]);
    });

    testWidgets('menu Stop emits one cancel', (tester) async {
      final backend = RecordingFeedbackBackend();
      var stops = 0;
      final controller = LdComposeBarController(
        isBusy: true,
        onStop: () => stops++,
      );
      addTearDown(controller.dispose);
      controller.text = 'steer this';

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pumpAndSettle();
      backend.clear();
      await tester.tap(find.byKey(const ValueKey('ld-compose-menu-stop')));
      await tester.pumpAndSettle();

      expect(stops, 1);
      expect(backend.events, [LdFeedbackEvent.cancel]);
    });

    testWidgets('send now interrupts silently with no feedback', (
      tester,
    ) async {
      final backend = RecordingFeedbackBackend();
      var stops = 0;
      final sent = <String>[];
      final controller = LdComposeBarController(
        isBusy: true,
        onStop: () => stops++,
        onSend: sent.add,
      );
      addTearDown(controller.dispose);
      controller.text = 'send now';

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pumpAndSettle();
      backend.clear();
      await tester.tap(find.byKey(const ValueKey('ld-compose-menu-send-now')));
      await tester.pumpAndSettle();

      expect(stops, 1);
      expect(sent, ['send now']);
      expect(backend.events, isEmpty);
    });

    testWidgets('normal send and busy steer are silent', (tester) async {
      final backend = RecordingFeedbackBackend();
      var stops = 0;
      final sent = <String>[];
      final controller = LdComposeBarController(
        isBusy: true,
        onStop: () => stops++,
        onSend: sent.add,
      );
      addTearDown(controller.dispose);
      controller.text = 'steer';

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();

      expect(sent, ['steer']);
      expect(stops, 0);
      expect(backend.events, isEmpty);

      controller.setBusy(false);
      controller.text = 'plain';
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();

      expect(sent, ['steer', 'plain']);
      expect(stops, 0);
      expect(backend.events, isEmpty);
    });

    testWidgets('busy, draft, and attachments state are driven by controller', (
      tester,
    ) async {
      final backend = RecordingFeedbackBackend();
      final controller = LdComposeBarController(isBusy: true, onStop: () {});
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('ld-compose-stop')), findsOneWidget);

      controller.text = 'draft';
      await tester.pump();
      expect(find.byKey(const ValueKey('ld-compose-send')), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-compose-stop')), findsNothing);

      controller.clearText();
      controller.setBusy(false);
      await tester.pump();
      expect(find.byKey(const ValueKey('ld-compose-send')), findsNothing);

      controller.addAttachment(
        const LdComposeAttachment(id: 'a1', name: 'notes.md'),
      );
      await tester.pump();
      expect(find.text('notes.md'), findsOneWidget);
      expect(backend.events, isEmpty);
    });

    testWidgets('unmounted controller emits no feedback', (tester) async {
      final backend = RecordingFeedbackBackend();
      var stops = 0;
      final controller = LdComposeBarController(onStop: () => stops++);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
          backend: backend,
        ),
      );
      await tester.pump();
      await tester.pumpWidget(_wrap(const SizedBox.shrink(), backend: backend));

      controller.requestStop();
      await tester.pump();

      expect(stops, 1);
      expect(backend.events, isEmpty);
    });
  });

  group('widgets auto-provide controllers to their subtree', () {
    testWidgets('LdConversation provides its controller', (tester) async {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      LdConversationController? provided;

      await tester.pumpWidget(
        _wrap(
          LdConversation(
            controller: controller,
            empty: Builder(
              builder: (context) {
                provided = Provider.of<LdConversationController>(
                  context,
                  listen: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(provided, same(controller));
    });

    testWidgets('LdAgentTaskPanel provides its controller', (tester) async {
      final controller = LdAgentTaskPanelController();
      addTearDown(controller.dispose);
      LdAgentTaskPanelController? provided;

      await tester.pumpWidget(
        _wrap(
          LdAgentTaskPanel(
            controller: controller,
            child: Builder(
              builder: (context) {
                provided = Provider.of<LdAgentTaskPanelController>(
                  context,
                  listen: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(provided, same(controller));
    });

    testWidgets('LdComposeBar provides its controller', (tester) async {
      final controller = LdComposeBarController();
      addTearDown(controller.dispose);
      LdComposeBarController? provided;

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: Builder(
                builder: (context) {
                  provided = Provider.of<LdComposeBarController>(
                    context,
                    listen: false,
                  );
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );

      expect(provided, same(controller));
    });
  });
}
