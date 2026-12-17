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
}) {
  return _wrap(
    SizedBox(
      width: 400,
      height: 600,
      child: LdConversation(
        scrollController: controller,
        group: itemBuilder == null,
        itemBuilder: itemBuilder,
        items: items,
      ),
    ),
  );
}

List<LdConversationItem> _seedTranscript({int count = 40}) => [
  for (var i = 0; i < count; i++)
    LdUserMessageItem(id: 'u$i', text: 'Message $i'),
];

Finder _indicator() => find.textContaining('new message');

/// Two pumps so the initial bottom pin (queued as a metrics microtask) lands.
Future<void> _pumpSettled(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Mounts a 40-message conversation, waits for the initial pin, then drags
/// far enough up to leave the bottom band.
Future<void> _mountAndUnpin(WidgetTester tester, ScrollController controller) async {
  await tester.pumpWidget(
    _conversation(controller, _seedTranscript()),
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
}) async {
  await tester.pumpWidget(_conversation(controller, items, itemBuilder: itemBuilder));
  await _pumpSettled(tester);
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

      expect(find.text('1 new message'), findsOneWidget);
      expect(find.text('1 new messages'), findsNothing);

      // Floating at the bottom-center of the 400x600 viewport.
      final rect = tester.getRect(find.byType(LdButton));
      expect(rect.center.dx, closeTo(200, 1));
      expect(rect.bottom, greaterThan(500));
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

      expect(find.text('6 new messages'), findsOneWidget);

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

      expect(find.text('6 new messages'), findsOneWidget);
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
      expect(find.text('1 new message'), findsOneWidget);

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
      expect(find.text('1 new message'), findsOneWidget);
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
      expect(find.text('1 new message'), findsOneWidget);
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
    expect(find.text('3 new messages'), findsOneWidget);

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
    expect(find.text('3 new messages'), findsOneWidget);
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
      expect(find.text('3 new messages'), findsOneWidget);

      // Drag toward the newest content until the bottom band is reached.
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
      expect(find.text('1 new message'), findsOneWidget);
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
      expect(find.text('3 new messages'), findsOneWidget);

      final startPixels = controller.position.pixels;
      final target = controller.position.maxScrollExtent;

      await tester.tap(find.text('3 new messages'));
      await tester.pump(); // Let the driven activity start.
      await tester.pump(const Duration(milliseconds: 125)); // Halfway.

      final progress =
          (controller.position.pixels - startPixels) / (target - startPixels);
      expect(progress, greaterThan(0.5), reason: 'ease-out covers most distance early');
      expect(progress, lessThan(1.0), reason: 'animation still running');
      expect(find.text('3 new messages'), findsOneWidget);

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

      await tester.tap(find.text('3 new messages'));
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
      expect(find.text('3 new messages'), findsOneWidget);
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
    expect(find.text('3 new messages'), findsOneWidget);

    await tester.tap(find.text('3 new messages'));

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
    expect(find.text('3 new messages'), findsOneWidget);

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
    expect(find.text('1 new message'), findsOneWidget);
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
      expect(find.text('3 new messages'), findsOneWidget);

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
      expect(find.text('1 new message'), findsOneWidget);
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
}