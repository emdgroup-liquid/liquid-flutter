import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {double textScale = 1}) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      builder: (context, widget) {
        if (textScale == 1) return widget!;
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: widget!,
        );
      },
      home: Scaffold(body: child),
    ),
  );
}

final String _longPath =
    'lib/${'deeply-nested-directory/' * 7}event_source_file_with_a_long_name.tl';

Widget _widthBoundedChip(LdReference reference) {
  return Center(
    child: SizedBox(
      width: 320,
      height: 300,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: LdReferenceChip(reference: reference),
      ),
    ),
  );
}

void main() {
  testWidgets('file chip shows basename and line with path only in tooltip', (
    tester,
  ) async {
    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);

    await tester.pumpWidget(
      _wrap(const Center(child: LdReferenceChip(reference: reference))),
    );

    expect(find.text('event.tl (19)'), findsOneWidget);
    expect(find.textContaining('lib/src/event.tl'), findsNothing);

    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, 'lib/src/event.tl');
  });

  testWidgets('file chip renders a line range with an en dash', (tester) async {
    const reference = LdFileReference(
      path: 'lib/src/event.tl',
      line: 19,
      endLine: 24,
    );

    await tester.pumpWidget(
      _wrap(const Center(child: LdReferenceChip(reference: reference))),
    );

    expect(find.text('event.tl (19–24)'), findsOneWidget);
  });

  testWidgets('long file path at 320px width stays in bounds and ellipsizes', (
    tester,
  ) async {
    expect(_longPath.length, greaterThanOrEqualTo(200));
    final reference = LdFileReference(path: _longPath, line: 19);

    await tester.pumpWidget(_wrap(_widthBoundedChip(reference)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final chipSize = tester.getSize(find.byType(LdReferenceChip));
    expect(chipSize.width, lessThanOrEqualTo(224.01));

    final labelFinder = find.textContaining(
      'event_source_file_with_a_long_name.tl',
    );
    final text = tester.widget<Text>(labelFinder);
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);

    final paragraph = tester.renderObject<RenderParagraph>(labelFinder);
    expect(paragraph.didExceedMaxLines, isTrue);
  });

  testWidgets('long file path at 200% text scale fits without overflow', (
    tester,
  ) async {
    final reference = LdFileReference(path: _longPath, line: 19);

    await tester.pumpWidget(_wrap(_widthBoundedChip(reference), textScale: 2));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final chipSize = tester.getSize(find.byType(LdReferenceChip));
    expect(chipSize.width, lessThanOrEqualTo(224.01));

    final labelFinder = find.textContaining(
      'event_source_file_with_a_long_name.tl',
    );
    final paragraph = tester.renderObject<RenderParagraph>(labelFinder);
    expect(paragraph.didExceedMaxLines, isTrue);
  });

  testWidgets('onTap and onDismiss fire and dismiss target is at least 32dp', (
    tester,
  ) async {
    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);
    var taps = 0;
    var dismissals = 0;

    await tester.pumpWidget(
      _wrap(
        Center(
          child: LdReferenceChip(
            reference: reference,
            onTap: () => taps++,
            onDismiss: () => dismissals++,
          ),
        ),
      ),
    );

    await tester.tap(find.text('event.tl (19)'));
    await tester.pump();
    expect(taps, 1);
    expect(dismissals, 0);

    final dismiss = find.byKey(const ValueKey('ld-reference-chip-dismiss'));
    expect(dismiss, findsOneWidget);
    final dismissSize = tester.getSize(dismiss);
    expect(dismissSize.width, greaterThanOrEqualTo(32));
    expect(dismissSize.height, greaterThanOrEqualTo(32));

    await tester.tap(dismiss);
    await tester.pump();
    expect(dismissals, 1);
    expect(taps, 1);
  });

  testWidgets('dismiss chip stays compact while keeping a 32dp target', (
    tester,
  ) async {
    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);

    await tester.pumpWidget(
      _wrap(
        Center(
          child: LdReferenceChip(
            reference: reference,
            onTap: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );

    final chipSize = tester.getSize(find.byType(LdReferenceChip));
    expect(chipSize.height, lessThanOrEqualTo(32.01));
    final dismissSize = tester.getSize(
      find.byKey(const ValueKey('ld-reference-chip-dismiss')),
    );
    expect(dismissSize, const Size(32, 32));
  });

  testWidgets('dismiss affordance shows a click cursor', (tester) async {
    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);

    await tester.pumpWidget(
      _wrap(
        Center(
          child: LdReferenceChip(reference: reference, onDismiss: () {}),
        ),
      ),
    );

    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('ld-reference-chip-dismiss')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is MouseRegion &&
              widget.cursor == SystemMouseCursors.click,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('semantics exposes full token, button flag and tappable hint', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);
    const token = '@lib/src/event.tl:19';

    await tester.pumpWidget(
      _wrap(
        Center(
          child: LdReferenceChip(
            reference: reference,
            onTap: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel(token), findsOneWidget);
    final chipSemantics = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .where((widget) => (widget.properties.label ?? '').contains(token))
        .toList();
    expect(chipSemantics, isNotEmpty);
    expect(chipSemantics.first.properties.button, isTrue);
    expect(chipSemantics.first.properties.hintOverrides?.onTapHint, isNotNull);

    expect(find.bySemanticsLabel('Dismiss reference'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('text chip shows quote icon and excerpt without line numbers', (
    tester,
  ) async {
    const reference = LdTextReference(
      messageId: 'msg-1',
      excerpt: 'const answer = 42;',
    );

    await tester.pumpWidget(
      _wrap(const Center(child: LdReferenceChip(reference: reference))),
    );

    expect(find.byIcon(LucideIcons.quote), findsOneWidget);
    expect(find.text('const answer = 42;'), findsOneWidget);
    expect(find.byType(Tooltip), findsNothing);
    expect(find.textContaining('(19)'), findsNothing);
  });

  testWidgets('text chip truncates a long excerpt within bounds', (
    tester,
  ) async {
    final reference = LdTextReference(
      messageId: 'msg-1',
      excerpt: List.filled(40, 'lorem ipsum dolor sit amet').join(' '),
    );

    await tester.pumpWidget(_wrap(_widthBoundedChip(reference)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(LucideIcons.quote), findsOneWidget);
    final chipSize = tester.getSize(find.byType(LdReferenceChip));
    expect(chipSize.width, lessThanOrEqualTo(224.01));
    final labelFinder = find.textContaining('lorem ipsum dolor sit amet');
    final paragraph = tester.renderObject<RenderParagraph>(labelFinder);
    expect(paragraph.didExceedMaxLines, isTrue);
  });

  testWidgets('toggling onTap and reference kind updates wrappers safely', (
    tester,
  ) async {
    var taps = 0;
    Widget build({required LdReference reference, VoidCallback? onTap}) {
      return _wrap(
        Center(
          child: LdReferenceChip(
            key: const ValueKey('chip'),
            reference: reference,
            onTap: onTap,
          ),
        ),
      );
    }

    const file = LdFileReference(path: 'lib/src/event.tl', line: 19);
    const text = LdTextReference(messageId: 'msg-1', excerpt: 'quoted');

    await tester.pumpWidget(build(reference: file, onTap: () => taps++));
    expect(find.byType(Tooltip), findsOneWidget);
    await tester.tap(find.text('event.tl (19)'));
    await tester.pump();
    expect(taps, 1);

    await tester.pumpWidget(build(reference: file));
    expect(find.byType(Tooltip), findsOneWidget);
    await tester.tap(find.text('event.tl (19)'));
    await tester.pump();
    expect(taps, 1);

    await tester.pumpWidget(build(reference: text, onTap: () => taps++));
    expect(find.byType(Tooltip), findsNothing);
    await tester.tap(find.text('quoted'));
    await tester.pump();
    expect(taps, 2);

    await tester.pumpWidget(build(reference: text));
    expect(find.byType(Tooltip), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL layout keeps the file path readable with LTR direction', (
    tester,
  ) async {
    const reference = LdFileReference(path: 'lib/src/event.tl', line: 19);

    await tester.pumpWidget(
      _wrap(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: LdReferenceChip(reference: reference)),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final labelFinder = find.text('event.tl (19)');
    expect(labelFinder, findsOneWidget);
    expect(Directionality.of(tester.element(labelFinder)), TextDirection.ltr);
  });
}
