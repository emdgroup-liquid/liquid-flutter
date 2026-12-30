import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _wrap(Widget child) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: child,
    ),
  );
}

Widget _launcher({
  required Stream<List<LdConversationItem>> stream,
  List<LdConversationItem> items = const [],
  bool barrierDismissible = true,
  required void Function(bool?) onResult,
}) {
  return _wrap(
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              final result = await showLdCompaction(
                context,
                stream,
                items: items,
                barrierDismissible: barrierDismissible,
              );
              onResult(result);
            },
            child: const Text('open compaction'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    ldDisableAnimations = false;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  testWidgets('showLdCompaction streams summary and closes on complete', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(controller.close);
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [
          LdUserMessageItem(id: 'u1', text: 'Hello'),
          LdAgentMarkdownItem(id: 'a1', markdown: 'Hi'),
        ],
        onResult: (value) => result = value,
      ),
    );

    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LdCompactionView), findsOneWidget);

    controller.add(const [
      LdCompactionSummaryItem(
        id: 's1',
        content: 'Partial summary',
        pieceCount: 2,
        tokenLabel: '10 › 2 tokens',
      ),
    ]);
    await tester.pump();
    expect(find.textContaining('Partial summary'), findsOneWidget);
    expect(find.text('2 pieces › 1 · 10 › 2 tokens'), findsOneWidget);

    controller.add(const [
      LdCompactionSummaryItem(
        id: 's1',
        content: 'Final summary',
        complete: true,
        pieceCount: 2,
        tokenLabel: '10 › 2 tokens',
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isTrue);
  });

  testWidgets('stream items supply the pieces when items are omitted', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(controller.close);
    bool? result;

    await tester.pumpWidget(
      _launcher(stream: controller.stream, onResult: (value) => result = value),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    controller.add(const [
      LdUserMessageItem(id: 'u1', text: 'Hello'),
      LdAgentMarkdownItem(id: 'a1', markdown: 'Hi'),
      LdCompactionSummaryItem(id: 's1', content: 'Summary'),
    ]);
    await tester.pump();
    expect(find.byKey(const ValueKey('compaction-piece-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('compaction-piece-1')), findsOneWidget);

    controller.add(const [
      LdUserMessageItem(id: 'u1', text: 'Hello'),
      LdAgentMarkdownItem(id: 'a1', markdown: 'Hi'),
      LdCompactionSummaryItem(id: 's1', content: 'Summary', complete: true),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isTrue);
  });

  testWidgets(
    'waits for the choreography before closing when stream finishes early',
    (tester) async {
      final controller = StreamController<List<LdConversationItem>>.broadcast();
      addTearDown(controller.close);
      bool? result;

      await tester.pumpWidget(
        _launcher(
          stream: controller.stream,
          items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
          onResult: (value) => result = value,
        ),
      );
      await tester.tap(find.text('open compaction'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      controller.add(const [
        LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
      ]);
      await tester.pump();

      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(LdCompactionView), findsOneWidget);

      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.byType(LdCompactionView), findsNothing);
      expect(result, isTrue);
    },
  );

  testWidgets(
    'dismissing the modal returns false and does not close the stream',
    (tester) async {
      ldDisableAnimations = true;
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controller = StreamController<List<LdConversationItem>>.broadcast();
      addTearDown(controller.close);
      bool? result;

      await tester.pumpWidget(
        _launcher(
          stream: controller.stream,
          items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
          onResult: (value) => result = value,
        ),
      );
      await tester.tap(find.text('open compaction'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.byType(LdCompactionView), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.byType(LdCompactionView), findsNothing);
      expect(result, isFalse);
      expect(controller.isClosed, isFalse);
    },
  );

  testWidgets('LdCompactionSummaryRow renders progress and completed states', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => LdConversation.defaultItemBuilder(
            context,
            const LdCompactionSummaryItem(
              id: 's1',
              content: 'Summary text',
              pieceCount: 3,
              tokenLabel: '10 › 2 tokens',
            ),
            true,
          ),
        ),
      ),
    );
    expect(find.byType(LdCompactionSummaryRow), findsOneWidget);
    expect(find.text('Compacting conversation…'), findsOneWidget);
    expect(find.text('3 pieces › 1 · 10 › 2 tokens'), findsOneWidget);
    expect(find.byType(LdLoader), findsOneWidget);
    expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0,
    );
    expect(
      tester.widgetList<LdReveal>(find.byType(LdReveal)).last.revealed,
      isFalse,
    );

    await tester.tap(find.text('Compacting conversation…'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widgetList<LdReveal>(find.byType(LdReveal)).last.revealed,
      isTrue,
    );
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0.5,
    );
    expect(find.byType(SelectableText), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => LdConversation.defaultItemBuilder(
            context,
            const LdCompactionSummaryItem(
              id: 's1',
              content: 'Summary text',
              complete: true,
              pieceCount: 3,
              tokenLabel: '10 › 2 tokens',
            ),
            true,
          ),
        ),
      ),
    );
    expect(find.text('Conversation compacted'), findsOneWidget);
    expect(find.byType(LdLoader), findsNothing);
    expect(find.byIcon(LucideIcons.archive), findsOneWidget);
  });

  test('LdCompactionSummaryItem.copyWith can clear nullable metadata', () {
    const item = LdCompactionSummaryItem(
      id: 's1',
      content: 'Summary',
      pieceCount: 2,
      tokenLabel: '10 › 2 tokens',
      title: 'Custom title',
    );

    final cleared = item.copyWith(
      pieceCount: null,
      tokenLabel: null,
      title: null,
    );

    expect(cleared.content, 'Summary');
    expect(cleared.pieceCount, isNull);
    expect(cleared.tokenLabel, isNull);
    expect(cleared.title, isNull);
  });

  testWidgets('LdCompactionSummaryRow omits pieces when count is unknown', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => LdConversation.defaultItemBuilder(
            context,
            const LdCompactionSummaryItem(
              id: 's1',
              content: 'Summary text',
              tokenLabel: '10 › 2 tokens',
            ),
            true,
          ),
        ),
      ),
    );

    expect(find.text('10 › 2 tokens'), findsOneWidget);
    expect(find.textContaining('0 pieces'), findsNothing);
  });

  testWidgets('stream errors close the compaction modal with false', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    controller.addError(StateError('summary failed'));
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isFalse);
  });

  testWidgets('stream closing without a completed summary returns false', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Partial'),
    ]);
    await tester.pump();
    await controller.close();
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isFalse);
  });

  testWidgets('repeated completed summaries report completion once', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    final results = <bool?>[];

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        onResult: results.add,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pump();
    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pumpAndSettle();

    expect(results, [true]);
  });

  testWidgets('empty items complete without errors', (tester) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result, isTrue);
  });

  testWidgets('showLdCompaction uses a sheet on a narrow screen', (
    tester,
  ) async {
    ldDisableAnimations = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    expect(
      Provider.of<LdModalRouteInfo?>(
        tester.element(find.byType(LdCompactionView)),
        listen: false,
      )?.isSheet,
      isTrue,
    );

    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('barrier dismissal returns false to showLdCompaction', (
    tester,
  ) async {
    ldDisableAnimations = true;
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isFalse);
  });

  testWidgets('barrierDismissible false keeps the modal open', (tester) async {
    ldDisableAnimations = true;
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    bool? result;

    await tester.pumpWidget(
      _launcher(
        stream: controller.stream,
        items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
        barrierDismissible: false,
        onResult: (value) => result = value,
      ),
    );
    await tester.tap(find.text('open compaction'));
    await tester.pump();
    await tester.pump();

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LdCompactionView), findsOneWidget);
    expect(result, isNull);

    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(LdCompactionView), findsNothing);
    expect(result, isTrue);
  });

  testWidgets('LdCompactionView stops its ticker after completion', (
    tester,
  ) async {
    ldDisableAnimations = true;
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    var completed = 0;

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: LdCompactionView(
            stream: controller.stream,
            items: const [LdUserMessageItem(id: 'u1', text: 'Hello')],
            onCompleted: () => completed++,
          ),
        ),
      ),
    );
    await tester.pump();
    controller.add(const [
      LdCompactionSummaryItem(id: 's1', content: 'Done', complete: true),
    ]);
    await tester.pump();
    await tester.pump();

    expect(completed, 1);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
