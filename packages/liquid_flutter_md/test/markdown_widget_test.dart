import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/markdown_widget.dart';
import 'package:liquid_flutter_md/src/markdown/markdown.dart' as md;

Widget _withTheme(Widget child) {
  ldDisableAnimations = true;
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      home: Scaffold(body: child),
    ),
  );
}

class _ReferenceStateProbe extends StatefulWidget {
  const _ReferenceStateProbe({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_ReferenceStateProbe> createState() => _ReferenceStateProbeState();
}

class _ReferenceStateProbeState extends State<_ReferenceStateProbe> {
  int _builds = 0;

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    _builds++;
    return Text('probe:$_builds');
  }
}

void main() {
  testWidgets('renders flat list as rich text', (tester) async {
    await tester.pumpWidget(
      _withTheme(const LdMarkdown(data: '- Item **one**\n- Item two')),
    );

    expect(find.textContaining('Item one'), findsOneWidget);
    expect(find.textContaining('Item two'), findsOneWidget);
  });

  testWidgets('renders nested list with indent', (tester) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(
          data: '* Something here\n  * Something nested\n* A third item',
        ),
      ),
    );

    final outer = tester.getTopLeft(find.textContaining('Something here'));
    final inner = tester.getTopLeft(find.textContaining('Something nested'));
    final third = tester.getTopLeft(find.textContaining('A third item'));

    expect(inner.dx, greaterThan(outer.dx));
    expect(third.dx, closeTo(outer.dx, 1));
    expect(inner.dy - outer.dy, greaterThan(0));
    expect(third.dy - inner.dy, greaterThan(0));
    expect(third.dy - inner.dy, closeTo(inner.dy - outer.dy, 4));
  });

  testWidgets('renders headings and paragraphs', (tester) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(
          data: '# Title\n\nA paragraph with [link](https://example.com).',
        ),
      ),
    );

    expect(find.textContaining('Title'), findsOneWidget);
    expect(find.textContaining('A paragraph with'), findsOneWidget);
    expect(find.textContaining('link'), findsOneWidget);
  });

  testWidgets('renders fenced code block without a language', (tester) async {
    await tester.pumpWidget(
      _withTheme(const LdMarkdown(data: '```\nplain code\n```\n')),
    );

    // A missing language must not crash the highlighter (it previously
    // passed a null language to highlight.parse, which threw).
    expect(find.byType(RichText), findsOneWidget);
  });

  testWidgets('renders fenced code block with an unknown language', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(data: '```definitelynotalanguage\nweird code\n```\n'),
      ),
    );

    expect(find.byType(RichText), findsOneWidget);
  });

  testWidgets('renders fenced code block with a known language', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withTheme(const LdMarkdown(data: '```dart\nvoid main() {}\n```\n')),
    );

    expect(find.byType(RichText), findsOneWidget);
  });

  testWidgets('renders footnote refs and definitions', (tester) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(
          data:
              'Here is a simple footnote,[^1] and a named one.[^bignote]\n'
              '\n'
              '[^1]: First footnote body.\n'
              '\n'
              '[^bignote]: Named footnote body.\n',
        ),
      ),
    );

    expect(find.textContaining('Here is a simple footnote'), findsOneWidget);
    expect(find.byType(LdContextMenu), findsNWidgets(2));
    expect(find.textContaining('First footnote body'), findsNothing);
    expect(find.textContaining('Named footnote body'), findsNothing);
    expect(find.text('section'), findsNothing);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('First footnote body'), findsOneWidget);
  });

  testWidgets('omits unused footnote definitions', (tester) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(
          data: 'Hello world.\n\n[^unused]: Should not appear.\n',
        ),
      ),
    );

    expect(find.textContaining('Hello world'), findsOneWidget);
    expect(find.textContaining('Should not appear'), findsNothing);
    expect(find.byType(LdContextMenu), findsNothing);
    expect(find.text('section'), findsNothing);
  });

  testWidgets('renders multi-paragraph footnote bodies', (tester) async {
    await tester.pumpWidget(
      _withTheme(
        const LdMarkdown(
          data:
              'See the long note.[^bignote]\n'
              '\n'
              '[^bignote]: First paragraph of the note.\n'
              '\n'
              '    Second paragraph stays in the footnote.\n'
              '\n'
              '    `{ my code }`\n',
        ),
      ),
    );

    expect(find.textContaining('See the long note'), findsOneWidget);
    expect(find.textContaining('First paragraph of the note'), findsNothing);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('First paragraph of the note'), findsOneWidget);
    expect(
      find.textContaining('Second paragraph stays in the footnote'),
      findsOneWidget,
    );
    expect(find.textContaining('{ my code }'), findsOneWidget);
    expect(find.text('section'), findsNothing);
  });

  testWidgets('does not forward footnote fragment hrefs to onLinkTap', (
    tester,
  ) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      _withTheme(
        LdMarkdown(
          data: 'A footnote.[^1]\n\n[^1]: The note.\n',
          onLinkTap: (url, title) => tapped.add(url),
        ),
      ),
    );

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The note'), findsOneWidget);
    expect(tapped, isEmpty);
  });

  group('inline references', () {
    testWidgets('referenceBuilder receives a file reference', (tester) async {
      final built = <Object>[];
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19-24 now',
            parseReferences: true,
            referenceBuilder: (context, reference) {
              built.add(reference);
              return const Text('file-chip');
            },
          ),
        ),
      );

      expect(built, [
        const LdFileReference(path: 'lib/a.dart', line: 19, endLine: 24),
      ]);
      expect(find.text('file-chip'), findsOneWidget);
    });

    testWidgets('referenceBuilder receives a text reference', (tester) async {
      final built = <Object>[];
      final token = const LdTextReference(
        messageId: 'msg 1',
        excerpt: '**quoted** text',
      ).toToken();
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'Quote: $token',
            parseReferences: true,
            referenceBuilder: (context, reference) {
              built.add(reference);
              return const Text('text-chip');
            },
          ),
        ),
      );

      expect(built, [
        const LdTextReference(messageId: 'msg 1', excerpt: '**quoted** text'),
      ]);
      expect(find.text('text-chip'), findsOneWidget);
    });

    testWidgets('onReferenceTap fires for both token kinds', (tester) async {
      final tapped = <Object>[];
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19 and [quote](#ld-ref:msg-2)',
            parseReferences: true,
            referenceBuilder: (context, reference) =>
                Text(reference is LdFileReference ? 'file-chip' : 'text-chip'),
            onReferenceTap: tapped.add,
          ),
        ),
      );

      await tester.tap(find.text('file-chip'));
      await tester.pump();
      await tester.tap(find.text('text-chip'));
      await tester.pump();

      expect(tapped, [
        const LdFileReference(path: 'lib/a.dart', line: 19),
        const LdTextReference(messageId: 'msg-2', excerpt: 'quote'),
      ]);
    });

    testWidgets('falls back to literal token text without a builder', (
      tester,
    ) async {
      await tester.pumpWidget(
        _withTheme(
          const LdMarkdown(
            data: 'See @lib/a.dart:19 and [quote](#ld-ref:msg-2)',
            parseReferences: true,
          ),
        ),
      );

      expect(find.textContaining('See @lib/a.dart:19'), findsOneWidget);
      expect(find.textContaining('[quote](#ld-ref:msg-2)'), findsOneWidget);
    });

    testWidgets('falls back to literal token text when builder returns null', (
      tester,
    ) async {
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19',
            parseReferences: true,
            referenceBuilder: (context, reference) => null,
          ),
        ),
      );

      expect(find.textContaining('See @lib/a.dart:19'), findsOneWidget);
    });

    testWidgets('parseReferences: false leaves tokens as text', (tester) async {
      final built = <Object>[];
      final tapped = <Object>[];
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19 and [quote](#ld-ref:msg-2)',
            parseReferences: false,
            referenceBuilder: (context, reference) {
              built.add(reference);
              return const Text('chip');
            },
            onReferenceTap: tapped.add,
          ),
        ),
      );

      expect(built, isEmpty);
      expect(tapped, isEmpty);
      expect(find.text('chip'), findsNothing);
      expect(find.textContaining('@lib/a.dart:19'), findsOneWidget);
      expect(find.textContaining('[quote](#ld-ref:msg-2)'), findsOneWidget);
    });

    testWidgets('toggling parseReferences re-parses the same data', (
      tester,
    ) async {
      var builds = 0;
      Widget build(bool parseReferences) {
        return _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19',
            parseReferences: parseReferences,
            referenceBuilder: (context, reference) {
              builds++;
              return const Text('chip');
            },
          ),
        );
      }

      await tester.pumpWidget(build(false));
      expect(builds, 0);
      expect(find.textContaining('@lib/a.dart:19'), findsOneWidget);

      await tester.pumpWidget(build(true));
      expect(builds, 1);
      expect(find.text('chip'), findsOneWidget);

      await tester.pumpWidget(build(false));
      expect(find.text('chip'), findsNothing);
      expect(find.textContaining('@lib/a.dart:19'), findsOneWidget);
    });

    testWidgets('rendered chip contributes U+FFFC to plain text', (
      tester,
    ) async {
      // WidgetSpan chips are copied as U+FFFC (object replacement character).
      // The compose field is the canonical copy path.
      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19',
            parseReferences: true,
            referenceBuilder: (context, reference) => const Text('chip'),
          ),
        ),
      );

      final plainTexts = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((richText) => richText.text.toPlainText())
          .toList();
      expect(plainTexts.any((text) => text.contains('\uFFFC')), isTrue);
      expect(
        plainTexts.any((text) => text.contains('@lib/a.dart:19')),
        isFalse,
      );
    });

    testWidgets(
      'renders chips in lists but leaves headings, tables and footnotes '
      'literal',
      (tester) async {
        final built = <LdReference>[];
        await tester.pumpWidget(
          _withTheme(
            LdMarkdown(
              data:
                  '# heading @lib/head.dart:1 [head quote](#ld-ref:msg-head)\n\n'
                  '- item @lib/list.dart:1 [list quote](#ld-ref:msg-list)\n\n'
                  '| file |\n| --- |\n'
                  '| @lib/table.dart:2 [table quote](#ld-ref:msg-table) |\n\n'
                  'Note.[^1]\n\n'
                  '[^1]: see @lib/footnote.dart:3 '
                  '[footnote quote](#ld-ref:msg-foot)\n',
              parseReferences: true,
              referenceBuilder: (context, reference) {
                built.add(reference);
                return Text(switch (reference) {
                  LdFileReference() => 'chip-file-${reference.path}',
                  LdTextReference() => 'chip-text-${reference.messageId}',
                });
              },
            ),
          ),
        );

        expect(find.text('chip-file-lib/list.dart'), findsOneWidget);
        expect(find.text('chip-text-msg-list'), findsOneWidget);
        expect(built, [
          const LdFileReference(path: 'lib/list.dart', line: 1),
          const LdTextReference(messageId: 'msg-list', excerpt: 'list quote'),
        ]);

        expect(find.text('chip-file-lib/head.dart'), findsNothing);
        expect(find.text('chip-text-msg-head'), findsNothing);
        expect(find.text('chip-file-lib/table.dart'), findsNothing);
        expect(find.text('chip-text-msg-table'), findsNothing);
        expect(find.textContaining('@lib/head.dart:1'), findsOneWidget);
        expect(
          find.textContaining('[head quote](#ld-ref:msg-head)'),
          findsOneWidget,
        );
        expect(find.textContaining('@lib/table.dart:2'), findsOneWidget);
        expect(
          find.textContaining('[table quote](#ld-ref:msg-table)'),
          findsOneWidget,
        );

        await tester.tap(find.text('1'));
        await tester.pumpAndSettle();
        expect(find.text('chip-file-lib/footnote.dart'), findsNothing);
        expect(find.text('chip-text-msg-foot'), findsNothing);
        expect(built, hasLength(2));
        expect(find.textContaining('@lib/footnote.dart:3'), findsOneWidget);
        expect(
          find.textContaining('[footnote quote](#ld-ref:msg-foot)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders text references with reserved message ids', (
      tester,
    ) async {
      const ids = [
        'msg 1',
        'msg(1)',
        'msg()',
        'a)b',
        'a(b',
        '100%',
        'path/to/message',
        'hello 😀',
      ];
      final references = [
        for (final id in ids)
          LdTextReference(messageId: id, excerpt: 'quoted text'),
      ];
      final data = references.map((r) => r.toToken()).join(' ');
      final built = <LdReference>[];

      await tester.pumpWidget(
        _withTheme(
          LdMarkdown(
            data: data,
            parseReferences: true,
            referenceBuilder: (context, reference) {
              built.add(reference);
              return Text('chip:${(reference as LdTextReference).messageId}');
            },
          ),
        ),
      );

      expect(built, references);
      for (final reference in references) {
        expect(
          find.text('chip:${reference.messageId}'),
          findsOneWidget,
          reason: 'messageId "${reference.messageId}"',
        );
      }
    });

    testWidgets('falls back to literal tokens for reserved message ids', (
      tester,
    ) async {
      const ids = ['msg 1', 'a)b', 'a(b', '100%', 'path/to/message', 'hi 😀'];
      final references = [
        for (final id in ids)
          LdTextReference(messageId: id, excerpt: 'quoted text'),
      ];
      final data = references.map((r) => r.toToken()).join(' ');

      await tester.pumpWidget(
        _withTheme(LdMarkdown(data: data, parseReferences: true)),
      );

      final plainTexts = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((richText) => richText.text.toPlainText())
          .join('\n');
      for (final reference in references) {
        expect(
          plainTexts,
          contains(reference.toToken()),
          reason: 'messageId "${reference.messageId}"',
        );
      }
    });

    testWidgets('exported buildTextSpan accepts reference options', (
      tester,
    ) async {
      final built = <Object>[];
      await tester.pumpWidget(
        _withTheme(
          Builder(
            builder: (context) {
              final document = md.Document(
                extensionSet: md.ExtensionSet.gitHubWebWithReferences,
                encodeHtml: false,
              );
              final paragraph = document.parse('@lib/a.dart:19').single;
              final span = buildTextSpan(
                context,
                paragraph,
                referenceBuilder: (context, reference) {
                  built.add(reference);
                  return const Text('direct-chip');
                },
              );
              return Text.rich(span as TextSpan);
            },
          ),
        ),
      );

      expect(find.text('direct-chip'), findsOneWidget);
      expect(built, [const LdFileReference(path: 'lib/a.dart', line: 19)]);
    });

    testWidgets('toggling onReferenceTap preserves the reference widget state', (
      tester,
    ) async {
      var probeInits = 0;
      Widget build({required bool tappable}) {
        return _withTheme(
          LdMarkdown(
            data: 'See @lib/a.dart:19',
            parseReferences: true,
            referenceBuilder: (context, reference) => _ReferenceStateProbe(
              onInit: () => probeInits++,
            ),
            onReferenceTap: tappable ? (_) {} : null,
          ),
        );
      }

      await tester.pumpWidget(build(tappable: false));
      expect(find.text('probe:1'), findsOneWidget);
      expect(probeInits, 1);

      await tester.pumpWidget(build(tappable: true));
      expect(find.text('probe:2'), findsOneWidget);
      expect(probeInits, 1);

      await tester.pumpWidget(build(tappable: false));
      expect(find.text('probe:3'), findsOneWidget);
      expect(probeInits, 1);
    });
  });
}
