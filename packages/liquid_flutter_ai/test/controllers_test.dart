import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';

void main() {
  group('LdConversationController', () {
    test('seed initial items are silent and later appends emit', () {
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'one')],
      );
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const [
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      ]);

      expect(events, hasLength(1));
      final event = events.single;
      expect(event, isA<LdPieceAppended>());
      expect((event as LdPieceAppended).item.id, 'a1');
      expect(controller.items.map((item) => item.id), ['u1', 'a1']);
    });

    test('first non-empty list after starting empty is a silent seed', () {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const [
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      ]);
      expect(events, isEmpty);

      controller.setItems(const [
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
        LdUserMessageItem(id: 'u2', text: 'three'),
      ]);

      expect(events, hasLength(1));
      expect((events.single as LdPieceAppended).item.id, 'u2');
    });

    test('append-only suffix growth emits one event per appended item', () {
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'one')],
      );
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const [
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
        LdToolCallItem(id: 't1', name: 'bash', toolCallId: 'tc1'),
      ]);

      expect(events.map((e) => (e as LdPieceAppended).item.id), ['a1', 't1']);
    });

    test('prepend, reorder, swap, status update, and clear are silent', () {
      final controller = LdConversationController(
        items: const [
          LdUserMessageItem(id: 'u1', text: 'one'),
          LdApprovalItem(id: 'p1', title: 'Allow?'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
        ],
      );
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const [
        LdSystemPromptItem(id: 's1', content: 'context'),
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdApprovalItem(id: 'p1', title: 'Allow?'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      ]);
      controller.setItems(const [
        LdSystemPromptItem(id: 's1', content: 'context'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
        LdApprovalItem(id: 'p1', title: 'Allow?'),
        LdUserMessageItem(id: 'u1', text: 'one'),
      ]);
      controller.setItems(const [
        LdSystemPromptItem(id: 's1', content: 'context'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
        LdApprovalItem(
          id: 'p1',
          title: 'Allow?',
          status: LdApprovalStatus.approved,
        ),
        LdUserMessageItem(id: 'u1', text: 'one'),
      ]);
      controller.setItems(const [
        LdAgentMarkdownItem(id: 'x1', markdown: 'swapped'),
        LdApprovalItem(id: 'p1', title: 'Allow?'),
        LdUserMessageItem(id: 'u1', text: 'one'),
        LdSystemPromptItem(id: 's1', content: 'context'),
      ]);
      controller.setItems(const []);
      expect(events, isEmpty);
      expect(controller.items, isEmpty);
    });

    test('appendItem seeds silently then emits once seeded', () {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.appendItem(const LdUserMessageItem(id: 'u1', text: 'one'));
      expect(events, isEmpty);

      controller.appendItem(
        const LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      );
      expect(events, hasLength(1));
      expect((events.single as LdPieceAppended).item.id, 'a1');
      expect(controller.items.map((item) => item.id), ['u1', 'a1']);
    });

    test('appendItem after clear emits once seeded', () {
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'one')],
      );
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const []);
      expect(events, isEmpty);

      controller.appendItem(
        const LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      );
      expect(events, hasLength(1));
      expect((events.single as LdPieceAppended).item.id, 'a1');
      expect(controller.items.map((item) => item.id), ['a1']);
    });

    test('setItems after clear emits appended items once seeded', () {
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'one')],
      );
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.setItems(const []);
      controller.setItems(const [
        LdUserMessageItem(id: 'u2', text: 'fresh'),
        LdAgentMarkdownItem(id: 'a1', markdown: 'two'),
      ]);

      expect(events.map((event) => (event as LdPieceAppended).item.id), [
        'u2',
        'a1',
      ]);
    });

    test('beginTurn/finishTurn transitions and emits TurnFinished once', () {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      expect(controller.isTurnActive, isFalse);
      controller.finishTurn();
      expect(events, isEmpty);

      controller.beginTurn();
      expect(controller.isTurnActive, isTrue);
      controller.finishTurn();
      expect(controller.isTurnActive, isFalse);
      expect(events, hasLength(1));
      expect(events.single, isA<LdTurnFinished>());

      controller.finishTurn();
      expect(events, hasLength(1));

      controller.beginTurn();
      controller.finishTurn();
      expect(events, hasLength(2));
      expect(events.last, isA<LdTurnFinished>());
    });

    test('finishTurn distinguishes cancelled turns and stays once-only', () {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      final events = <LdConversationEvent>[];
      controller.events.listen(events.add);

      controller.beginTurn();
      controller.finishTurn(cancelled: true);
      expect(controller.isTurnActive, isFalse);
      expect(events, hasLength(1));
      expect((events.single as LdTurnFinished).cancelled, isTrue);

      controller.finishTurn(cancelled: true);
      expect(events, hasLength(1));

      controller.beginTurn();
      controller.finishTurn();
      expect(events, hasLength(2));
      expect((events.last as LdTurnFinished).cancelled, isFalse);
    });

    test('setItems notifies listeners', () {
      final controller = LdConversationController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.setItems(const [LdUserMessageItem(id: 'u1', text: 'hi')]);
      expect(notifications, 1);
    });

    test('events stream is broadcast', () {
      final controller = LdConversationController(
        items: const [LdUserMessageItem(id: 'u1', text: 'hi')],
      );
      addTearDown(controller.dispose);
      final a = <LdConversationEvent>[];
      final b = <LdConversationEvent>[];
      controller.events.listen(a.add);
      controller.events.listen(b.add);

      controller.appendItem(const LdAgentMarkdownItem(id: 'a1', markdown: 'x'));

      expect(a, hasLength(1));
      expect(b, hasLength(1));
    });
  });

  group('LdAgentTaskPanelController', () {
    test('initial tasks seed silently', () {
      final controller = LdAgentTaskPanelController(
        tasks: const [
          LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.pending),
          LdAgentTask(id: 'b', label: 'B', status: LdAgentTaskStatus.done),
        ],
      );
      addTearDown(controller.dispose);
      final events = <LdAgentTaskPanelEvent>[];
      controller.events.listen(events.add);

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.pending),
        LdAgentTask(id: 'b', label: 'B', status: LdAgentTaskStatus.done),
      ]);
      expect(events, isEmpty);
    });

    test('batch add emits TaskAdded per new id in order', () {
      final controller = LdAgentTaskPanelController();
      addTearDown(controller.dispose);
      final events = <LdAgentTaskPanelEvent>[];
      controller.events.listen(events.add);

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A'),
        LdAgentTask(id: 'b', label: 'B'),
        LdAgentTask(id: 'c', label: 'C'),
      ]);

      expect(events, hasLength(3));
      expect(events.map((e) => (e as TaskAdded).task.id), ['a', 'b', 'c']);
    });

    test('transition to done emits TaskCompleted once per transition', () {
      final controller = LdAgentTaskPanelController(
        tasks: const [
          LdAgentTask(
            id: 'a',
            label: 'A',
            status: LdAgentTaskStatus.inProgress,
          ),
        ],
      );
      addTearDown(controller.dispose);
      final events = <LdAgentTaskPanelEvent>[];
      controller.events.listen(events.add);

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
      ]);
      expect(events, hasLength(1));
      expect((events.single as TaskCompleted).task.id, 'a');

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
      ]);
      expect(events, hasLength(1));

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.pending),
      ]);
      expect(events, hasLength(1));

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
      ]);
      expect(events, hasLength(2));
    });

    test('failed, pending, in-progress, and removals are silent', () {
      final controller = LdAgentTaskPanelController(
        tasks: const [
          LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.pending),
        ],
      );
      addTearDown(controller.dispose);
      final events = <LdAgentTaskPanelEvent>[];
      controller.events.listen(events.add);

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.failed),
      ]);
      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.pending),
      ]);
      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.inProgress),
      ]);
      controller.setTasks(const []);
      expect(events, isEmpty);
    });

    test('new task already done only emits TaskAdded', () {
      final controller = LdAgentTaskPanelController();
      addTearDown(controller.dispose);
      final events = <LdAgentTaskPanelEvent>[];
      controller.events.listen(events.add);

      controller.setTasks(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
      ]);
      expect(events, hasLength(1));
      expect(events.single, isA<TaskAdded>());
    });

    test('setTasks notifies listeners', () {
      final controller = LdAgentTaskPanelController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.setTasks(const [LdAgentTask(id: 'a', label: 'A')]);
      expect(notifications, 1);
    });
  });

  group('LdComposeBarController', () {
    test('state setters mutate and notify', () {
      final textController = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(textController.dispose);
      addTearDown(focusNode.dispose);
      final controller = LdComposeBarController(
        textController: textController,
        focusNode: focusNode,
      );
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.text = 'hello';
      expect(textController.text, 'hello');
      expect(controller.text, 'hello');
      expect(controller.hasContent, isTrue);
      expect(notifications, 1);

      controller.setBusy(true);
      expect(controller.isBusy, isTrue);
      expect(notifications, 2);

      const attachment = LdComposeAttachment(id: 'a1', name: 'notes.md');
      controller.attachments = const [attachment];
      expect(controller.attachments, [attachment]);
      expect(notifications, 3);

      controller.addAttachment(
        const LdComposeAttachment(id: 'a2', name: 'photo.png'),
      );
      expect(controller.attachments.map((a) => a.id), ['a1', 'a2']);
      expect(notifications, 4);

      controller.removeAttachment('a1');
      expect(controller.attachments.map((a) => a.id), ['a2']);
      expect(notifications, 5);

      controller.clearAttachments();
      expect(controller.attachments, isEmpty);
      expect(notifications, 6);

      controller.clearText();
      expect(controller.text, isEmpty);
      expect(controller.hasContent, isFalse);
    });

    test('external text and focus changes notify', () {
      final textController = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(textController.dispose);
      addTearDown(focusNode.dispose);
      final controller = LdComposeBarController(
        textController: textController,
        focusNode: focusNode,
      );
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      textController.text = 'typed';
      expect(controller.text, 'typed');
      expect(notifications, 1);

      controller.requestFocus();
      controller.unfocus();
      expect(controller.hasFocus, isFalse);
      expect(notifications, greaterThanOrEqualTo(1));
    });

    test('requestStop emits StopRequested and calls onStop', () {
      var stops = 0;
      final controller = LdComposeBarController(onStop: () => stops++);
      addTearDown(controller.dispose);
      final events = <LdComposeBarEvent>[];
      controller.events.listen(events.add);

      controller.requestStop();

      expect(stops, 1);
      expect(events, hasLength(1));
      expect(events.single, isA<StopRequested>());
    });

    test('send invokes onSend and emits SendRequested with draft', () {
      final sent = <String>[];
      final controller = LdComposeBarController(onSend: sent.add);
      addTearDown(controller.dispose);
      final events = <LdComposeBarEvent>[];
      controller.events.listen(events.add);

      controller.send();
      expect(sent, isEmpty);
      expect(events, isEmpty);

      controller.text = 'hello';
      controller.attachments = const [
        LdComposeAttachment(id: 'a1', name: 'notes.md'),
      ];
      controller.send();

      expect(sent, ['hello']);
      expect(events, hasLength(1));
      final event = events.single as SendRequested;
      expect(event.text, 'hello');
      expect(event.attachments.map((a) => a.id), ['a1']);
      expect(event.intent, LdSendIntent.steer);
    });

    test('sendNow interrupts silently and emits SendRequested sendNow', () {
      var stops = 0;
      final sent = <String>[];
      final controller = LdComposeBarController(
        onSend: sent.add,
        onStop: () => stops++,
      );
      addTearDown(controller.dispose);
      final events = <LdComposeBarEvent>[];
      controller.events.listen(events.add);

      controller.text = 'now';
      controller.send(LdSendIntent.sendNow);

      expect(stops, 1);
      expect(sent, ['now']);
      expect(events, hasLength(1));
      expect((events.single as SendRequested).intent, LdSendIntent.sendNow);
      expect(events.whereType<StopRequested>(), isEmpty);
    });

    test('markSendHandled suppresses onSend fallback for the active send', () {
      final sent = <String>[];
      final controller = LdComposeBarController(onSend: sent.add);
      addTearDown(controller.dispose);
      final events = <LdComposeBarEvent>[];
      controller.events.listen((event) {
        events.add(event);
        if (event is SendRequested) {
          controller.markSendHandled(event);
        }
      });

      controller.text = 'claimed';
      controller.send();

      expect(events, hasLength(1));
      expect(events.single, isA<SendRequested>());
      expect(sent, isEmpty);
    });

    test('markSendHandled ignores unrelated events and does not leak', () {
      final sent = <String>[];
      final controller = LdComposeBarController(onSend: sent.add);
      addTearDown(controller.dispose);
      controller.text = 'first';
      controller.send();
      expect(sent, ['first']);

      final stale = SendRequested(
        text: 'stale',
        attachments: const [],
        intent: LdSendIntent.steer,
      );
      controller.markSendHandled(stale);

      controller.text = 'second';
      controller.send();
      expect(sent, ['first', 'second']);
    });

    test('requestSend aliases send', () {
      final sent = <String>[];
      final controller = LdComposeBarController(onSend: sent.add);
      addTearDown(controller.dispose);

      controller.text = 'alias';
      controller.requestSend();

      expect(sent, ['alias']);
    });

    test('dispose disposes owned controllers but not injected ones', () {
      final owned = LdComposeBarController();
      owned.dispose();
      expect(() => owned.textController.addListener(() {}), throwsStateError);
      expect(() => owned.focusNode.addListener(() {}), throwsStateError);

      final textController = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(textController.dispose);
      addTearDown(focusNode.dispose);
      final injected = LdComposeBarController(
        textController: textController,
        focusNode: focusNode,
      );
      injected.dispose();

      expect(() => textController.addListener(() {}), returnsNormally);
      expect(() => focusNode.addListener(() {}), returnsNormally);
    });
  });
}
