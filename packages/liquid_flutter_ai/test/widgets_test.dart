import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(body: child),
    ),
  );
}

LdComposeBarController _compose({
  TextEditingController? textController,
  FocusNode? focusNode,
  List<LdComposeAttachment> attachments = const [],
  bool isBusy = false,
  ValueChanged<String>? onSend,
  VoidCallback? onStop,
}) {
  final controller = LdComposeBarController(
    textController: textController,
    focusNode: focusNode,
    attachments: attachments,
    isBusy: isBusy,
    onSend: onSend,
    onStop: onStop,
  );
  addTearDown(controller.dispose);
  return controller;
}

LdConversationController _conversationController(
  List<LdConversationItem> items,
) {
  final controller = LdConversationController(items: items);
  addTearDown(controller.dispose);
  return controller;
}

LdAgentTaskPanelController _taskController(List<LdAgentTask> tasks) {
  final controller = LdAgentTaskPanelController(tasks: tasks);
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets('LdApprovalCard approve callback fires', (tester) async {
    var approved = false;

    await tester.pumpWidget(
      _wrap(
        LdApprovalCard(
          item: const LdApprovalItem(
            id: 'a1',
            title: 'Allow shell?',
            status: LdApprovalStatus.pending,
          ),
          onApprove: () => approved = true,
        ),
      ),
    );

    await tester.tap(find.text('Approve once'));
    await tester.pump();

    expect(approved, isTrue);
  });

  testWidgets('LdApprovalCard shows Approve & allow when toolName set', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        LdApprovalCard(
          item: const LdApprovalItem(
            id: 'a1',
            title: 'Run bash?',
            toolName: 'bash',
            arguments: '{"command":"ls"}',
            status: LdApprovalStatus.pending,
          ),
          onApprove: () {},
          onDeny: () {},
          onApproveWithRule: (_) {},
        ),
      ),
    );

    expect(find.text('Approve & allow'), findsOneWidget);
    expect(find.text('Deny'), findsOneWidget);
    expect(find.text('Approve once'), findsOneWidget);
  });

  testWidgets('LdUsageCostModal shows mix, type, and tool sections', (
    tester,
  ) async {
    const totals = LdUsageTotals(
      promptTokens: 100,
      completionTokens: 50,
      totalTokens: 150,
      billedTurnCount: 1,
      estimatedCostUsd: 0.01,
      byModel: [
        LdUsageByModel(
          modelId: 'm',
          displayName: 'Model',
          promptTokens: 100,
          completionTokens: 50,
          totalTokens: 150,
          turnCount: 1,
          estimatedCostUsd: 0.01,
        ),
      ],
      byKind: [
        LdUsageByKind(
          kind: LdUsageKind.user,
          promptTokens: 40,
          completionTokens: 0,
          totalTokens: 40,
          estimatedCostUsd: 0.002,
        ),
        LdUsageByKind(
          kind: LdUsageKind.tools,
          promptTokens: 30,
          completionTokens: 0,
          totalTokens: 30,
          estimatedCostUsd: 0.001,
        ),
        LdUsageByKind(
          kind: LdUsageKind.agent,
          promptTokens: 30,
          completionTokens: 50,
          totalTokens: 80,
          estimatedCostUsd: 0.007,
        ),
      ],
      byTool: [
        LdUsageByTool(
          toolName: 'bash',
          promptTokens: 30,
          completionTokens: 0,
          totalTokens: 30,
          callCount: 2,
          estimatedCostUsd: 0.001,
        ),
      ],
    );

    await tester.pumpWidget(_wrap(const LdUsageCostModal(totals: totals)));
    await tester.pump();

    expect(find.text('TOKEN MIX'), findsOneWidget);
    expect(find.textContaining('Agent'), findsOneWidget);
    expect(find.text('BY TOOL'), findsOneWidget);
    expect(find.text('bash'), findsOneWidget);
    expect(find.text('BY MODEL'), findsOneWidget);
    expect(find.text('Model'), findsOneWidget);
  });

  testWidgets('LdToolAllowRuleEditor emits onChanged for wildcard', (
    tester,
  ) async {
    LdToolAllowRule? changed;
    final rule = LdToolAllowRule.wildcardAll(toolName: 'bash');

    await tester.pumpWidget(
      _wrap(
        LdToolAllowRuleEditor(rule: rule, onChanged: (next) => changed = next),
      ),
    );

    await tester.tap(find.text('Require specific arguments'));
    await tester.pump();

    expect(changed, isNotNull);
    expect(changed!.wildcard, isFalse);
    expect(changed!.toolName, 'bash');
  });

  testWidgets(
    'LdToolAllowFieldTree shows Not allowed for optional schema gaps',
    (tester) async {
      final session = ldBuildToolAllowFieldSession(
        inputSchema: {
          'type': 'object',
          'required': ['title'],
          'properties': {
            'title': {'type': 'string'},
            'body': {'type': 'string'},
          },
        },
        arguments: {'title': 'feat'},
      );

      await tester.pumpWidget(
        _wrap(LdToolAllowFieldTree(session: session, onPinChanged: (_, _) {})),
      );

      expect(find.text('feat'), findsOneWidget);
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.text('body:'), findsOneWidget);
    },
  );

  Future<void> pumpAllowPicker(
    WidgetTester tester,
    void Function(LdToolAllowRulePickerResult?) onResult,
  ) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    final result = await ldShowToolAllowRulePicker(
                      context,
                      toolName: 'bash',
                      arguments: '{"command":"ls"}',
                      inputSchema: {
                        'type': 'object',
                        'properties': {
                          'command': {'type': 'string'},
                          'cwd': {'type': 'string'},
                        },
                      },
                    );
                    onResult(result);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('LdToolAllowRulePickerSheet "Allow used" pins request args', (
    tester,
  ) async {
    LdToolAllowRulePickerResult? result;
    await pumpAllowPicker(tester, (r) => result = r);

    await tester.tap(find.text('Allow used'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.tap(find.text('Approve & save rule'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.approved, isTrue);
    final rule = result!.savedRule!;
    expect(rule.wildcard, isFalse);
    expect(rule.argumentPattern, {'command': 'ls'});
    expect(rule.matches('bash', {'command': 'ls'}), isTrue);
  });

  testWidgets(
    'LdToolAllowRulePickerSheet "Allow any arguments" saves wildcard',
    (tester) async {
      LdToolAllowRulePickerResult? result;
      await pumpAllowPicker(tester, (r) => result = r);

      await tester.tap(find.text('Allow any arguments'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.text('Any arguments allowed for this tool.'), findsOneWidget);

      await tester.tap(find.text('Approve & save rule'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.approved, isTrue);
      expect(result!.savedRule!.wildcard, isTrue);
      expect(result!.savedRule!.matches('bash', {'anything': 1}), isTrue);
    },
  );

  testWidgets(
    'LdToolAllowRulePickerSheet "Allow * for used" wildcards request keys',
    (tester) async {
      LdToolAllowRulePickerResult? result;
      await pumpAllowPicker(tester, (r) => result = r);

      await tester.tap(find.text('Allow * for used'));
      await tester.pumpAndSettle();
      expect(result, isNull);

      await tester.tap(find.text('Approve & save rule'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      final rule = result!.savedRule!;
      expect(rule.wildcard, isFalse);
      expect(rule.argumentPattern, {'command': '*'});
      expect(rule.matches('bash', {'command': 'anything'}), isTrue);
      expect(rule.matches('bash', {'command': 'ls', 'cwd': '/tmp'}), isFalse);
    },
  );

  test('ldStripGenuiBlocks removes fenced blocks', () {
    const raw = 'Hello\n\n```genui\n{"createSurface":{}}\n```\n\nWorld';
    expect(ldStripGenuiBlocks(raw), contains('Hello'));
    expect(ldStripGenuiBlocks(raw), contains('World'));
    expect(ldStripGenuiBlocks(raw), isNot(contains('```genui')));
  });

  testWidgets('LdContextUsageIndicator gauge icon uses button IconTheme size', (
    tester,
  ) async {
    const usage = LdContextUsage(estimatedTokens: 100, contextLimit: 0);

    await tester.pumpWidget(
      _wrap(LdContextUsageIndicator(contextUsage: usage, onTap: () {})),
    );
    await tester.pump();

    final icon = tester.widget<Icon>(find.byType(Icon));
    final iconTheme = IconTheme.of(tester.element(find.byType(Icon)));
    expect(icon.size, iconTheme.size);
    expect(icon.size, isNot(14));
  });

  testWidgets('LdComposeBar shows send when text entered', (tester) async {
    String? sent;
    final controller = _compose(onSend: (value) => sent = value);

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

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(sent, 'hello');
  });

  testWidgets(
      'LdComposeBar in a narrow right panel uses the panel width for container sizing',
      (tester) async {
    const layoutWidth = 969.0;
    const panelWidth = 439.0;
    const containerMaxWidth = 768.0;
    LdAppBarMetrics? metrics;

    final theme = LdTheme()
      ..sizingConfig = LdSizingConfig(containerMaxWidth: containerMaxWidth);

    await tester.binding.setSurfaceSize(const Size(layoutWidth, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      LdThemeProvider(
        theme: theme,
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(size: Size(layoutWidth, 800)),
              child: SizedBox(
                width: layoutWidth,
                height: 800,
                child: LdMultiPanelLayout(
                  mode: LdMultiPanelLayoutMode.sideBySide,
                  panelPosition: LdPanelPosition.right,
                  panelWidth: panelWidth,
                  initialPanelVisible: true,
                  body: const SizedBox.expand(),
                  panel: LdComposeBar(
                    controller: _compose(),
                    child: Builder(
                      builder: (context) {
                        metrics = context.watch<LdAppBarMetrics?>();
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(metrics, isNotNull);

    final normalPadding =
        LdTheme.of(tester.element(find.byType(LdComposeBar))).pad(size: LdSize.m);

    // Only the normal bar padding may be applied as own margin; the old bug
    // added (layoutWidth - containerMaxWidth) / 2 of centering on top.
    expect(metrics!.configuredInsets.left, closeTo(normalPadding.left, 0.5));
    expect(metrics!.configuredInsets.right, closeTo(normalPadding.right, 0.5));

    // The panel offset must still be applied as a system inset so the bar is
    // positioned inside the visible panel strip.
    expect(
      metrics!.systemInsets.left,
      closeTo(layoutWidth - panelWidth, 0.5),
    );
    expect(metrics!.systemInsets.right, closeTo(0, 0.5));
  });

  testWidgets('LdComposeBar keeps input focus after tapping send', (
    tester,
  ) async {
    String? sent;
    final controller = _compose(onSend: (value) => sent = value);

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

    final textField = find.byType(TextField);
    await tester.enterText(textField, 'hello');
    await tester.pump();

    final inputFocusNode = tester.widget<TextField>(textField).focusNode;
    expect(inputFocusNode, isNotNull);
    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();

    expect(sent, 'hello');
    expect(inputFocusNode!.hasPrimaryFocus, isTrue);
  });

  testWidgets('LdComposeBar swaps to send while busy once text is entered', (
    tester,
  ) async {
    final controller = _compose(
      isBusy: true,
      onStop: () {},
      onSend: (_) {},
    );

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

    expect(find.byKey(const ValueKey('ld-compose-stop')), findsOneWidget);
    expect(find.byKey(const ValueKey('ld-compose-send')), findsNothing);

    await tester.enterText(find.byType(TextField), 'steer this');
    await tester.pump();

    expect(find.byKey(const ValueKey('ld-compose-stop')), findsNothing);
    expect(find.byKey(const ValueKey('ld-compose-send')), findsOneWidget);
  });

  testWidgets('LdComposeBar tap send while busy steers without stopping', (
    tester,
  ) async {
    var stopCalls = 0;
    String? sent;
    final controller = _compose(
      isBusy: true,
      onStop: () => stopCalls++,
      onSend: (value) => sent = value,
    );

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

    await tester.enterText(find.byType(TextField), 'steer this');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();

    expect(sent, 'steer this');
    expect(stopCalls, 0);
  });

  testWidgets('LdComposeBar hold send while busy offers Stop and Send now', (
    tester,
  ) async {
    var stopCalls = 0;
    final controller = _compose(
      isBusy: true,
      onStop: () => stopCalls++,
      onSend: (_) {},
    );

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

    await tester.enterText(find.byType(TextField), 'steer this');
    await tester.pump();
    await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pumpAndSettle();

    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Send now'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-stop')));
    await tester.pumpAndSettle();

    expect(stopCalls, 1);
    expect(controller.text, 'steer this');
  });

  testWidgets('LdComposeBar hold send on desktop opens the busy menu', (
    tester,
  ) async {
    final controller = _compose(
      isBusy: true,
      onStop: () {},
      onSend: (_) {},
    );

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

    LdTheme.of(tester.element(find.byType(LdComposeBar))).platform =
        LdPlatform.macos;
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'steer this');
    await tester.pump();
    await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pumpAndSettle();

    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Send now'), findsOneWidget);
  });

  testWidgets('LdComposeBar Send now stops the turn and sends immediately', (
    tester,
  ) async {
    var stopCalls = 0;
    String? sent;
    final controller = _compose(
      isBusy: true,
      onStop: () => stopCalls++,
      onSend: (value) => sent = value,
    );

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

    await tester.enterText(find.byType(TextField), 'send now');
    await tester.pump();
    await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-send-now')));
    await tester.pumpAndSettle();

    expect(stopCalls, 1);
    expect(sent, 'send now');
  });

  testWidgets('LdComposeBar forwards steer and sendNow intents to the host', (
    tester,
  ) async {
    final sent = <LdOutgoingMessage>[];
    var stopCalls = 0;

    await tester.pumpWidget(
      _wrap(
        _OutgoingHarness(
          persistWhen: LdAttachmentPersistWhen.submit,
          isBusy: true,
          onStop: () => stopCalls++,
          send: (message) async => sent.add(message),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'steer');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();
    await tester.pump();

    expect(sent, hasLength(1));
    expect(sent.single.intent, LdSendIntent.steer);
    expect(stopCalls, 0);

    await tester.enterText(find.byType(TextField), 'now');
    await tester.pump();
    await tester.longPress(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-send-now')));
    await tester.pump();
    await tester.pump();

    expect(sent, hasLength(2));
    expect(sent.last.text, 'now');
    expect(sent.last.intent, LdSendIntent.sendNow);
    expect(stopCalls, 1);
  });

  testWidgets('LdUserBubble shows Pending and force-send for queued messages', (
    tester,
  ) async {
    var sendNowCalls = 0;

    await tester.pumpWidget(
      _wrap(
        LdUserBubble(
          text: 'queued',
          delivery: LdMessageDelivery.queued,
          onSendNow: () => sendNowCalls++,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pending'), findsOneWidget);
    expect(find.byTooltip('Send now'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ld-queued-send-now')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ld-queued-send-now')));
    await tester.pump();

    expect(sendNowCalls, 1);
  });

  testWidgets('LdConversation pins queued messages below streamed items', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdUserMessageItem(id: 'u1', text: 'first'),
              LdAgentMarkdownItem(
                id: 'a1',
                markdown: 'streamed reply',
                isStreaming: true,
              ),
              LdUserMessageItem(
                id: 'q1',
                text: 'queued text',
                delivery: LdMessageDelivery.queued,
              ),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    final agentY = tester.getTopLeft(find.byKey(const ValueKey('a1'))).dy;
    final queuedY = tester.getTopLeft(find.byKey(const ValueKey('q1'))).dy;

    expect(queuedY, greaterThan(agentY));
  });

  testWidgets('LdOutgoingScope keeps steered messages queued until forced', (
    tester,
  ) async {
    final sent = <LdOutgoingMessage>[];
    final sentNow = <LdOutgoingMessage>[];

    await tester.pumpWidget(
      _wrap(
        _OutgoingHarness(
          persistWhen: LdAttachmentPersistWhen.submit,
          isBusy: true,
          send: (message) async => sent.add(message),
          sendNow: (message) async => sentNow.add(message),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'queued');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();
    await tester.pump();

    expect(sent, hasLength(1));
    expect(sent.single.intent, LdSendIntent.steer);
    expect(find.text('Pending'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ld-queued-send-now')),
      findsOneWidget,
    );
    expect(sentNow, isEmpty);

    await tester.tap(find.byKey(const ValueKey('ld-queued-send-now')));
    await tester.pump();
    await tester.pump();

    expect(sentNow, hasLength(1));
    expect(sentNow.single.text, 'queued');
    expect(sentNow.single.intent, LdSendIntent.sendNow);
    expect(find.text('Pending'), findsNothing);
  });

  testWidgets('LdUserBubble uses a pin icon for location attachments', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LdUserBubble(
          text: 'here',
          attachments: [
            LdComposeAttachment(
              id: 'loc',
              name: 'Location',
              kind: LdAttachmentKind.location,
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(LucideIcons.mapPin), findsOneWidget);
    expect(find.byIcon(LucideIcons.paperclip), findsNothing);
  });

  testWidgets('LdUserBubble uses a user icon for contact attachments', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LdUserBubble(
          text: 'hi',
          attachments: [
            LdComposeAttachment(
              id: 'c1',
              name: 'Ada Lovelace',
              kind: LdAttachmentKind.contact,
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.byIcon(LucideIcons.user), findsOneWidget);
    expect(find.byIcon(LucideIcons.paperclip), findsNothing);
  });

  testWidgets('LdUserBubble shows file size next to file attachments', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LdUserBubble(
          text: '',
          attachments: [
            LdComposeAttachment(
              id: 'f1',
              name: 'notes.md',
              kind: LdAttachmentKind.file,
              size: 2048,
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('notes.md'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
  });

  testWidgets('image attachment preview keeps its aspect ratio', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LdUserBubble(
          text: '',
          attachments: [
            LdComposeAttachment(
              id: 'img',
              name: 'wide.png',
              kind: LdAttachmentKind.image,
              preview: SizedBox(
                key: ValueKey('ld-image-preview'),
                width: 120,
                height: 60,
                child: ColoredBox(color: Color(0xFF000000)),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    final size = tester.getSize(find.byKey(const ValueKey('ld-image-preview')));
    expect(size.width / size.height, closeTo(2.0, 0.05));
    expect(size.width, isNot(equals(size.height)));
  });

  testWidgets('LdSendFlyScope commits immediately when animations disabled', (
    tester,
  ) async {
    var committed = false;

    await tester.pumpWidget(
      _wrap(
        LdSendFlyScope(
          child: Builder(
            builder: (context) {
              return LdButton(
                onPressed: () {
                  LdSendFlyScope.of(context).dispatch(
                    const LdUserMessageItem(id: 'm1', text: 'hi'),
                    bubble: const SizedBox.shrink(),
                    onCommitted: () => committed = true,
                  );
                },
                child: const Text('Send'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Send'));
    await tester.pump();

    expect(committed, isTrue);
  });

  testWidgets('LdAgentTaskPanel hides when empty', (tester) async {
    await tester.pumpWidget(
      _wrap(
        LdAgentTaskPanel(
          controller: _taskController(const []),
          child: const Text('conversation'),
        ),
      ),
    );
    expect(find.byType(LdAgentTaskPanel), findsOneWidget);
    expect(find.text('Tasks'), findsNothing);
    expect(find.text('conversation'), findsOneWidget);
  });

  testWidgets('LdAgentTaskPanel shows tasks in AppBarFrame', (tester) async {
    await tester.pumpWidget(
      _wrap(
        LdAgentTaskPanel(
          controller: _taskController(const [
            LdAgentTask(
              id: 't1',
              label: 'Search docs',
              status: LdAgentTaskStatus.inProgress,
            ),
          ]),
          child: const Text('conversation'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Search docs'), findsOneWidget);
    expect(find.text('conversation'), findsOneWidget);
    expect(find.byType(AppBarFrame), findsOneWidget);
  });

  testWidgets('LdConversation seeds initial pieces without entrance animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 800,
          child: LdConversation(
            controller: _conversationController(const [
              LdUserMessageItem(id: 'u1', text: 'hello'),
              LdToolCallItem(
                id: 't1',
                name: 'bash',
                toolCallId: 'tc1',
                status: LdToolCallStatus.done,
              ),
              LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
              LdApprovalItem(id: 'p1', title: 'Allow?'),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    LdReveal firstRevealIn(Finder owner) => tester.widget<LdReveal>(
      find
          .descendant(of: owner, matching: find.byType(LdReveal))
          .first,
    );

    final replyReveals = tester
        .widgetList<LdReveal>(
          find.descendant(
            of: find.byType(LdAgentMarkdownReply),
            matching: find.byType(LdReveal),
          ),
        )
        .toList();

    expect(firstRevealIn(find.byType(LdToolCallCard)).initialRevealed, isTrue);
    expect(firstRevealIn(find.byType(LdApprovalCard)).initialRevealed, isTrue);
    expect(replyReveals.last.initialRevealed, isTrue);
  });

  testWidgets('LdConversation animates pieces appended by a running turn', (
    tester,
  ) async {
    var items = <LdConversationItem>[
      const LdUserMessageItem(id: 'u1', text: 'hello'),
    ];
    final controller = _conversationController(items);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 800,
          child: LdConversation(controller: controller),
        ),
      ),
    );
    await tester.pump();

    items = [
      ...items,
      const LdAgentMarkdownItem(
        id: 'a1',
        markdown: 'streaming reply',
        isStreaming: true,
      ),
      const LdToolCallItem(
        id: 't1',
        name: 'bash',
        toolCallId: 'tc1',
        status: LdToolCallStatus.running,
      ),
    ];
    controller.setItems(items);
    await tester.pump();

    final replyReveals = tester
        .widgetList<LdReveal>(
          find.descendant(
            of: find.byType(LdAgentMarkdownReply),
            matching: find.byType(LdReveal),
          ),
        )
        .toList();
    final toolReveal = tester.widget<LdReveal>(
      find
          .descendant(
            of: find.byType(LdToolCallCard),
            matching: find.byType(LdReveal),
          )
          .first,
    );

    expect(replyReveals.last.initialRevealed, isFalse);
    expect(toolReveal.initialRevealed, isFalse);
  });

  testWidgets('LdConversation renders seeded pieces fully on the first frame', (
    tester,
  ) async {
    ldDisableAnimations = false;
    addTearDown(() => ldDisableAnimations = true);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 400,
          child: LdConversation(
            controller: _conversationController(const [
              LdUserMessageItem(id: 'u1', text: 'hello'),
              LdAgentMarkdownItem(id: 'a1', markdown: 'existing reply'),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    final firstFrame = tester.getSize(find.byType(LdAgentMarkdownReply));
    await tester.pump(const Duration(milliseconds: 600));
    final later = tester.getSize(find.byType(LdAgentMarkdownReply));

    expect(firstFrame, later);
  });

  testWidgets('LdConversation grows appended pieces from zero', (tester) async {
    ldDisableAnimations = false;
    addTearDown(() => ldDisableAnimations = true);

    var items = <LdConversationItem>[
      const LdUserMessageItem(id: 'u1', text: 'hello'),
    ];
    final controller = _conversationController(items);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 400,
          child: LdConversation(controller: controller),
        ),
      ),
    );
    await tester.pump();

    items = [
      ...items,
      const LdAgentMarkdownItem(
        id: 'a1',
        markdown: 'new streamed reply',
        isStreaming: true,
      ),
    ];
    controller.setItems(items);
    await tester.pump();

    final start = tester.getSize(find.byType(LdAgentMarkdownReply));
    await tester.pump(const Duration(milliseconds: 1200));
    final grown = tester.getSize(find.byType(LdAgentMarkdownReply));

    expect(grown.height, greaterThan(start.height));
  });

  testWidgets('LdConversation does not animate pieces appended after a clear', (
    tester,
  ) async {
    final controller = _conversationController(const [
      LdUserMessageItem(id: 'u1', text: 'hello'),
      LdAgentMarkdownItem(id: 'a0', markdown: 'existing reply'),
    ]);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 800,
          child: LdConversation(controller: controller),
        ),
      ),
    );
    await tester.pump();

    controller.setItems(const []);
    await tester.pump();

    controller.setItems(const [
      LdUserMessageItem(id: 'u2', text: 'fresh'),
      LdAgentMarkdownItem(id: 'a1', markdown: 'fresh reply'),
    ]);
    await tester.pump();

    final freshReveals = tester
        .widgetList<LdReveal>(
          find.descendant(
            of: find.byType(LdAgentMarkdownReply),
            matching: find.byType(LdReveal),
          ),
        )
        .toList();
    expect(freshReveals.last.initialRevealed, isTrue);

    // A later append after the clear animates normally again.
    controller.setItems(const [
      LdUserMessageItem(id: 'u2', text: 'fresh'),
      LdAgentMarkdownItem(id: 'a1', markdown: 'fresh reply'),
      LdAgentMarkdownItem(id: 'a2', markdown: 'next reply'),
    ]);
    await tester.pump();

    final nextReveals = tester
        .widgetList<LdReveal>(
          find.descendant(
            of: find.byType(LdAgentMarkdownReply),
            matching: find.byType(LdReveal),
          ),
        )
        .toList();
    expect(nextReveals.last.initialRevealed, isFalse);
  });

  testWidgets('LdConversation renders a transcript loaded after mount', (
    tester,
  ) async {
    var items = <LdConversationItem>[];
    final controller = _conversationController(items);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 800,
          child: LdConversation(controller: controller),
        ),
      ),
    );
    await tester.pump();

    items = const [
      LdUserMessageItem(id: 'u1', text: 'hello'),
      LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
    ];
    controller.setItems(items);
    await tester.pump();

    final replyReveals = tester
        .widgetList<LdReveal>(
          find.descendant(
            of: find.byType(LdAgentMarkdownReply),
            matching: find.byType(LdReveal),
          ),
        )
        .toList();

    expect(replyReveals.last.initialRevealed, isTrue);
  });

  testWidgets('LdConversation does not animate prepended history', (
    tester,
  ) async {
    var items = <LdConversationItem>[
      const LdUserMessageItem(id: 'u1', text: 'hello'),
      const LdAgentMarkdownItem(id: 'a1', markdown: 'reply'),
    ];
    final controller = _conversationController(items);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 420,
          height: 800,
          child: LdConversation(controller: controller),
        ),
      ),
    );
    await tester.pump();

    items = [
      const LdSystemPromptItem(id: 's0', content: 'older context'),
      ...items,
    ];
    controller.setItems(items);
    await tester.pump();

    final promptReveal = tester.widget<LdReveal>(
      find
          .descendant(
            of: find.byType(LdSystemPromptCard),
            matching: find.byType(LdReveal),
          )
          .first,
    );

    expect(promptReveal.initialRevealed, isTrue);
  });

  testWidgets('LdConversationAppear shows child when animations disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const LdConversationAppear(child: Text('agent'))),
    );
    await tester.pump();

    expect(find.text('agent'), findsOneWidget);
  });

  testWidgets('LdStreamReveal shows child and grows with content', (
    tester,
  ) async {
    var text = 'Hi';

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            return Column(
              children: [
                LdStreamReveal(active: true, child: Text(text)),
                TextButton(
                  onPressed: () => setState(() => text = 'Hi there friend'),
                  child: const Text('grow'),
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Hi'), findsOneWidget);

    await tester.tap(find.text('grow'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hi there friend'), findsOneWidget);
  });

  testWidgets('LdSystemPromptCard is collapsed by default', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 360,
          child: LdSystemPromptCard(
            item: LdSystemPromptItem(
              id: 's1',
              content: 'You are a helpful assistant.',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('System prompt'), findsOneWidget);
    expect(
      find.text('You are a helpful assistant.').hitTestable(),
      findsNothing,
    );

    await tester.tap(find.text('System prompt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('You are a helpful assistant.').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('LdSystemPromptCard honors custom title', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const LdSystemPromptCard(
          item: LdSystemPromptItem(
            id: 's1',
            title: 'Developer instructions',
            content: 'Always cite sources.',
          ),
          initiallyExpanded: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Developer instructions'), findsOneWidget);
    expect(find.text('Always cite sources.'), findsOneWidget);
  });

  testWidgets('LdReasoningCard shows Thought for when done', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const LdReasoningCard(
          item: LdReasoningItem(
            id: 'r1',
            content:
                'line1\nline2\nline3\nline4\nlong thought that spans many lines',
            duration: Duration(seconds: 4),
          ),
          isSingleton: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Thought for 4s'), findsOneWidget);
  });

  testWidgets('LdReasoningCard shows streaming content', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 320,
          child: LdReasoningCard(
            item: LdReasoningItem(
              id: 'r1',
              content: 'Streaming thought text',
              isStreaming: true,
            ),
            isSingleton: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Streaming thought text'), findsOneWidget);
    expect(find.textContaining('Thought for'), findsNothing);
  });

  testWidgets('LdReasoningCard only scrolls when reasoning is a singleton', (
    tester,
  ) async {
    const content = 'line1\nline2\nline3\nline4\nline5\nline6\nline7\nline8';

    Finder scrollViewIn(WidgetTester tester) => find.descendant(
      of: find.byType(LdReasoningCard),
      matching: find.byType(SingleChildScrollView),
    );

    // Singleton streaming reasoning bounds to the scrolling ticker.
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 320,
          child: LdReasoningCard(
            item: LdReasoningItem(
              id: 'r1',
              content: content,
              isStreaming: true,
            ),
            isSingleton: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(scrollViewIn(tester), findsOneWidget);

    // Grouped (non-singleton) streaming reasoning shows full, unscrolled.
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 320,
          child: LdReasoningCard(
            item: LdReasoningItem(
              id: 'r2',
              content: content,
              isStreaming: true,
            ),
            isSingleton: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(scrollViewIn(tester), findsNothing);
  });

  Widget activityItemBuilder(
    BuildContext context,
    LdConversationItem item,
    bool isSingleton,
  ) {
    return LdConversation.defaultItemBuilder(context, item, isSingleton);
  }

  testWidgets('LdAgentActivityGroup shows body while active', (tester) async {
    final group = LdConversationActivityGroup([
      const LdReasoningItem(
        id: 'r1',
        content: 'thinking hard about this problem today',
        isStreaming: true,
      ),
      const LdToolCallItem(
        id: 't1',
        name: 'search_docs',
        toolCallId: 'tc1',
        status: LdToolCallStatus.running,
        argsPreview: '{"q":"x"}',
      ),
    ]);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdAgentActivityGroup(
            group: group,
            isActive: true,
            itemBuilder: activityItemBuilder,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('search_docs'), findsOneWidget);
  });

  testWidgets('LdAgentActivityGroup shows summary when inactive', (
    tester,
  ) async {
    final group = LdConversationActivityGroup([
      const LdReasoningItem(
        id: 'r1',
        content: 'done thinking',
        duration: Duration(seconds: 3),
      ),
      const LdToolCallItem(
        id: 't1',
        name: 'search_docs',
        toolCallId: 'tc1',
        status: LdToolCallStatus.done,
      ),
    ]);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdAgentActivityGroup(
            group: group,
            isActive: false,
            itemBuilder: activityItemBuilder,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1 tool call · Thought 3s'), findsOneWidget);
  });

  testWidgets('LdAgentActivityGroup animates collapse when becoming inactive', (
    tester,
  ) async {
    ldDisableAnimations = false;

    final activeGroup = LdConversationActivityGroup([
      const LdReasoningItem(id: 'r1', content: 'thinking', isStreaming: true),
      const LdToolCallItem(
        id: 't1',
        name: 'search_docs',
        toolCallId: 'tc1',
        status: LdToolCallStatus.running,
      ),
    ]);
    final idleGroup = LdConversationActivityGroup([
      const LdReasoningItem(
        id: 'r1',
        content: 'thinking',
        duration: Duration(seconds: 2),
      ),
      const LdToolCallItem(
        id: 't1',
        name: 'search_docs',
        toolCallId: 'tc1',
        status: LdToolCallStatus.done,
      ),
    ]);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdAgentActivityGroup(
            group: activeGroup,
            isActive: true,
            itemBuilder: activityItemBuilder,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('search_docs'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          child: LdAgentActivityGroup(
            group: idleGroup,
            isActive: false,
            itemBuilder: activityItemBuilder,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 tool call · Thought 2s'), findsOneWidget);
  });

  test('ldAgentTaskFocusIndex prefers in-progress then last pending', () {
    expect(
      ldAgentTaskFocusIndex(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'b', label: 'B', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'c', label: 'C', status: LdAgentTaskStatus.pending),
      ]),
      1,
    );
    expect(
      ldAgentTaskFocusIndex(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'b', label: 'B', status: LdAgentTaskStatus.pending),
        LdAgentTask(id: 'c', label: 'C', status: LdAgentTaskStatus.pending),
      ]),
      2,
    );
    expect(
      ldAgentTaskFocusIndex(const [
        LdAgentTask(id: 'a', label: 'A', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'b', label: 'B', status: LdAgentTaskStatus.failed),
      ]),
      1,
    );
  });

  testWidgets('LdAgentTaskPanel expands and collapses task list', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        LdAgentTaskPanel(
          controller: _taskController(const [
            LdAgentTask(
              id: 'a',
              label: 'Search docs',
              status: LdAgentTaskStatus.done,
            ),
            LdAgentTask(
              id: 'b',
              label: 'Draft reply',
              status: LdAgentTaskStatus.inProgress,
            ),
            LdAgentTask(
              id: 'c',
              label: 'Deliver',
              status: LdAgentTaskStatus.pending,
            ),
          ]),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Draft reply'), findsOneWidget);
    expect(find.byIcon(LucideIcons.chevronUp), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.chevronUp));
    await tester.pumpAndSettle();

    expect(find.text('Search docs'), findsOneWidget);
    expect(find.text('Deliver'), findsOneWidget);
    expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.chevronDown));
    await tester.pumpAndSettle();

    expect(find.byIcon(LucideIcons.chevronUp), findsOneWidget);
  });

  testWidgets('LdAgentTaskPanel peeks open when tasks are added', (
    tester,
  ) async {
    ldDisableAnimations = false;
    final controller = _taskController(const []);

    await tester.pumpWidget(
      _wrap(
        LdAgentTaskPanel(
          controller: controller,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();

    controller.setTasks(const [
      LdAgentTask(
        id: 'a',
        label: 'Search docs',
        status: LdAgentTaskStatus.done,
      ),
      LdAgentTask(
        id: 'b',
        label: 'Draft reply',
        status: LdAgentTaskStatus.inProgress,
      ),
      LdAgentTask(
        id: 'c',
        label: 'Deliver',
        status: LdAgentTaskStatus.pending,
      ),
    ]);
    await tester.pump();
    await tester.pump(); // post-frame peek start

    expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);
    expect(find.text('Search docs'), findsOneWidget);
    expect(find.text('Deliver'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    // Flush scroll-focus delay started while peeking.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byIcon(LucideIcons.chevronUp), findsOneWidget);
  });

  testWidgets(
    'LdConversation wires approval actions into default item builder',
    (tester) async {
      LdApprovalItem? approved;

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 400,
            height: 600,
            child: LdConversation(
              controller: _conversationController(const [
                LdApprovalItem(
                  id: 'ap1',
                  title: 'Allow shell?',
                  status: LdApprovalStatus.pending,
                ),
              ]),
              approval: LdConversationApprovalActions(
                onApprove: (item) => approved = item,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Approve once'));
      await tester.pump();

      expect(approved?.id, 'ap1');
    },
  );

  testWidgets('LdConversation groupBuilder receives resolved itemBuilder', (
    tester,
  ) async {
    var itemBuilderInvoked = false;

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdAgentMarkdownItem(id: 'a1', markdown: 'Hello from agent'),
            ]),
            groupBuilder: (context, group, itemBuilder) {
              itemBuilderInvoked = true;
              return LdConversation.defaultGroupBuilder(
                context,
                group,
                itemBuilder,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(itemBuilderInvoked, isTrue);
    expect(find.text('Hello from agent'), findsOneWidget);
  });

  testWidgets('LdConversation toolCallOverride replaces tool call card', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdToolCallItem(
                id: 't1',
                name: 'search_docs',
                toolCallId: 'tc1',
                status: LdToolCallStatus.done,
                resultPreview: '3 docs',
              ),
              LdToolCallItem(
                id: 't2',
                name: 'show_chart',
                toolCallId: 'tc2',
                status: LdToolCallStatus.done,
                resultPreview: 'chart data',
              ),
            ]),
            toolCallOverride: (item) {
              if (item.name != 'show_chart') {
                return null;
              }
              return LdToolCallOverride(
                builder: (context) => const Text('RICH_CHART'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('RICH_CHART'), findsOneWidget);
    expect(find.text('show_chart'), findsNothing);
    expect(find.text('search_docs'), findsOneWidget);
  });

  testWidgets('LdConversation toolCallOverride defaults to activity grouping', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdToolCallItem(
                id: 't1',
                name: 'show_chart',
                toolCallId: 'tc1',
                status: LdToolCallStatus.done,
              ),
              LdToolCallItem(
                id: 't2',
                name: 'search_docs',
                toolCallId: 'tc2',
                status: LdToolCallStatus.done,
              ),
            ]),
            toolCallOverride: (item) {
              if (item.name != 'show_chart') {
                return null;
              }
              return LdToolCallOverride(
                builder: (context) => const Text('GROUPED_CHART'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LdAgentActivityGroup), findsOneWidget);
    final group = tester.widget<LdAgentActivityGroup>(
      find.byType(LdAgentActivityGroup),
    );
    expect(group.group.items.map((e) => e.id), ['t1', 't2']);
    expect(group.group.toolCallCount, 2);
    expect(
      find.descendant(
        of: find.byType(LdAgentActivityGroup),
        matching: find.text('GROUPED_CHART'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('LdConversation pinned toolCallOverride stays its own row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdToolCallItem(
                id: 't1',
                name: 'search_docs',
                toolCallId: 'tc1',
                status: LdToolCallStatus.done,
              ),
              LdToolCallItem(
                id: 't2',
                name: 'run_subagent',
                toolCallId: 'tc2',
                status: LdToolCallStatus.running,
              ),
              LdToolCallItem(
                id: 't3',
                name: 'read_file',
                toolCallId: 'tc3',
                status: LdToolCallStatus.done,
              ),
            ]),
            toolCallOverride: (item) {
              if (item.name != 'run_subagent') {
                return null;
              }
              return LdToolCallOverride(
                pinned: true,
                builder: (context) => const Text('PINNED_SUBAGENT'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    final groups = tester
        .widgetList<LdAgentActivityGroup>(find.byType(LdAgentActivityGroup))
        .toList();
    expect(groups, hasLength(2));
    expect(groups[0].group.items.map((e) => e.id), ['t1']);
    expect(groups[1].group.items.map((e) => e.id), ['t3']);
    expect(find.text('PINNED_SUBAGENT'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LdAgentActivityGroup),
        matching: find.text('PINNED_SUBAGENT'),
      ),
      findsNothing,
    );
  });

  testWidgets('LdConversation custom grouper receives pinToolCall predicate', (
    tester,
  ) async {
    final pinnedByName = <String, bool>{};

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdToolCallItem(
                id: 't1',
                name: 'run_subagent',
                toolCallId: 'tc1',
                status: LdToolCallStatus.done,
              ),
              LdToolCallItem(
                id: 't2',
                name: 'read_file',
                toolCallId: 'tc2',
                status: LdToolCallStatus.done,
              ),
              LdToolCallItem(
                id: 't3',
                name: 'search_docs',
                toolCallId: 'tc3',
                status: LdToolCallStatus.done,
              ),
            ]),
            toolCallOverride: (item) => switch (item.name) {
              'run_subagent' => LdToolCallOverride(
                pinned: true,
                builder: (context) => const Text('SUBAGENT'),
              ),
              'read_file' => LdToolCallOverride(
                builder: (context) => const Text('FILE'),
              ),
              _ => null,
            },
            grouper: (items, pinToolCall) {
              for (final item in items) {
                if (item is LdToolCallItem) {
                  pinnedByName[item.name] = pinToolCall(item);
                }
              }
              return groupConversationItems(
                items,
                pinToolCall: pinToolCall,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(pinnedByName, {
      'run_subagent': true,
      'read_file': false,
      'search_docs': false,
    });
    final groups = tester
        .widgetList<LdAgentActivityGroup>(find.byType(LdAgentActivityGroup))
        .toList();
    expect(groups, hasLength(1));
    expect(groups.single.group.items.map((e) => e.id), ['t2', 't3']);
  });

  testWidgets('LdConversation hideBeforeIndex reveals earlier items', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            hideBeforeIndex: 2,
            controller: _conversationController(const [
              LdUserMessageItem(id: 'u1', text: 'Hidden user message'),
              LdAgentMarkdownItem(id: 'a1', markdown: 'Hidden agent reply'),
              LdUserMessageItem(id: 'u2', text: 'Visible user message'),
              LdAgentMarkdownItem(id: 'a2', markdown: 'Visible agent reply'),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Hidden user message'), findsNothing);
    expect(find.text('Hidden agent reply'), findsNothing);
    expect(find.text('Visible user message'), findsOneWidget);
    expect(find.text('Visible agent reply'), findsOneWidget);
    expect(find.text('Show 2 earlier messages'), findsOneWidget);

    await tester.tap(find.text('Show 2 earlier messages'));
    await tester.pump();

    expect(find.text('Hidden user message'), findsOneWidget);
    expect(find.text('Hidden agent reply'), findsOneWidget);
    expect(find.text('Show 2 earlier messages'), findsNothing);
  });

  testWidgets('LdConversation opens at the newest message', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController([
              for (var i = 0; i < 40; i++)
                LdUserMessageItem(id: 'u$i', text: 'Message $i'),
            ]),
          ),
        ),
      ),
    );

    expect(find.text('Message 39'), findsOneWidget);
    expect(find.text('Message 0'), findsNothing);
  });

  testWidgets('LdConversation fling unfocuses the compose field', (
    tester,
  ) async {
    final composeFocus = FocusNode();
    addTearDown(composeFocus.dispose);

    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            Expanded(
              child: LdConversation(
                controller: _conversationController([
                  for (var i = 0; i < 40; i++)
                    LdUserMessageItem(id: 'u$i', text: 'Message $i'),
                ]),
              ),
            ),
            TextField(focusNode: composeFocus),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    composeFocus.requestFocus();
    await tester.pump();
    expect(composeFocus.hasFocus, isTrue);

    final listCenter = tester.getCenter(find.byType(ListView));
    final gesture = await tester.startGesture(listCenter);
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(composeFocus.hasFocus, isFalse);
  });

  testWidgets(
    'LdConversation keeps compose focus when dismissKeyboardOnFling is false',
    (tester) async {
      final composeFocus = FocusNode();
      addTearDown(composeFocus.dispose);

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              Expanded(
                child: LdConversation(
                  dismissKeyboardOnFling: false,
                  controller: _conversationController([
                    for (var i = 0; i < 40; i++)
                      LdUserMessageItem(id: 'u$i', text: 'Message $i'),
                  ]),
                ),
              ),
              TextField(focusNode: composeFocus),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      composeFocus.requestFocus();
      await tester.pump();
      expect(composeFocus.hasFocus, isTrue);

      final listCenter = tester.getCenter(find.byType(ListView));
      final gesture = await tester.startGesture(listCenter);
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(composeFocus.hasFocus, isTrue);
    },
  );

  testWidgets(
    'LdConversation keeps compose focus on an upward fling',
    (tester) async {
      final composeFocus = FocusNode();
      addTearDown(composeFocus.dispose);

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              Expanded(
                child: LdConversation(
                  controller: _conversationController([
                    for (var i = 0; i < 40; i++)
                      LdUserMessageItem(id: 'u$i', text: 'Message $i'),
                  ]),
                ),
              ),
              TextField(focusNode: composeFocus),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Leave the bottom so a finger-up drag can move toward newer messages.
      final listCenter = tester.getCenter(find.byType(ListView));
      final scrollUp = await tester.startGesture(listCenter);
      await scrollUp.moveBy(const Offset(0, 400));
      await scrollUp.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      composeFocus.requestFocus();
      await tester.pump();
      expect(composeFocus.hasFocus, isTrue);

      final gesture = await tester.startGesture(listCenter);
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(composeFocus.hasFocus, isTrue);
    },
  );

  testWidgets(
    'LdConversation keeps compose focus when the viewport shrinks',
    (tester) async {
      final composeFocus = FocusNode();
      addTearDown(composeFocus.dispose);
      var height = 600.0;

      Widget build() => _wrap(
        SizedBox(
          width: 400,
          height: height,
          child: Column(
            children: [
              Expanded(
                child: LdConversation(
                  controller: _conversationController([
                    for (var i = 0; i < 40; i++)
                      LdUserMessageItem(id: 'u$i', text: 'Message $i'),
                  ]),
                ),
              ),
              TextField(focusNode: composeFocus),
            ],
          ),
        ),
      );

      await tester.pumpWidget(build());
      await tester.pump();
      await tester.pump();

      composeFocus.requestFocus();
      await tester.pump();
      expect(composeFocus.hasFocus, isTrue);

      height = 320;
      await tester.pumpWidget(build());
      await tester.pump();
      await tester.pump();

      expect(composeFocus.hasFocus, isTrue);
    },
  );

  testWidgets('LdConversation follows new items while at the bottom', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    Widget build(List<LdConversationItem> items) => _wrap(
      SizedBox(
        width: 400,
        height: 600,
        child: LdConversation(scrollController: controller, controller: _conversationController(items)),
      ),
    );

    final items = <LdConversationItem>[
      for (var i = 0; i < 40; i++)
        LdUserMessageItem(id: 'u$i', text: 'Message $i'),
    ];

    await tester.pumpWidget(build(items));
    await tester.pump();
    await tester.pump();
    expect(
      controller.position.pixels,
      closeTo(controller.position.maxScrollExtent, 0.5),
    );

    await tester.pumpWidget(
      build([...items, const LdUserMessageItem(id: 'u40', text: 'Message 40')]),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Message 40'), findsOneWidget);
    expect(
      controller.position.pixels,
      closeTo(controller.position.maxScrollExtent, 0.5),
    );
  });

  testWidgets('LdConversation follows content growth while at the bottom', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var lastHeight = 100.0;

    Widget build(double height) => _wrap(
      SizedBox(
        width: 400,
        height: 600,
        child: LdConversation(
          scrollController: controller,
          group: false,
          itemBuilder: (context, item, isSingleton) => SizedBox(
            height: item.id == 'last' ? height : 50,
            child: Text(item.id),
          ),
          controller: _conversationController([
            for (var i = 0; i < 20; i++)
              LdUserMessageItem(id: 'u$i', text: 'u$i'),
            const LdUserMessageItem(id: 'last', text: 'last'),
          ]),
        ),
      ),
    );

    await tester.pumpWidget(build(lastHeight));
    await tester.pump();
    await tester.pump();
    expect(
      controller.position.pixels,
      closeTo(controller.position.maxScrollExtent, 0.5),
    );

    lastHeight = 300;
    await tester.pumpWidget(build(lastHeight));
    await tester.pump();
    await tester.pump();

    expect(
      controller.position.pixels,
      closeTo(controller.position.maxScrollExtent, 0.5),
    );
  });

  testWidgets('LdConversation keeps position when scrolled up', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    Widget build(List<LdConversationItem> items) => _wrap(
      SizedBox(
        width: 400,
        height: 600,
        child: LdConversation(scrollController: controller, controller: _conversationController(items)),
      ),
    );

    final items = <LdConversationItem>[
      for (var i = 0; i < 40; i++)
        LdUserMessageItem(id: 'u$i', text: 'Message $i'),
    ];

    await tester.pumpWidget(build(items));
    await tester.pump();
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pump();

    final pixelsAfterScrollUp = controller.position.pixels;
    expect(
      controller.position.maxScrollExtent - pixelsAfterScrollUp,
      greaterThan(80),
    );

    await tester.pumpWidget(
      build([...items, const LdUserMessageItem(id: 'u40', text: 'Message 40')]),
    );
    await tester.pump();
    await tester.pump();

    expect(controller.position.pixels, closeTo(pixelsAfterScrollUp, 0.5));
    expect(find.text('Message 40'), findsNothing);
  });

  testWidgets('LdToolCallCard opens detail modal on tap', (tester) async {
    const item = LdToolCallItem(
      id: 't1',
      name: 'search_docs',
      toolCallId: 'tc1',
      status: LdToolCallStatus.done,
      argsPreview: '{"q":"x"}',
      args: '{"q":"full query"}',
      result: 'found 3 docs',
    );

    await tester.pumpWidget(_wrap(LdToolCallCard(item: item)));
    await tester.pump();

    await tester.tap(find.text('search_docs'));
    await tester.pumpAndSettle();

    expect(find.text('Tool call'), findsOneWidget);
    expect(find.text('{\n  "q": "full query"\n}'), findsOneWidget);
    expect(find.text('found 3 docs'), findsOneWidget);
  });

  testWidgets('LdToolCallCard onPressed overrides default modal', (
    tester,
  ) async {
    var pressed = false;
    const item = LdToolCallItem(
      id: 't1',
      name: 'search_docs',
      toolCallId: 'tc1',
      status: LdToolCallStatus.done,
    );

    await tester.pumpWidget(
      _wrap(LdToolCallCard(item: item, onPressed: () => pressed = true)),
    );
    await tester.pump();

    await tester.tap(find.text('search_docs'));
    await tester.pump();

    expect(pressed, isTrue);
    expect(find.text('Tool call'), findsNothing);
  });

  testWidgets('LdTurnErrorCard shows the failure, not assistant markdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LdTurnErrorCard(
          item: LdTurnErrorItem(
            id: 'e1',
            message:
                'OpenRouter credits are exhausted, or this request exceeds remaining credit (HTTP 402).',
            code: 'provider_payment_required',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.textContaining('OpenRouter credits are exhausted'),
      findsOneWidget,
    );
    expect(find.text('Turn failed'), findsOneWidget);
    expect(find.byType(LdHint), findsOneWidget);
  });

  testWidgets('LdConversation renders LdTurnErrorItem via default builder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: _conversationController(const [
              LdUserMessageItem(id: 'u1', text: 'hello'),
              LdTurnErrorItem(id: 'e1', message: 'Gemini returned HTTP 400.'),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Gemini returned HTTP 400.'), findsOneWidget);
    expect(find.text('Turn failed'), findsOneWidget);
    expect(find.byType(LdTurnErrorCard), findsOneWidget);
  });

  group('LdOutgoingScope', () {
    LdComposeAttachment fileAttachment({
      String id = 'a1',
      String name = 'notes.md',
    }) {
      return LdComposeAttachment(
        id: id,
        name: name,
        mimeType: 'text/markdown',
        kind: LdAttachmentKind.file,
        file: XFile.fromData(Uint8List.fromList(const [1, 2, 3]), name: name),
      );
    }

    testWidgets(
      'submit mode shows the item and waits for persist before send',
      (tester) async {
        final persistGate = Completer<void>();
        final sent = <LdOutgoingMessage>[];

        await tester.pumpWidget(
          _wrap(
            _OutgoingHarness(
              persistWhen: LdAttachmentPersistWhen.submit,
              initialAttachments: [fileAttachment()],
              persist: (attachment) async* {
                yield const LdPersistEvent.progress(0.4);
                await persistGate.future;
                yield LdPersistEvent.done('remote-${attachment.id}');
              },
              send: (message) async => sent.add(message),
            ),
          ),
        );

        await tester.enterText(find.byType(TextField), 'hello');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
        await tester.pump();

        expect(find.text('hello'), findsWidgets);
        expect(
          find.byKey(const ValueKey('ld-persist-progress-a1')),
          findsOneWidget,
        );
        expect(sent, isEmpty);

        persistGate.complete();
        await tester.pump();
        await tester.pump();

        expect(sent, hasLength(1));
        expect(sent.single.text, 'hello');
        expect(sent.single.attachments.single.remoteId, 'remote-a1');
      },
    );

    testWidgets('submit mode retries persist from the bubble', (tester) async {
      var persistAttempts = 0;
      final sent = <LdOutgoingMessage>[];

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            persistWhen: LdAttachmentPersistWhen.submit,
            initialAttachments: [fileAttachment()],
            persist: (attachment) async* {
              persistAttempts++;
              if (persistAttempts == 1) {
                throw Exception('upload failed');
              }
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async => sent.add(message),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(sent, isEmpty);
      expect(find.byKey(const ValueKey('ld-persist-retry-a1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ld-persist-retry-a1')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 2);
      expect(sent, hasLength(1));
    });

    testWidgets('submit mode retries send without re-uploading', (
      tester,
    ) async {
      var persistAttempts = 0;
      var sendAttempts = 0;

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            persistWhen: LdAttachmentPersistWhen.submit,
            initialAttachments: [fileAttachment()],
            persist: (attachment) async* {
              persistAttempts++;
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async {
              sendAttempts++;
              if (sendAttempts == 1) {
                throw Exception('send failed');
              }
            },
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(sendAttempts, 1);
      expect(find.byKey(const ValueKey('ld-send-retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('ld-persist-retry-a1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('ld-send-retry')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(sendAttempts, 2);
      expect(find.byKey(const ValueKey('ld-send-retry')), findsNothing);
    });

    testWidgets('submit mode keeps in-flight messages independent', (
      tester,
    ) async {
      final firstPersist = Completer<void>();
      final secondPersist = Completer<void>();
      final sent = <String>[];
      final key = GlobalKey<_OutgoingHarnessState>();

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            key: key,
            persistWhen: LdAttachmentPersistWhen.submit,
            initialAttachments: [fileAttachment(id: 'a1')],
            persist: (attachment) async* {
              yield const LdPersistEvent.progress(0.2);
              if (attachment.id == 'a1') {
                await firstPersist.future;
              } else {
                await secondPersist.future;
              }
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async => sent.add(message.id),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'first');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();

      key.currentState!.replaceAttachments([fileAttachment(id: 'a2')]);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'second');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();

      expect(sent, isEmpty);
      expect(
        find.byKey(const ValueKey('ld-persist-progress-a1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('ld-persist-progress-a2')),
        findsOneWidget,
      );

      secondPersist.complete();
      await tester.pump();
      await tester.pump();

      expect(sent, hasLength(1));
      expect(find.text('second'), findsWidgets);

      firstPersist.complete();
      await tester.pump();
      await tester.pump();

      expect(sent, hasLength(2));
    });

    testWidgets('pick mode persists on pick and disables send until remoteId', (
      tester,
    ) async {
      final persistGate = Completer<void>();
      final sent = <LdOutgoingMessage>[];

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            persistWhen: LdAttachmentPersistWhen.pick,
            persist: (attachment) async* {
              yield const LdPersistEvent.progress(0.3);
              await persistGate.future;
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async => sent.add(message),
          ),
        ),
      );

      final scope = LdOutgoingScope.of(
        tester.element(find.byType(LdComposeBar)),
      );
      unawaited(scope.persistDraft(fileAttachment()));
      await tester.pump();

      final sendButton = tester.widget<LdButton>(
        find.byKey(const ValueKey('ld-compose-send')),
      );
      expect(sendButton.disabled, isTrue);
      expect(
        find.byKey(const ValueKey('ld-persist-progress-a1')),
        findsOneWidget,
      );
      expect(sent, isEmpty);

      persistGate.complete();
      await tester.pump();
      await tester.pump();

      expect(
        tester
            .widget<LdButton>(find.byKey(const ValueKey('ld-compose-send')))
            .disabled,
        isFalse,
      );

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();
      await tester.pump();

      expect(sent, hasLength(1));
      expect(sent.single.attachments.single.remoteId, 'remote-a1');
    });

    testWidgets('pick mode retries persist on the compose chip', (
      tester,
    ) async {
      var persistAttempts = 0;
      final sent = <LdOutgoingMessage>[];

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            persistWhen: LdAttachmentPersistWhen.pick,
            persist: (attachment) async* {
              persistAttempts++;
              if (persistAttempts == 1) {
                throw Exception('upload failed');
              }
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async => sent.add(message),
          ),
        ),
      );

      final scope = LdOutgoingScope.of(
        tester.element(find.byType(LdComposeBar)),
      );
      unawaited(scope.persistDraft(fileAttachment()));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(find.byKey(const ValueKey('ld-persist-retry-a1')), findsOneWidget);
      expect(
        tester
            .widget<LdButton>(find.byKey(const ValueKey('ld-compose-send')))
            .disabled,
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('ld-persist-retry-a1')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 2);
      expect(find.byKey(const ValueKey('ld-persist-retry-a1')), findsNothing);
      expect(
        tester
            .widget<LdButton>(find.byKey(const ValueKey('ld-compose-send')))
            .disabled,
        isFalse,
      );
      expect(sent, isEmpty);
    });

    testWidgets('pick mode shows send retry on the bubble after send fails', (
      tester,
    ) async {
      var persistAttempts = 0;
      var sendAttempts = 0;

      await tester.pumpWidget(
        _wrap(
          _OutgoingHarness(
            persistWhen: LdAttachmentPersistWhen.pick,
            persist: (attachment) async* {
              persistAttempts++;
              yield LdPersistEvent.done('remote-${attachment.id}');
            },
            send: (message) async {
              sendAttempts++;
              if (sendAttempts == 1) {
                throw Exception('send failed');
              }
            },
          ),
        ),
      );

      final scope = LdOutgoingScope.of(
        tester.element(find.byType(LdComposeBar)),
      );
      unawaited(scope.persistDraft(fileAttachment()));
      await tester.pump();
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(sendAttempts, 1);
      expect(find.byKey(const ValueKey('ld-persist-retry-a1')), findsNothing);
      expect(find.byKey(const ValueKey('ld-send-retry')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ld-send-retry')));
      await tester.pump();
      await tester.pump();

      expect(persistAttempts, 1);
      expect(sendAttempts, 2);
    });
  });

  group('transcript reference chips', () {
    testWidgets('user message renders a chip for a file token', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 420,
            child: LdUserBubble(text: 'check @lib/src/event.tl:19 now'),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsOneWidget);
      expect(find.text('event.tl (19)'), findsOneWidget);
      expect(find.textContaining('@lib/src/event.tl:19'), findsNothing);
      final chipRight = tester.getTopRight(find.byType(LdReferenceChip)).dx;
      expect(chipRight, greaterThan(210));
    });

    testWidgets('user message renders a chip for a quoted-text token', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 420,
            child: LdUserBubble(
              text: 'see [quoted line](#ld-ref:msg-1) here',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsOneWidget);
      expect(find.text('quoted line'), findsOneWidget);
    });

    testWidgets('agent markdown renders a file chip and fires onReferenceTap', (
      tester,
    ) async {
      LdReference? tapped;
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 420,
            child: LdAgentMarkdownReply(
              markdown: 'check @lib/src/event.tl:19 now',
              onReferenceTap: (reference) => tapped = reference,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsOneWidget);
      final chip = find.byType(LdReferenceChip);
      await tester.tap(chip);
      await tester.pump();
      expect(tapped, const LdFileReference(path: 'lib/src/event.tl', line: 19));
    });

    testWidgets('custom referenceBuilder overrides the default chip', (
      tester,
    ) async {
      Widget builder(BuildContext context, LdReference reference) =>
          Text('custom:${reference.toToken()}');

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              SizedBox(
                width: 420,
                child: LdUserBubble(
                  text: 'user @lib/a.dart:19',
                  referenceBuilder: builder,
                ),
              ),
              SizedBox(
                width: 420,
                child: LdAgentMarkdownReply(
                  markdown: 'agent @lib/b.dart:24',
                  referenceBuilder: builder,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsNothing);
      expect(find.text('custom:@lib/a.dart:19'), findsOneWidget);
      expect(find.text('custom:@lib/b.dart:24'), findsOneWidget);
    });

    testWidgets('LdConversation forwards reference hooks to default items', (
      tester,
    ) async {
      final tapped = <LdReference>[];
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 420,
            height: 600,
            child: LdConversation(
              controller: _conversationController(const [
                LdUserMessageItem(id: 'u1', text: 'user @lib/a.dart:19'),
                LdAgentMarkdownItem(id: 'a1', markdown: 'agent @lib/b.dart:24'),
              ]),
              referenceBuilder: (context, reference) =>
                  Text('host:${reference.toToken()}'),
              onReferenceTap: tapped.add,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsNothing);
      expect(find.text('host:@lib/a.dart:19'), findsOneWidget);
      expect(find.text('host:@lib/b.dart:24'), findsOneWidget);
      await tester.tap(find.text('host:@lib/b.dart:24'));
      await tester.pump();
      expect(tapped, [const LdFileReference(path: 'lib/b.dart', line: 24)]);
    });

    testWidgets(
      'host groupBuilder delegating to defaultItemBuilder keeps references',
      (tester) async {
        final tapped = <LdReference>[];
        Widget builder(BuildContext context, LdReference reference) =>
            Text('host:${reference.toToken()}');

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 420,
              height: 600,
              child: LdConversation(
                controller: _conversationController(const [
                  LdUserMessageItem(id: 'u1', text: 'user @lib/a.dart:19'),
                  LdAgentMarkdownItem(
                    id: 'a1',
                    markdown: 'agent @lib/b.dart:24',
                  ),
                ]),
                referenceBuilder: builder,
                onReferenceTap: tapped.add,
                groupBuilder: (context, group, itemBuilder) {
                  if (group is LdConversationSingletonGroup) {
                    return LdConversation.defaultItemBuilder(
                      context,
                      group.item,
                      true,
                      referenceBuilder: builder,
                      onReferenceTap: tapped.add,
                    );
                  }
                  return LdConversation.defaultGroupBuilder(
                    context,
                    group,
                    itemBuilder,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(LdReferenceChip), findsNothing);
        expect(find.text('host:@lib/a.dart:19'), findsOneWidget);
        expect(find.text('host:@lib/b.dart:24'), findsOneWidget);
        await tester.tap(find.text('host:@lib/b.dart:24'));
        await tester.pump();
        expect(tapped, [const LdFileReference(path: 'lib/b.dart', line: 24)]);
      },
    );

    testWidgets('user typed markdown renders without errors', (tester) async {
      const text =
          '# heading\n'
          '- item\n'
          '**bold**\n'
          '1. x\n'
          'https://example.com\n'
          'second line';
      await tester.pumpWidget(
        _wrap(const SizedBox(width: 420, child: LdUserBubble(text: text))),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(LdUserBubble), findsOneWidget);
      expect(find.byType(LdReferenceChip), findsNothing);
    });

    testWidgets('user bubble keeps attachments alongside reference chips', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 420,
            child: LdUserBubble(
              text: 'see @lib/a.dart:19',
              attachments: [
                LdComposeAttachment(
                  id: 'f1',
                  name: 'notes.md',
                  kind: LdAttachmentKind.file,
                  size: 2048,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('notes.md'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);
      expect(find.byType(LdReferenceChip), findsOneWidget);
    });

    testWidgets('user bubble keeps delivery error and retry chrome', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 420,
            child: LdUserBubble(
              text: 'failed @lib/a.dart:19',
              delivery: LdMessageDelivery.error,
              deliveryError: LdException(exception: Exception('offline')),
              onRetry: () => retries++,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('ld-send-error')), findsOneWidget);
      expect(find.byType(LdReferenceChip), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ld-send-retry')));
      await tester.pump();
      expect(retries, 1);
    });

    testWidgets('user bubble keeps fill layout with references', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 360,
            height: 120,
            child: LdUserBubble(fill: true, text: 'fill @lib/a.dart:19'),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(LdUserBubble));
      expect(size.width, 360);
      expect(size.height, 120);
      expect(find.byType(LdReferenceChip), findsOneWidget);
    });
  });

  testWidgets('LdContextUsageIndicator renders an icon-only option pill', (
    tester,
  ) async {
    const usage = LdContextUsage(estimatedTokens: 100, contextLimit: 0);

    await tester.pumpWidget(
      _wrap(LdContextUsageIndicator(contextUsage: usage, onTap: () {})),
    );
    await tester.pump();

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.size, isNotNull);
    expect(find.byType(LdComposeOption), findsOneWidget);
    expect(find.byType(Text), findsNothing);

    final shape = tester.widget<Container>(
      find.byKey(const Key('ldButton_shape')),
    );
    expect((shape.decoration as BoxDecoration).shape, BoxShape.circle);
  });

  testWidgets('LdContextUsageIndicator shows progress ring with limit', (
    tester,
  ) async {
    const usage = LdContextUsage(estimatedTokens: 64000, contextLimit: 128000);

    await tester.pumpWidget(
      _wrap(LdContextUsageIndicator(contextUsage: usage, onTap: () {})),
    );
    await tester.pump();

    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.value, 0.5);
    expect(find.byType(Text), findsNothing);
  });
  testWidgets('LdConversation centers content at containerMaxWidth', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        LdConversation(
          controller: _conversationController([
            const LdUserMessageItem(id: 'u1', text: 'Hello'),
          ]),
        ),
      ),
    );
    await tester.pump();

    final list = tester.widget<ListView>(find.byType(ListView));
    final padding = list.padding!.resolve(TextDirection.ltr);
    expect(padding.left, closeTo((1600 - 768) / 2, 0.5));
    expect(padding.right, closeTo((1600 - 768) / 2, 0.5));
  });
  testWidgets('LdAgentTaskOption shows the focused task as a compact option', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 400,
          child: LdAgentTaskOption(
            tasks: [
              LdAgentTask(
                id: 't1',
                label: 'Search docs',
                status: LdAgentTaskStatus.done,
              ),
              LdAgentTask(
                id: 't2',
                label: 'Draft reply',
                status: LdAgentTaskStatus.inProgress,
              ),
              LdAgentTask(
                id: 't3',
                label: 'Deliver',
                status: LdAgentTaskStatus.pending,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Draft reply'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);
    expect(find.byType(AppBarFrame), findsNothing);
    expect(find.byType(LdComposeOption), findsOneWidget);

    await tester.tap(find.byType(LdComposeOption));
    await tester.pumpAndSettle();

    final menu = find.byKey(const ValueKey('ld-agent-task-menu'));
    expect(menu, findsOneWidget);
    expect(
      find.descendant(of: menu, matching: find.text('Search docs')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: menu, matching: find.text('Deliver')),
      findsOneWidget,
    );
  });

  testWidgets('LdAgentTaskOption scrolls its label to the focused task', (
    tester,
  ) async {
    List<LdAgentTask> tasks(String focus) => [
      LdAgentTask(
        id: 't1',
        label: 'Search docs',
        status: focus == 't1'
            ? LdAgentTaskStatus.inProgress
            : LdAgentTaskStatus.done,
      ),
      LdAgentTask(
        id: 't2',
        label: 'Draft reply',
        status: focus == 't2'
            ? LdAgentTaskStatus.inProgress
            : LdAgentTaskStatus.done,
      ),
      LdAgentTask(
        id: 't3',
        label: 'Deliver',
        status: focus == 't3'
            ? LdAgentTaskStatus.inProgress
            : LdAgentTaskStatus.done,
      ),
    ];

    await tester.pumpWidget(
      _wrap(SizedBox(width: 400, child: LdAgentTaskOption(tasks: tasks('t1')))),
    );
    await tester.pump();
    await tester.pump();

    ScrollableState labelScrollable() => tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(LdComposeOption),
        matching: find.byType(Scrollable),
      ),
    );

    expect(labelScrollable().position.pixels, 0);

    await tester.pumpWidget(
      _wrap(SizedBox(width: 400, child: LdAgentTaskOption(tasks: tasks('t3')))),
    );
    await tester.pump();
    await tester.pump();

    expect(labelScrollable().position.pixels, greaterThan(0));
  });
  testWidgets('LdAgentTaskOption renders nothing when tasks are empty', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const LdAgentTaskOption(tasks: [])));
    await tester.pump();

    expect(find.byType(LdComposeOption), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('LdComposeOption supports disabled and active states', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Row(
          children: [
            const LdComposeOption(
              onPressed: null,
              child: Text('Disabled option'),
            ),
            LdComposeOption(
              active: true,
              onPressed: () => taps++,
              child: const Text('Active option'),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Disabled option'));
    await tester.pump();
    expect(taps, 0);

    await tester.tap(find.text('Active option'));
    await tester.pump();
    expect(taps, 1);
  });
  testWidgets('LdComposeBar renders options above the input row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        LdScaffold(
          body: LdComposeBar(
            controller: _compose(),
            options: [
              LdComposeOption(
                key: const ValueKey('compose-option-a'),
                onPressed: () {},
                child: const Text('Model'),
              ),
              const LdContextUsageIndicator(
                contextUsage: LdContextUsage(
                  estimatedTokens: 1024,
                  contextLimit: 8192,
                ),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final options = find.byKey(const ValueKey('compose-option-a'));
    final input = find.byType(TextField);
    expect(options, findsOneWidget);
    expect(find.byType(LdContextUsageIndicator), findsOneWidget);
    expect(
      tester.getRect(options).bottom,
      lessThanOrEqualTo(tester.getRect(input).top),
    );
    expect(
      tester.getRect(find.byType(LdContextUsageIndicator)).bottom,
      lessThanOrEqualTo(tester.getRect(input).top),
    );
    final rawAppBar = tester.widget<LdRawAppBar>(find.byType(LdRawAppBar));
    expect(rawAppBar.outsideDecoration, isNotNull);
    expect(
      find.descendant(
        of: find.byType(LdComposeBar),
        matching: find.byType(Wrap),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(LdComposeBar),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
  });
  testWidgets('LdChooseOptionTrigger selects through LdChoose', (tester) async {
    Set<String>? value = {'smart'};

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            return LdChoose.fromSelectItems<String>(
              label: 'Model',
              value: value,
              items: const [
                LdSelectItem(value: 'smart', child: Text('Smart')),
                LdSelectItem(value: 'fast', child: Text('Fast')),
              ],
              onChanged: (next) => setState(() => value = next),
              triggerBuilder: (context, config) =>
                  LdChooseOptionTrigger<LdSelectItem<String>, String>(
                    config: config,
                    leading: const Icon(LucideIcons.cpu),
                  ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LdComposeOption), findsOneWidget);
    expect(find.text('Smart'), findsOneWidget);
    expect(find.byIcon(LucideIcons.cpu), findsOneWidget);

    await tester.tap(find.byType(LdComposeOption));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fast'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ldChoose_done')));
    await tester.pumpAndSettle();

    expect(value, {'fast'});
    expect(find.text('Fast'), findsOneWidget);
    expect(find.text('Smart'), findsNothing);
  });
  testWidgets('LdComposeMenuOption selects an item from a context menu', (
    tester,
  ) async {
    var value = 'high';

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            return LdComposeMenuOption<String>(
              value: value,
              leading: const Icon(LucideIcons.brain),
              items: const [
                LdSelectItem(value: 'high', child: Text('Extra high')),
                LdSelectItem(value: 'normal', child: Text('Normal')),
                LdSelectItem(value: 'low', child: Text('Low')),
              ],
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Extra high'), findsOneWidget);
    expect(find.byIcon(LucideIcons.brain), findsOneWidget);

    await tester.tap(find.byType(LdComposeOption));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('ld-compose-menu-item-low')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-item-low')));
    await tester.pumpAndSettle();

    expect(value, 'low');
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Extra high'), findsNothing);
  });
  testWidgets('LdComposeMenuOption ignores disabled items', (tester) async {
    var value = 'high';

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            return LdComposeMenuOption<String>(
              value: value,
              items: const [
                LdSelectItem(value: 'high', child: Text('Extra high')),
                LdSelectItem(
                  value: 'low',
                  child: Text('Low'),
                  enabled: false,
                ),
              ],
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(LdComposeOption));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ld-compose-menu-item-low')));
    await tester.pumpAndSettle();

    expect(value, 'high');
  });
  testWidgets('LdCollapsibleSection follows activity group hover and reveal', (
    tester,
  ) async {
    final theme = LdTheme();
    await tester.pumpWidget(
      LdThemeProvider(
        theme: theme,
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: LdSystemPromptCard(
                item: const LdSystemPromptItem(
                  id: 's1',
                  content: 'You are a helpful assistant.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    AnimatedContainer container() => tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(LdCollapsibleSection),
        matching: find.byType(AnimatedContainer),
      ),
    );
    LdText title() => tester.widget<LdText>(
      find.descendant(
        of: find.byType(LdCollapsibleSection),
        matching: find.byType(LdText),
      ),
    );

    expect((container().decoration as BoxDecoration).color, theme.background);
    expect(title().color, theme.textMuted);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('System prompt')));
    await tester.pump();

    expect(title().color, theme.primaryColor);
    expect((container().decoration as BoxDecoration).color, theme.background);

    await tester.tap(find.text('System prompt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect((container().decoration as BoxDecoration).color, theme.surface);

    await mouse.removePointer();
  });
}

class _OutgoingHarness extends StatefulWidget {
  const _OutgoingHarness({
    super.key,
    required this.persistWhen,
    this.persist,
    this.send,
    this.sendNow,
    this.initialAttachments = const [],
    this.isBusy = false,
    this.onStop,
  });

  final LdAttachmentPersistWhen persistWhen;
  final LdAttachmentPersister? persist;
  final LdSendMessage? send;
  final LdSendMessage? sendNow;
  final List<LdComposeAttachment> initialAttachments;
  final bool isBusy;
  final VoidCallback? onStop;

  @override
  State<_OutgoingHarness> createState() => _OutgoingHarnessState();
}

class _OutgoingHarnessState extends State<_OutgoingHarness> {
  final items = <LdUserMessageItem>[];
  late final LdComposeBarController compose;

  @override
  void initState() {
    super.initState();
    compose = LdComposeBarController(
      attachments: widget.initialAttachments,
      isBusy: widget.isBusy,
      onStop: widget.onStop,
    );
  }

  @override
  void dispose() {
    compose.dispose();
    super.dispose();
  }

  void replaceAttachments(List<LdComposeAttachment> next) {
    compose.setAttachments(next);
  }

  @override
  Widget build(BuildContext context) {
    return LdOutgoingScope(
      persistWhen: widget.persistWhen,
      persistAttachment: widget.persist,
      send: widget.send,
      sendNow: widget.sendNow,
      onMessage: (item) {
        setState(() {
          final index = items.indexWhere((existing) => existing.id == item.id);
          if (index < 0) {
            items.add(item);
          } else {
            items[index] = item;
          }
        });
      },
      onDraftAttachment: (attachment) {
        final current = [...compose.attachments];
        final index = current.indexWhere(
          (existing) => existing.id == attachment.id,
        );
        if (index < 0) {
          current.add(attachment);
        } else {
          current[index] = attachment;
        }
        compose.setAttachments(current);
      },
      onSubmitted: () {
        compose.clearText();
        compose.clearAttachments();
      },
      child: Builder(
        builder: (context) {
          return LdScaffold(
            body: LdComposeBar(
              controller: compose,
              child: ListView(
                children: [
                  for (final item in items)
                    LdConversation.defaultItemBuilder(context, item, true),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
