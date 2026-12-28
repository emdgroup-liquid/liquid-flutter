import 'dart:typed_data';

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

Widget _scopedCompose({
  required LdComposeBarController controller,
  required List<LdOutgoingMessage> sent,
  required List<LdUserMessageItem> messages,
  LdAttachmentPersistWhen persistWhen = LdAttachmentPersistWhen.submit,
}) {
  return _wrap(
    LdOutgoingScope(
      persistWhen: persistWhen,
      onMessage: messages.add,
      send: (message) async => sent.add(message),
      child: LdScaffold(
        body: LdComposeBar(
          controller: controller,
          child: const SizedBox.expand(),
        ),
      ),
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

  group('LdComposeBarController send dispatch', () {
    testWidgets(
      'LdOutgoingScope + onSend dispatches once through the scope and skips onSend',
      (tester) async {
        final onSend = <String>[];
        final sent = <LdOutgoingMessage>[];
        final messages = <LdUserMessageItem>[];
        final controller = LdComposeBarController(onSend: onSend.add);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _scopedCompose(
            controller: controller,
            sent: sent,
            messages: messages,
          ),
        );
        await tester.pump();

        await tester.enterText(find.byType(TextField), 'hello scope');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
        await tester.pump();
        await tester.pump();

        expect(sent, hasLength(1));
        expect(sent.single.text, 'hello scope');
        expect(sent.single.intent, LdSendIntent.steer);
        expect(
          messages.map((message) => message.id).toSet(),
          hasLength(1),
          reason: 'scope must own one outgoing message, not two',
        );
        expect(onSend, isEmpty);
        expect(controller.text, isEmpty);
      },
    );

    testWidgets(
      'direct controller.send with a scope skips onSend when scope rejects canSend',
      (tester) async {
        final onSend = <String>[];
        final sent = <LdOutgoingMessage>[];
        final messages = <LdUserMessageItem>[];
        final fileAttachment = LdComposeAttachment(
          id: 'a1',
          name: 'notes.md',
          mimeType: 'text/markdown',
          kind: LdAttachmentKind.file,
          file: XFile.fromData(
            Uint8List.fromList(const [1, 2, 3]),
            name: 'notes.md',
          ),
        );
        expect(fileAttachment.needsPersist, isTrue);

        final controller = LdComposeBarController(
          onSend: onSend.add,
          attachments: [fileAttachment],
        );
        addTearDown(controller.dispose);
        controller.text = 'rejected draft';

        await tester.pumpWidget(
          _scopedCompose(
            controller: controller,
            sent: sent,
            messages: messages,
            persistWhen: LdAttachmentPersistWhen.pick,
          ),
        );
        await tester.pump();

        controller.send();
        await tester.pump();
        await tester.pump();

        expect(sent, isEmpty);
        expect(messages, isEmpty);
        expect(onSend, isEmpty);
        expect(controller.text, 'rejected draft');
      },
    );

    testWidgets('onSend is the fallback when no LdOutgoingScope is mounted', (
      tester,
    ) async {
      final onSend = <String>[];
      final controller = LdComposeBarController(onSend: onSend.add);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LdScaffold(
            body: LdComposeBar(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'fallback');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();

      expect(onSend, ['fallback']);
    });

    testWidgets(
      'Send now with a scope stops silently and dispatches once through the scope',
      (tester) async {
        final onSend = <String>[];
        final sent = <LdOutgoingMessage>[];
        final messages = <LdUserMessageItem>[];
        final events = <LdComposeBarEvent>[];
        var stops = 0;
        final controller = LdComposeBarController(
          isBusy: true,
          onStop: () => stops++,
          onSend: onSend.add,
        );
        addTearDown(controller.dispose);
        final sub = controller.events.listen(events.add);
        addTearDown(sub.cancel);
        controller.text = 'send now';

        await tester.pumpWidget(
          _scopedCompose(
            controller: controller,
            sent: sent,
            messages: messages,
          ),
        );
        await tester.pump();

        await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('ld-compose-menu-send-now')),
        );
        await tester.pump();
        await tester.pump();

        expect(stops, 1);
        expect(sent, hasLength(1));
        expect(sent.single.text, 'send now');
        expect(sent.single.intent, LdSendIntent.sendNow);
        expect(onSend, isEmpty);
        expect(events.whereType<StopRequested>(), isEmpty);
        expect(events.whereType<SendRequested>(), hasLength(1));
      },
    );
  });
}
