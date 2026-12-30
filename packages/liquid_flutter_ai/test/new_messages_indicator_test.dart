import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(body: child),
    ),
  );
}

Widget _conversation(
  ScrollController controller,
  List<LdConversationItem> items, {
  Widget Function(BuildContext, LdConversationItem, bool)? itemBuilder,
  bool showNewMessagesIndicator = true,
  LdConversationNewMessagesBuilder? newMessagesBuilder,
}) {
  return _wrap(
    SizedBox(
      width: 400,
      height: 600,
      child: LdConversation(
        controller: LdConversationController(items: items),
        scrollController: controller,
        group: itemBuilder == null,
        itemBuilder: itemBuilder,
        showNewMessagesIndicator: showNewMessagesIndicator,
        newMessagesBuilder: newMessagesBuilder,
      ),
    ),
  );
}

List<LdConversationItem> _seedTranscript({int count = 40}) => [
  for (var i = 0; i < count; i++)
    LdUserMessageItem(id: 'u$i', text: 'Message $i'),
];

Finder _indicator() => find.textContaining('new message');

/// The pending count shown by the built-in pill, read from its [LdCounter].
int _indicatorCount(WidgetTester tester) {
  final pill = find.ancestor(
    of: _indicator(),
    matching: find.byType(LdButton),
  );
  return tester
      .widget<LdCounter>(
        find.descendant(of: pill, matching: find.byType(LdCounter)),
      )
      .value
      .round();
}

/// Asserts the built-in pill is visible and shows [count] pending messages.
void _expectIndicator(WidgetTester tester, int count) {
  expect(_indicator(), findsOneWidget);
  expect(_indicatorCount(tester), count);
}

/// Two pumps so the initial bottom pin (queued as a metrics microtask) lands.
Future<void> _pumpSettled(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Mounts a 40-message conversation, waits for the initial pin, then drags
/// far enough up to leave the bottom band.
Future<void> _mountAndUnpin(
  WidgetTester tester,
  ScrollController controller, {
  bool showNewMessagesIndicator = true,
  LdConversationNewMessagesBuilder? newMessagesBuilder,
}) async {
  await tester.pumpWidget(
    _conversation(
      controller,
      _seedTranscript(),
      showNewMessagesIndicator: showNewMessagesIndicator,
      newMessagesBuilder: newMessagesBuilder,
    ),
  );
  await _pumpSettled(tester);
  expect(
    controller.position.pixels,
    closeTo(controller.position.maxScrollExtent, 0.5),
  );

  await tester.drag(find.byType(ListView), const Offset(0, 600));
  await tester.pumpAndSettle();
  expect(
    controller.position.maxScrollExtent - controller.position.pixels,
    greaterThan(80),
  );
}

Future<void> _appendAndSettle(
  WidgetTester tester,
  ScrollController controller,
  List<LdConversationItem> items, {
  Widget Function(BuildContext, LdConversationItem, bool)? itemBuilder,
  bool showNewMessagesIndicator = true,
  LdConversationNewMessagesBuilder? newMessagesBuilder,
}) async {
  await tester.pumpWidget(
    _conversation(
      controller,
      items,
      itemBuilder: itemBuilder,
      showNewMessagesIndicator: showNewMessagesIndicator,
      newMessagesBuilder: newMessagesBuilder,
    ),
  );
  await _pumpSettled(tester);
}

/// Drags the list toward the newest content until the bottom band is reached,
/// then settles.
Future<void> _dragToBottom(WidgetTester tester) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(ListView)),
  );
  await gesture.moveBy(const Offset(0, -250));
  await tester.pump();
  await gesture.moveBy(const Offset(0, -250));
  await tester.pump();
  await gesture.moveBy(const Offset(0, -250));
  await tester.pump();
  await gesture.moveBy(const Offset(0, -250));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets(
    'appending an agent item while scrolled up shows the indicator with the '
    'singular label at the bottom-center',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'New reply'),
        ],
      );

      _expectIndicator(tester, 1);
      expect(find.text(' new messages'), findsNothing);

      // Floating at the bottom-center of the 400x600 viewport.
      final rect = tester.getRect(find.byType(LdButton));
      expect(rect.center.dx, closeTo(200, 1));
      expect(rect.bottom, greaterThan(500));
    },
  );

  testWidgets(
    'the indicator floats above bottom app bars wrapping the conversation, '
    'whose heights arrive as MediaQuery padding, and above the keyboard',
    (tester) async {
      // Mirrors apps/example: LdConversation nested inside LdComposeBar (and
      // LdAgentTaskPanel), whose AppBarFrame overlays the bar surface on the
      // conversation and reports the accumulated bar heights through the
      // body's MediaQuery padding instead of shrinking the conversation.
      const barInset = 96.0;
      final controller = ScrollController();
      addTearDown(controller.dispose);

      Widget build(
        List<LdConversationItem> items, {
        EdgeInsets viewInsets = EdgeInsets.zero,
      }) {
        return LdThemeProvider(
          child: MaterialApp(
            localizationsDelegates: const [LiquidLocalizations.delegate],
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  padding: const EdgeInsets.only(bottom: barInset),
                  viewInsets: viewInsets,
                ),
                child: SizedBox(
                  width: 400,
                  height: 600,
                  child: LdConversation(
                    controller: LdConversationController(items: items),
                    scrollController: controller,
                    group: true,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(build(_seedTranscript()));
      await _pumpSettled(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();

      final withReply = [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'New reply'),
      ];

      await tester.pumpWidget(build(withReply));
      await _pumpSettled(tester);

      _expectIndicator(tester, 1);

      // The wrapping bars occupy the bottom `barInset` pixels of the
      // 400x600 viewport; the pill must sit above them, not behind.
      final rect = tester.getRect(find.byType(LdButton));
      expect(rect.bottom, lessThanOrEqualTo(600 - barInset));

      // With the keyboard open the compose bar floats above it; the pill
      // clears both the bars and the keyboard.
      await tester.pumpWidget(
        build(withReply, viewInsets: const EdgeInsets.only(bottom: 250)),
      );
      await _pumpSettled(tester);

      _expectIndicator(tester, 1);
      final keyboardRect = tester.getRect(find.byType(LdButton));
      expect(keyboardRect.bottom, lessThanOrEqualTo(600 - barInset - 250));
    },
  );

  testWidgets(
    'the built-in indicator renders its count in an LdCounter that tracks '
    'increments while the pill is visible',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'First reply'),
        ],
      );

      _expectIndicator(tester, 1);
      expect(
        find.descendant(
          of: find.byType(LdButton),
          matching: find.byType(LdCounter),
        ),
        findsOneWidget,
      );

      // One more agent item while the pill is visible: the counter tracks it.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'First reply'),
          const LdToolCallItem(id: 't40', name: 'search', toolCallId: 'tc40'),
        ],
      );

      _expectIndicator(tester, 2);
    },
  );

  testWidgets(
    'every agent item kind counts while user messages and system prompts '
    'never count',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a1', markdown: 'Reply'),
          const LdToolCallItem(id: 't1', name: 'search', toolCallId: 'tc1'),
          const LdApprovalItem(id: 'ap1', title: 'Allow?', status: LdApprovalStatus.pending),
          const LdReasoningItem(id: 'r1', content: 'Thinking'),
          const LdTurnErrorItem(id: 'e1', message: 'Failed'),
          const LdGenuiSurfaceItem(id: 'g1', surfaceId: 'surface-1'),
        ],
      );

      _expectIndicator(tester, 6);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a1', markdown: 'Reply'),
          const LdToolCallItem(id: 't1', name: 'search', toolCallId: 'tc1'),
          const LdApprovalItem(id: 'ap1', title: 'Allow?', status: LdApprovalStatus.pending),
          const LdReasoningItem(id: 'r1', content: 'Thinking'),
          const LdTurnErrorItem(id: 'e1', message: 'Failed'),
          const LdGenuiSurfaceItem(id: 'g1', surfaceId: 'surface-1'),
          const LdUserMessageItem(id: 'u40', text: 'User follow-up'),
          const LdSystemPromptItem(id: 's1', content: 'Extra system prompt'),
        ],
      );

      _expectIndicator(tester, 6);
    },
  );

  testWidgets(
    'streaming growth and status updates to an existing item neither trigger '
    'nor increment the indicator',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      final seed = <LdConversationItem>[
        for (var i = 0; i < 39; i++)
          LdUserMessageItem(id: 'u$i', text: 'Message $i'),
        const LdAgentMarkdownItem(id: 'a39', markdown: 'Short answer'),
      ];

      await tester.pumpWidget(_conversation(controller, seed));
      await _pumpSettled(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();

      // Same id, more streamed markdown: no trigger.
      await _appendAndSettle(
        tester,
        controller,
        [
          ...seed.take(39),
          const LdAgentMarkdownItem(
            id: 'a39',
            markdown: 'A much longer streaming answer',
            isStreaming: true,
          ),
        ],
      );
      expect(_indicator(), findsNothing);

      // A tool call arrives, then only its status changes.
      final withTool = [
        ...seed,
        const LdToolCallItem(
          id: 't40',
          name: 'search',
          toolCallId: 'tc40',
          status: LdToolCallStatus.pending,
        ),
      ];
      await _appendAndSettle(tester, controller, withTool);
      _expectIndicator(tester, 1);

      await _appendAndSettle(
        tester,
        controller,
        [
          ...withTool.take(40),
          const LdToolCallItem(
            id: 't40',
            name: 'search',
            toolCallId: 'tc40',
            status: LdToolCallStatus.done,
            result: 'found it',
          ),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets(
    'no indicator appears while pinned to bottom, and items seen while '
    'following never appear retroactively',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _conversation(controller, _seedTranscript()),
      );
      await _pumpSettled(tester);

      // Appends while following do not count.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      expect(_indicator(), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );

      // Scrolling up must not reveal a retroactive indicator.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(_indicator(), findsNothing);

      // Only genuinely new appends count from here on.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets('the count stays fixed when scrolling partway down', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _mountAndUnpin(tester, controller);

    await _appendAndSettle(
      tester,
      controller,
      [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
      ],
    );
    _expectIndicator(tester, 3);

    // Scroll partway toward the newest content without entering the band.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      controller.position.maxScrollExtent - controller.position.pixels,
      greaterThan(80),
    );
    _expectIndicator(tester, 3);
  });

  testWidgets(
    'manually scrolling to the bottom band hides the indicator and clears '
    'the count',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      _expectIndicator(tester, 3);

      // Drag toward the newest content until the bottom band is reached.
      await _dragToBottom(tester);

      expect(
        controller.position.maxScrollExtent - controller.position.pixels,
        lessThanOrEqualTo(80),
      );
      expect(_indicator(), findsNothing);

      // Scroll back up so a later append counts again — from zero, not 3.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(
        controller.position.maxScrollExtent - controller.position.pixels,
        greaterThan(80),
      );

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets(
    'tapping animates to the newest content, hides on arrival, re-pins, and '
    'follows subsequent appends',
    (tester) async {
      ldDisableAnimations = false;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      _expectIndicator(tester, 3);

      final startPixels = controller.position.pixels;
      final target = controller.position.maxScrollExtent;

      await tester.tap(_indicator());
      await tester.pump(); // Let the driven activity start.
      await tester.pump(const Duration(milliseconds: 125)); // Halfway.

      final progress =
          (controller.position.pixels - startPixels) / (target - startPixels);
      expect(progress, greaterThan(0.5), reason: 'ease-out covers most distance early');
      expect(progress, lessThan(1.0), reason: 'animation still running');
      _expectIndicator(tester, 3);

      // Explicit pumps instead of pumpAndSettle: the markdown bubbles that
      // scroll into view mount an infinitely repeating LdLoader while
      // animations are enabled, so pumpAndSettle would never settle.
      await tester.pump(const Duration(milliseconds: 250)); // Scroll lands.
      await tester.pump(); // Arrival handler clears the count; fade starts.
      await tester.pump(const Duration(milliseconds: 250)); // Fade completes.
      expect(_indicator(), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );

      // Re-pinned: a later append is followed without an indicator.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
      );
      expect(_indicator(), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );

  testWidgets(
    'content appended during the tap animation still lands on the newest '
    'content and re-pins',
    (tester) async {
      ldDisableAnimations = false;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      _expectIndicator(tester, 3);

      await tester.tap(_indicator());
      await tester.pump(); // Let the driven activity start.
      await tester.pump(const Duration(milliseconds: 100)); // Mid-animation.

      final animationTarget = controller.position.maxScrollExtent;

      // Agent items arrive mid-animation, growing maxScrollExtent past the
      // target the animation captured at tap time.
      final grew = [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        const LdAgentMarkdownItem(id: 'a44', markdown: 'Reply 44'),
        const LdAgentMarkdownItem(id: 'a45', markdown: 'Reply 45'),
      ];
      await tester.pumpWidget(_conversation(controller, grew));
      await tester.pump(); // Layout the new rows.
      expect(
        controller.position.maxScrollExtent,
        greaterThan(animationTarget),
        reason: 'the append must grow the scroll extent past the animation '
            'target captured at tap time',
      );

      // Explicit pumps instead of pumpAndSettle: the markdown bubbles mount
      // an infinitely repeating LdLoader while animations are enabled.
      await tester.pump(const Duration(milliseconds: 300)); // Scroll lands.
      await tester.pump(); // Arrival handler clears and re-pins.
      await tester.pump(const Duration(milliseconds: 250)); // Fade completes.

      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
        reason: 'lands on the newest content, not the stale animation target',
      );
      expect(_indicator(), findsNothing);

      // Re-pinned: a later append is followed without an indicator.
      await _appendAndSettle(
        tester,
        controller,
        [
          ...grew,
          const LdAgentMarkdownItem(id: 'a46', markdown: 'Reply 46'),
        ],
      );
      expect(_indicator(), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );

  testWidgets(
    'a user drag interrupts the tap animation and leaves the indicator '
    'visible',
    (tester) async {
      ldDisableAnimations = false;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );

      await tester.tap(_indicator());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60)); // Mid-animation.

      // Drag back toward older content mid-animation.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ListView)),
      );
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        controller.position.maxScrollExtent - controller.position.pixels,
        greaterThan(80),
        reason: 'the animation did not run to the bottom',
      );
      _expectIndicator(tester, 3);
    },
  );

  testWidgets('with reduced motion, tapping jumps instantly and hides at once', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _mountAndUnpin(tester, controller);

    await _appendAndSettle(
      tester,
      controller,
      [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
      ],
    );
    _expectIndicator(tester, 3);

    await tester.tap(_indicator());

    // No intermediate frames: the jump already landed.
    expect(
      controller.position.pixels,
      closeTo(controller.position.maxScrollExtent, 0.5),
    );
    await tester.pump();
    await tester.pump();
    expect(_indicator(), findsNothing);
  });

  testWidgets('emptying the transcript clears the count without counting the '
      'reseeded items', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _mountAndUnpin(tester, controller);

    await _appendAndSettle(
      tester,
      controller,
      [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
      ],
    );
    _expectIndicator(tester, 3);

    // Transcript reset: emptied.
    await tester.pumpWidget(_conversation(controller, const []));
    await _pumpSettled(tester);
    expect(_indicator(), findsNothing);

    // A fresh transcript seeds without counting; only later appends count.
    final reseeded = _seedTranscript(count: 20);
    await _appendAndSettle(tester, controller, reseeded);
    expect(_indicator(), findsNothing);

    await _appendAndSettle(
      tester,
      controller,
      [...reseeded, const LdAgentMarkdownItem(id: 'x1', markdown: 'New')],
    );
    _expectIndicator(tester, 1);
  });

  testWidgets(
    'a transcript whose tracked tail item disappears clears the count',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      _expectIndicator(tester, 3);

      // Whole-transcript swap: the tracked tail 'a42' is gone.
      await _appendAndSettle(
        tester,
        controller,
        [
          for (var i = 0; i < 40; i++)
            LdUserMessageItem(id: 'n$i', text: 'Fresh $i'),
        ],
      );
      expect(_indicator(), findsNothing);

      // Only appends after the new tail count.
      await _appendAndSettle(
        tester,
        controller,
        [
          for (var i = 0; i < 40; i++)
            LdUserMessageItem(id: 'n$i', text: 'Fresh $i'),
          const LdAgentMarkdownItem(id: 'x1', markdown: 'New'),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets('no indicator appears when the conversation does not overflow', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    Widget smallItemBuilder(
      BuildContext context,
      LdConversationItem item,
      bool isSingleton,
    ) {
      return SizedBox(height: 20, child: Text(item.id));
    }

    var items = <LdConversationItem>[
      for (var i = 0; i < 10; i++)
        LdUserMessageItem(id: 'u$i', text: 'Message $i'),
    ];

    await tester.pumpWidget(_conversation(controller, items, itemBuilder: smallItemBuilder));
    await _pumpSettled(tester);
    expect(controller.position.maxScrollExtent, 0);

    items = [
      ...items,
      const LdAgentMarkdownItem(id: 'a1', markdown: 'Reply 1'),
      const LdAgentMarkdownItem(id: 'a2', markdown: 'Reply 2'),
      const LdAgentMarkdownItem(id: 'a3', markdown: 'Reply 3'),
      const LdAgentMarkdownItem(id: 'a4', markdown: 'Reply 4'),
      const LdAgentMarkdownItem(id: 'a5', markdown: 'Reply 5'),
    ];
    await _appendAndSettle(
      tester,
      controller,
      items,
      itemBuilder: smallItemBuilder,
    );

    expect(controller.position.maxScrollExtent, 0);
    expect(_indicator(), findsNothing);
  });

  testWidgets(
    'the indicator is exposed as an accessible button whose label carries the '
    'count and the action',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        ],
      );
      expect(
        find.bySemanticsLabel('1 new message, scroll to bottom'),
        findsOneWidget,
      );

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
      );
      const label = '3 new messages, scroll to bottom';
      expect(find.bySemanticsLabel(label), findsOneWidget);

      // The finder matches the element owning the semantics node, so read
      // the node's data straight from it.
      final element = find.bySemanticsLabel(label).evaluate().single;
      final data = element.renderObject!.debugSemantics!.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(
        data.hasAction(SemanticsAction.tap),
        isTrue,
        reason: 'the node is activatable',
      );
    },
  );

  testWidgets(
    'showNewMessagesIndicator: false shows no indicator while scrolled up and '
    'keeps the scroll position unchanged',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(
        tester,
        controller,
        showNewMessagesIndicator: false,
      );

      final pixelsAfterScrollUp = controller.position.pixels;

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
        showNewMessagesIndicator: false,
      );

      expect(_indicator(), findsNothing);
      expect(find.text('Reply 40'), findsNothing);
      expect(controller.position.pixels, closeTo(pixelsAfterScrollUp, 0.5));
    },
  );

  testWidgets(
    'showNewMessagesIndicator: false keeps auto-following new items while '
    'pinned to the bottom',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _conversation(
          controller,
          _seedTranscript(),
          showNewMessagesIndicator: false,
        ),
      );
      await _pumpSettled(tester);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        ],
        showNewMessagesIndicator: false,
      );

      expect(_indicator(), findsNothing);
      expect(find.text('Reply 40'), findsOneWidget);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );

  testWidgets(
    'the disable flag takes precedence: newMessagesBuilder is never invoked '
    'while the indicator is disabled',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var builderInvocations = 0;
      Widget builder(BuildContext context, int count, VoidCallback onTap) {
        builderInvocations++;
        return Text('CUSTOM $count');
      }

      await _mountAndUnpin(
        tester,
        controller,
        showNewMessagesIndicator: false,
        newMessagesBuilder: builder,
      );

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        ],
        showNewMessagesIndicator: false,
        newMessagesBuilder: builder,
      );

      expect(builderInvocations, 0);
      expect(_indicator(), findsNothing);
    },
  );

  testWidgets(
    're-enabling the indicator after a disabled period counts only items '
    'appended after re-enabling, never the disabled-period backlog',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      // Disable the indicator.
      await _appendAndSettle(
        tester,
        controller,
        _seedTranscript(),
        showNewMessagesIndicator: false,
      );

      // Agent items appended while disabled are never counted.
      final disabledBacklog = [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
      ];
      await _appendAndSettle(
        tester,
        controller,
        disabledBacklog,
        showNewMessagesIndicator: false,
      );
      expect(_indicator(), findsNothing);

      // Re-enabling must not retroactively count the disabled-period backlog.
      await _appendAndSettle(tester, controller, disabledBacklog);
      expect(_indicator(), findsNothing);

      // Only appends after re-enabling count, from zero.
      await _appendAndSettle(
        tester,
        controller,
        [
          ...disabledBacklog,
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets(
    'disabling the indicator clears a pending count: re-enabling shows nothing '
    'until new agent items are appended',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      // A pending count exists while scrolled up.
      final withPending = [
        ..._seedTranscript(),
        const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
      ];
      await _appendAndSettle(tester, controller, withPending);
      _expectIndicator(tester, 3);

      // Disabling the indicator hides it.
      await _appendAndSettle(
        tester,
        controller,
        withPending,
        showNewMessagesIndicator: false,
      );
      expect(_indicator(), findsNothing);

      // Re-enabling must not resurrect the stale count.
      await _appendAndSettle(tester, controller, withPending);
      expect(_indicator(), findsNothing);

      // The count starts fresh: only appends after re-enabling count.
      await _appendAndSettle(
        tester,
        controller,
        [
          ...withPending,
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
      );
      _expectIndicator(tester, 1);
    },
  );

  testWidgets(
    'newMessagesBuilder is invoked only while the pending count is above zero '
    'and receives the current count',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final counts = <int>[];
      Widget builder(BuildContext context, int count, VoidCallback onTap) {
        counts.add(count);
        return Text('CUSTOM $count');
      }

      await _mountAndUnpin(tester, controller, newMessagesBuilder: builder);
      // Mounting and scrolling up happen at count 0: the builder stays idle.
      expect(counts, isEmpty);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        ],
        newMessagesBuilder: builder,
      );
      expect(counts, [1]);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        ],
        newMessagesBuilder: builder,
      );
      expect(counts, [1, 2]);
    },
  );

  testWidgets(
    'a custom builder renders its widget with the pending count at the '
    'bottom-center of the viewport',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget builder(BuildContext context, int count, VoidCallback onTap) {
        return Text('CUSTOM: $count pending');
      }

      await _mountAndUnpin(tester, controller, newMessagesBuilder: builder);
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        ],
        newMessagesBuilder: builder,
      );

      expect(find.text('CUSTOM: 2 pending'), findsOneWidget);
      expect(_indicator(), findsNothing);

      // Same overlay slot as the built-in pill: bottom-center of 400x600.
      final rect = tester.getRect(find.text('CUSTOM: 2 pending'));
      expect(rect.center.dx, closeTo(200, 1));
      expect(rect.bottom, greaterThan(500));
    },
  );

  testWidgets(
    'tapping the custom indicator scrolls to the bottom, re-pins, and clears '
    'the count',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final counts = <int>[];
      Widget builder(BuildContext context, int count, VoidCallback onTap) {
        counts.add(count);
        // A GestureDetector keeps the custom widget shader-free; Material
        // buttons pull in the ink sparkle shader asset on tap.
        return GestureDetector(onTap: onTap, child: Text('JUMP $count'));
      }

      await _mountAndUnpin(tester, controller, newMessagesBuilder: builder);
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
        newMessagesBuilder: builder,
      );
      expect(find.text('JUMP 3'), findsOneWidget);

      // Reduced motion (this file's default): the tap jumps instantly.
      await tester.tap(find.text('JUMP 3'));
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );

      await tester.pump();
      await tester.pump();
      expect(find.text('JUMP 3'), findsNothing);
      final invocationsAfterClear = counts.length;

      // Re-pinned: later appends follow without re-invoking the builder.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
        newMessagesBuilder: builder,
      );
      expect(counts.length, invocationsAfterClear);
      expect(find.text('JUMP 4'), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );

  testWidgets(
    'a builder returning an empty widget suppresses the indicator without '
    'affecting scrolling',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var invocations = 0;
      Widget builder(BuildContext context, int count, VoidCallback onTap) {
        invocations++;
        return const SizedBox.shrink();
      }

      await _mountAndUnpin(tester, controller, newMessagesBuilder: builder);
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ],
        newMessagesBuilder: builder,
      );

      // The builder ran, but nothing indicator-like renders.
      expect(invocations, greaterThan(0));
      expect(_indicator(), findsNothing);

      // Scrolling to the bottom by hand still works.
      await _dragToBottom(tester);

      expect(
        controller.position.maxScrollExtent - controller.position.pixels,
        lessThanOrEqualTo(80),
      );
      final invocationsAtBottom = invocations;

      // Appends while pinned still follow, with no further invocations.
      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
          const LdAgentMarkdownItem(id: 'a43', markdown: 'Reply 43'),
        ],
        newMessagesBuilder: builder,
      );
      expect(invocations, invocationsAtBottom);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );

  testWidgets(
    'with no builder supplied, the built-in pill remains the default',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _mountAndUnpin(tester, controller);

      await _appendAndSettle(
        tester,
        controller,
        [
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
        ],
        showNewMessagesIndicator: true,
        newMessagesBuilder: null,
      );

      _expectIndicator(tester, 1);
    },
  );

  testWidgets(
    'the built-in indicator coexists with host customizations: custom '
    'groupBuilder, header, footer, and padding',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      Widget customGroupBuilder(
        BuildContext context,
        LdConversationVisualGroup group,
        LdConversationItemBuilder itemBuilder,
      ) {
        return LdConversation.defaultGroupBuilder(context, group, itemBuilder);
      }

      Widget build(List<LdConversationItem> items) => _wrap(
        SizedBox(
          width: 400,
          height: 600,
          child: LdConversation(
            controller: LdConversationController(items: items),
            scrollController: controller,
            groupBuilder: customGroupBuilder,
            header: const Text('CONVERSATION HEADER'),
            footer: const Text('CONVERSATION FOOTER'),
            padding: const EdgeInsets.all(16),
          ),
        ),
      );

      await tester.pumpWidget(build(_seedTranscript()));
      await _pumpSettled(tester);
      // Opens pinned to the newest content: the footer row is visible and
      // the oldest-end header row is not built yet.
      expect(find.text('CONVERSATION FOOTER'), findsOneWidget);

      // Drag past the whole transcript so the oldest end (and the header
      // row) is built and visible.
      await tester.drag(find.byType(ListView), const Offset(0, 5000));
      await tester.pumpAndSettle();
      expect(
        controller.position.maxScrollExtent - controller.position.pixels,
        greaterThan(80),
      );
      expect(find.text('CONVERSATION HEADER'), findsOneWidget);

      await tester.pumpWidget(
        build([
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
        ]),
      );
      await _pumpSettled(tester);

      // The built-in pill still overlays the customized transcript.
      _expectIndicator(tester, 2);
      final rect = tester.getRect(find.byType(LdButton));
      expect(rect.center.dx, closeTo(200, 1));
      expect(rect.bottom, greaterThan(500));

      // Tap: reduced motion (this file's default) jumps to the newest.
      await tester.tap(_indicator());
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
      await tester.pump();
      await tester.pump();
      expect(_indicator(), findsNothing);
      // Back at the newest content: the footer is visible again.
      expect(find.text('CONVERSATION FOOTER'), findsOneWidget);

      // Re-pinned: a later append auto-follows without an indicator.
      await tester.pumpWidget(
        build([
          ..._seedTranscript(),
          const LdAgentMarkdownItem(id: 'a40', markdown: 'Reply 40'),
          const LdAgentMarkdownItem(id: 'a41', markdown: 'Reply 41'),
          const LdAgentMarkdownItem(id: 'a42', markdown: 'Reply 42'),
        ]),
      );
      await _pumpSettled(tester);
      expect(_indicator(), findsNothing);
      expect(
        controller.position.pixels,
        closeTo(controller.position.maxScrollExtent, 0.5),
      );
    },
  );
}