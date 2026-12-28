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

LdComposeBarController _compose(
  TextEditingController textController, {
  ValueChanged<String>? onSend,
}) {
  final controller = LdComposeBarController(
    textController: textController,
    onSend: onSend,
  );
  addTearDown(controller.dispose);
  return controller;
}

/// Character count of the emitted span tree, counting each [WidgetSpan] as the
/// single placeholder character it contributes to plain text.
int _spanLength(InlineSpan span) {
  if (span is TextSpan) {
    var length = span.text?.length ?? 0;
    for (final child in span.children ?? const <InlineSpan>[]) {
      length += _spanLength(child);
    }
    return length;
  }
  if (span is WidgetSpan) return 1;
  return 0;
}

List<InlineSpan> _flatten(InlineSpan span) {
  if (span is TextSpan) {
    return [
      if (span.text != null && span.text!.isNotEmpty) span,
      for (final child in span.children ?? const <InlineSpan>[])
        ..._flatten(child),
    ];
  }
  return [span];
}

List<LdReferenceChip> _chips(InlineSpan span) => _flatten(span)
    .whereType<WidgetSpan>()
    .map((s) => s.child)
    .whereType<LdReferenceChip>()
    .toList();

Future<TextSpan> _buildSpan(
  WidgetTester tester,
  LdReferenceEditingController controller, {
  bool withComposing = false,
}) async {
  late BuildContext context;
  await tester.pumpWidget(
    _wrap(
      Builder(
        builder: (ctx) {
          context = ctx;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return controller.buildTextSpan(
    context: context,
    style: const TextStyle(fontSize: 14),
    withComposing: withComposing,
  );
}

void main() {
  group('flat-text invariant', () {
    testWidgets('plain text round-trips span length', (tester) async {
      final controller = LdReferenceEditingController(text: 'hello world');

      final span = await _buildSpan(tester, controller);

      expect(_spanLength(span), 'hello world'.length);
      expect(_chips(span), isEmpty);
    });

    testWidgets('one token renders a chip and keeps the source length', (
      tester,
    ) async {
      const token = '@lib/a.dart:19';
      final controller = LdReferenceEditingController(text: token);

      final span = await _buildSpan(tester, controller);

      expect(_spanLength(span), token.length);
      final chips = _chips(span);
      expect(chips, hasLength(1));
      expect(
        chips.single.reference,
        const LdFileReference(path: 'lib/a.dart', line: 19),
      );
      final hidden = _flatten(
        span,
      ).whereType<TextSpan>().where((s) => s.style?.fontSize == 0.001);
      expect(hidden.map((s) => s.text).join().length, token.length - 1);
    });

    testWidgets('several tokens each render one chip', (tester) async {
      final token = const LdTextReference(
        messageId: 'msg-1',
        excerpt: 'quoted',
      ).toToken();
      final source = 'fix @lib/a.dart:19 and $token please';
      final controller = LdReferenceEditingController(text: source);

      final span = await _buildSpan(tester, controller);

      expect(_spanLength(span), source.length);
      final chips = _chips(span);
      expect(chips, hasLength(2));
      expect(
        chips[0].reference,
        const LdFileReference(path: 'lib/a.dart', line: 19),
      );
      expect(
        chips[1].reference,
        const LdTextReference(messageId: 'msg-1', excerpt: 'quoted'),
      );
    });

    testWidgets('text around tokens and newlines keeps the invariant', (
      tester,
    ) async {
      const source = 'before\n@lib/a.dart:19-24\nafter';
      final controller = LdReferenceEditingController(text: source);

      final span = await _buildSpan(tester, controller);

      expect(_spanLength(span), source.length);
      expect(_chips(span), hasLength(1));
    });
  });

  group('insertFileReference', () {
    test('at offset 0 on empty text adds token and trailing space', () {
      final controller = LdReferenceEditingController();
      controller.insertFileReference('lib/a.dart', line: 19);

      expect(controller.text, '@lib/a.dart:19 ');
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.baseOffset, controller.text.length);
      expect(LdReference.parseAll(controller.text), [
        const LdFileReference(path: 'lib/a.dart', line: 19),
      ]);
    });

    test('mid-word inserts a leading separator before the token', () {
      final controller = LdReferenceEditingController(text: 'checkthis');
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: 5),
      );

      controller.insertFileReference('lib/a.dart', line: 19, endLine: 24);

      expect(controller.text, 'check @lib/a.dart:19-24 this');
      expect(
        controller.selection.baseOffset,
        'check @lib/a.dart:19-24 '.length,
      );
      expect(LdReference.parseAll(controller.text), [
        const LdFileReference(path: 'lib/a.dart', line: 19, endLine: 24),
      ]);
    });

    test('replaces the current selection', () {
      final controller = LdReferenceEditingController(text: 'fix old now');
      controller.value = controller.value.copyWith(
        selection: const TextSelection(baseOffset: 4, extentOffset: 7),
      );

      controller.insertFileReference('lib/a.dart');

      expect(controller.text, 'fix @lib/a.dart  now');
      expect(LdReference.parseAll(controller.text), [
        const LdFileReference(path: 'lib/a.dart'),
      ]);
    });

    test('adjacent to another token keeps both tokens valid', () {
      final controller = LdReferenceEditingController(text: '@lib/a.dart:19');
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: 14),
      );

      controller.insertFileReference('lib/b.dart', line: 3);

      expect(controller.text, '@lib/a.dart:19 @lib/b.dart:3 ');
      expect(LdReference.parseAll(controller.text), [
        const LdFileReference(path: 'lib/a.dart', line: 19),
        const LdFileReference(path: 'lib/b.dart', line: 3),
      ]);
    });

    test('rejects a reference that would not parse back', () {
      final controller = LdReferenceEditingController(text: 'keep');

      controller.insertFileReference('lib/no-extension');

      expect(controller.text, 'keep');
    });

    test('caret inside an existing token replaces the whole token', () {
      final controller = LdReferenceEditingController(
        text: 'a @lib/a.dart:19 b',
      );
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: 6),
      );

      controller.insertFileReference('lib/b.dart', line: 3);

      expect(controller.text, 'a @lib/b.dart:3  b');
      expect(controller.text, isNot(contains('/a.dart:19')));
      expect(controller.text, isNot(contains('19 b')));
      expect(LdReference.parseAll(controller.text), [
        const LdFileReference(path: 'lib/b.dart', line: 3),
      ]);
      expect(controller.selection.baseOffset, 'a @lib/b.dart:3 '.length);
    });

    test(
      'selection partially overlapping a token replaces the whole token',
      () {
        final cases = <(TextSelection, String)>[
          (
            const TextSelection(baseOffset: 4, extentOffset: 8),
            'a @lib/b.dart:3  b',
          ),
          (
            const TextSelection(baseOffset: 0, extentOffset: 5),
            '@lib/b.dart:3  b',
          ),
          (
            const TextSelection(baseOffset: 2, extentOffset: 16),
            'a @lib/b.dart:3  b',
          ),
        ];
        for (final (selection, expected) in cases) {
          final controller = LdReferenceEditingController(
            text: 'a @lib/a.dart:19 b',
          );
          controller.value = controller.value.copyWith(selection: selection);

          controller.insertFileReference('lib/b.dart', line: 3);

          expect(controller.text, expected, reason: '$selection');
          expect(controller.text, isNot(contains('/a.dart:19')));
          expect(LdReference.parseAll(controller.text), [
            const LdFileReference(path: 'lib/b.dart', line: 3),
          ]);
        }
      },
    );
  });

  group('insertTextReference', () {
    test('inserts a quoted-text token that parses back', () {
      const reference = LdTextReference(
        messageId: 'msg 1',
        excerpt: 'quoted **text**',
      );
      final controller = LdReferenceEditingController(text: 'say');
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: 3),
      );

      controller.insertTextReference(reference);

      expect(controller.text, 'say ${reference.toToken()} ');
      expect(controller.selection.baseOffset, controller.text.length);
      expect(LdReference.parseAll(controller.text), [reference]);
    });

    test('rejects a text token that does not round-trip', () {
      const reference = LdTextReference(
        messageId: 'msg-1',
        excerpt: 'line1\nline2',
      );
      final controller = LdReferenceEditingController();

      controller.insertTextReference(reference);

      expect(controller.text, isEmpty);
    });

    test('caret inside an existing token replaces the whole token', () {
      const oldToken = '[quoted](#ld-ref:msg-1)';
      const reference = LdTextReference(
        messageId: 'msg-2',
        excerpt: 'new quote',
      );
      final controller = LdReferenceEditingController(text: 'a $oldToken b');
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: 7),
      );

      controller.insertTextReference(reference);

      final token = reference.toToken();
      expect(controller.text, 'a $token  b');
      expect(controller.text, isNot(contains('msg-1')));
      expect(controller.text, isNot(contains('quoted')));
      expect(LdReference.parseAll(controller.text), [reference]);
      expect(controller.selection.baseOffset, 'a $token '.length);
    });

    test(
      'selection partially overlapping a token replaces the whole token',
      () {
        const oldToken = '[quoted](#ld-ref:msg-1)';
        const reference = LdTextReference(
          messageId: 'msg-2',
          excerpt: 'new quote',
        );
        final token = reference.toToken();
        final cases = <(TextSelection, String)>[
          (const TextSelection(baseOffset: 4, extentOffset: 8), 'a $token  b'),
          (const TextSelection(baseOffset: 0, extentOffset: 5), '$token  b'),
        ];
        for (final (selection, expected) in cases) {
          final controller = LdReferenceEditingController(
            text: 'a $oldToken b',
          );
          controller.value = controller.value.copyWith(selection: selection);

          controller.insertTextReference(reference);

          expect(controller.text, expected, reason: '$selection');
          expect(controller.text, isNot(contains('msg-1')));
          expect(LdReference.parseAll(controller.text), [reference]);
        }
      },
    );
  });

  group('atomic token edits', () {
    const token = '@lib/a.dart:19';
    const source = 'a $token b';
    const tokenStart = 2;
    const tokenEnd = tokenStart + token.length;
    const withoutToken = 'a  b';

    void select(TextEditingController controller, TextSelection selection) {
      controller.value = controller.value.copyWith(selection: selection);
    }

    test('Backspace at every offset touching the token removes it whole', () {
      for (var offset = tokenStart + 1; offset <= tokenEnd; offset++) {
        final controller = LdReferenceEditingController(text: source);
        select(controller, TextSelection.collapsed(offset: offset));

        final newText =
            source.substring(0, offset - 1) + source.substring(offset);
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: offset - 1),
        );

        expect(controller.text, withoutToken, reason: 'backspace at $offset');
        expect(controller.selection.baseOffset, tokenStart);
        expect(LdReference.parseAll(controller.text), isEmpty);
      }
    });

    test('Delete at every offset touching the token removes it whole', () {
      for (var offset = tokenStart; offset < tokenEnd; offset++) {
        final controller = LdReferenceEditingController(text: source);
        select(controller, TextSelection.collapsed(offset: offset));

        final newText =
            source.substring(0, offset) + source.substring(offset + 1);
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: offset),
        );

        expect(controller.text, withoutToken, reason: 'delete at $offset');
        expect(controller.selection.baseOffset, tokenStart);
        expect(LdReference.parseAll(controller.text), isEmpty);
      }
    });

    test('editing just outside the token leaves it intact', () {
      const spacedSource = 'x. $token b';
      const spacedStart = 3;
      const spacedEnd = spacedStart + token.length;

      final backspace = LdReferenceEditingController(text: spacedSource);
      select(backspace, const TextSelection.collapsed(offset: spacedStart));
      backspace.value = TextEditingValue(
        text:
            spacedSource.substring(0, spacedStart - 1) +
            spacedSource.substring(spacedStart),
        selection: const TextSelection.collapsed(offset: spacedStart - 1),
      );
      expect(backspace.text, contains(token));
      expect(LdReference.parseAll(backspace.text), hasLength(1));

      final delete = LdReferenceEditingController(text: spacedSource);
      select(delete, const TextSelection.collapsed(offset: spacedEnd));
      delete.value = TextEditingValue(
        text:
            spacedSource.substring(0, spacedEnd) +
            spacedSource.substring(spacedEnd + 1),
        selection: const TextSelection.collapsed(offset: spacedEnd),
      );
      expect(delete.text, contains(token));
      expect(LdReference.parseAll(delete.text), hasLength(1));
    });

    test('replacing a selection partially overlapping a token removes it', () {
      final cases = <(TextSelection, String, String)>[
        (const TextSelection(baseOffset: 5, extentOffset: 18), 'X', 'a X'),
        (const TextSelection(baseOffset: 0, extentOffset: 5), 'X', 'X b'),
        (const TextSelection(baseOffset: 4, extentOffset: 8), 'X', 'a X b'),
        (const TextSelection(baseOffset: 5, extentOffset: 12), '', 'a  b'),
      ];

      for (final (selection, replacement, expected) in cases) {
        final controller = LdReferenceEditingController(text: source);
        select(controller, selection);

        final newText = source.replaceRange(
          selection.start,
          selection.end,
          replacement,
        );
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(
            offset: selection.start + replacement.length,
          ),
        );

        expect(controller.text, expected, reason: '$selection -> $replacement');
        expect(LdReference.parseAll(controller.text), isEmpty);
      }
    });

    test('stepping the caret into a token snaps to its edge', () {
      const tokenStart = 2;
      const tokenEnd = tokenStart + token.length;

      final left = LdReferenceEditingController(text: source);
      select(left, const TextSelection.collapsed(offset: tokenEnd));
      left.value = left.value.copyWith(
        selection: const TextSelection.collapsed(offset: tokenEnd - 1),
      );
      expect(left.selection.baseOffset, tokenStart);

      final right = LdReferenceEditingController(text: source);
      select(right, const TextSelection.collapsed(offset: tokenStart));
      right.value = right.value.copyWith(
        selection: const TextSelection.collapsed(offset: tokenStart + 1),
      );
      expect(right.selection.baseOffset, tokenEnd);
    });

    test('typing a space at either token edge keeps the token intact', () {
      const tokenStart = 2;
      const tokenEnd = tokenStart + token.length;

      for (final caret in [tokenStart, tokenEnd]) {
        final controller = LdReferenceEditingController(text: source);
        select(controller, TextSelection.collapsed(offset: caret));

        final newText =
            '${source.substring(0, caret)} ${source.substring(caret)}';
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: caret + 1),
        );

        expect(controller.text, contains(token), reason: 'space at $caret');
        expect(LdReference.parseAll(controller.text), hasLength(1));
      }
    });

    test('arrowing into a token then pressing space keeps the token', () {
      const tokenStart = 2;
      const tokenEnd = tokenStart + token.length;
      final controller = LdReferenceEditingController(text: source);
      select(controller, const TextSelection.collapsed(offset: tokenEnd));

      // Step left into the hidden token text; selection snaps to token start.
      controller.value = controller.value.copyWith(
        selection: const TextSelection.collapsed(offset: tokenEnd - 1),
      );
      final caret = controller.selection.baseOffset;
      expect(caret, tokenStart);

      final newText =
          '${source.substring(0, caret)} ${source.substring(caret)}';
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: caret + 1),
      );

      expect(controller.text, contains(token));
      expect(LdReference.parseAll(controller.text), hasLength(1));
      expect(controller.text, 'a  $token b');
    });

    test('inserting inside a token removes the whole token', () {
      final controller = LdReferenceEditingController(text: source);
      select(controller, const TextSelection.collapsed(offset: 6));

      final newText = '${source.substring(0, 6)}X${source.substring(6)}';
      controller.value = TextEditingValue(
        text: newText,
        selection: const TextSelection.collapsed(offset: 7),
      );

      expect(controller.text, 'a X b');
      expect(controller.selection.baseOffset, 3);
    });
  });

  group('reference chips in the field', () {
    testWidgets('chip X dismissal removes exactly that token', (tester) async {
      const token = '@lib/a.dart:19';
      final controller = LdReferenceEditingController(
        text: 'before $token after',
      );

      await tester.pumpWidget(
        _wrap(TextField(controller: controller, maxLines: 2)),
      );
      await tester.pump();

      expect(find.byType(LdReferenceChip), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ld-reference-chip-dismiss')));
      await tester.pump();

      expect(controller.text, 'before  after');
    });

    testWidgets('chip onTap forwards the tapped reference', (tester) async {
      final controller = LdReferenceEditingController(
        text: 'see @lib/a.dart:19',
      );
      final tapped = <LdReference>[];
      controller.onTap = tapped.add;

      final span = await _buildSpan(tester, controller);
      _chips(span).single.onTap!.call();

      expect(tapped, [const LdFileReference(path: 'lib/a.dart', line: 19)]);
    });

    testWidgets('composing range passes through to the base controller', (
      tester,
    ) async {
      final controller = LdReferenceEditingController();
      controller.value = const TextEditingValue(
        text: '@lib/a.dart:19',
        selection: TextSelection.collapsed(offset: 0),
        composing: TextRange(start: 0, end: 4),
      );

      final span = await _buildSpan(tester, controller, withComposing: true);

      expect(_chips(span), isEmpty);
      expect(span.toPlainText(), '@lib/a.dart:19');
    });
  });

  group('references getter', () {
    test('deduplicates parsed references and ignores invalid tokens', () {
      final token = const LdTextReference(
        messageId: 'm',
        excerpt: 'quote',
      ).toToken();
      final controller = LdReferenceEditingController(
        text: '@lib/a.dart:19 @lib/a.dart:19 $token @word @lib/b.dart',
      );

      expect(controller.references, [
        const LdFileReference(path: 'lib/a.dart', line: 19),
        const LdTextReference(messageId: 'm', excerpt: 'quote'),
        const LdFileReference(path: 'lib/b.dart'),
      ]);
      expect(controller.references, same(controller.references));
    });

    test('updates after edits', () {
      final controller = LdReferenceEditingController(
        text: 'see @lib/a.dart:19',
      );
      expect(controller.references, [
        const LdFileReference(path: 'lib/a.dart', line: 19),
      ]);

      controller.value = const TextEditingValue(
        text: 'see',
        selection: TextSelection.collapsed(offset: 3),
      );
      expect(controller.references, isEmpty);

      controller.insertFileReference('lib/b.dart', line: 2);
      expect(controller.references, [
        const LdFileReference(path: 'lib/b.dart', line: 2),
      ]);
    });
  });

  testWidgets('compose chip stays compact and fits inside the input', (
    tester,
  ) async {
    ldDisableAnimations = true;
    addTearDown(() => ldDisableAnimations = false);
    const token = '@lib/a.dart:19';
    final controller = LdReferenceEditingController(
      text: 'check $token please',
    );

    await tester.pumpWidget(
      _wrap(
        LdScaffold(
          body: LdComposeBar(
            controller: _compose(controller, onSend: (_) {}),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final chipSize = tester.getSize(find.byType(LdReferenceChip));
    expect(chipSize.height, lessThanOrEqualTo(32.01));
    expect(
      tester.getSize(find.byKey(const ValueKey('ld-reference-chip-dismiss'))),
      const Size(32, 32),
    );

    final chipRect = tester.getRect(find.byType(LdReferenceChip));
    final inputRect = tester.getRect(
      find.byKey(const Key('ldInput_container')),
    );
    expect(chipRect.top, greaterThanOrEqualTo(inputRect.top));
    expect(chipRect.bottom, lessThanOrEqualTo(inputRect.bottom));
  });

  testWidgets('clicking a token edge then typing a space keeps the token', (
    tester,
  ) async {
    ldDisableAnimations = true;
    addTearDown(() => ldDisableAnimations = false);
    const token = '@lib/a.dart:19';
    final controller = LdReferenceEditingController(
      text: 'before $token after',
    );

    await tester.pumpWidget(
      _wrap(
        LdScaffold(
          body: LdComposeBar(
            controller: _compose(controller, onSend: (_) {}),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final chipRect = tester.getRect(find.byType(LdReferenceChip));
    await tester.tapAt(Offset(chipRect.left + 1, chipRect.center.dy));
    await tester.pump();

    final caret = controller.selection.baseOffset;
    final source = controller.text;
    controller.value = TextEditingValue(
      text: '${source.substring(0, caret)} ${source.substring(caret)}',
      selection: TextSelection.collapsed(offset: caret + 1),
    );
    await tester.pump();

    expect(controller.text, contains(token));
    expect(LdReference.parseAll(controller.text), hasLength(1));
  });

  testWidgets('LdComposeBar plus controller sends the raw token text', (
    tester,
  ) async {
    const token = '@lib/a.dart:19';
    final controller = LdReferenceEditingController(
      text: 'check $token please',
    );
    String? sent;

    await tester.pumpWidget(
      _wrap(
        LdScaffold(
          body: LdComposeBar(
            controller: _compose(controller, onSend: (value) => sent = value),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LdReferenceChip), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ld-compose-send')));
    await tester.pump();

    expect(sent, 'check $token please');
  });
}
