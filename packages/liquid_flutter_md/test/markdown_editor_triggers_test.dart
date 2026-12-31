import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _withTheme(
  Widget child, {
  LdPlatform? platform,
  LdPalette? palette,
  Locale? locale,
}) {
  ldDisableAnimations = true;
  final theme = LdTheme();
  if (platform != null) theme.platform = platform;
  if (palette != null) theme.setPalette(palette);
  return LdThemeProvider(
    theme: theme,
    lightPalette: palette,
    darkPalette: palette,
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

final _distinctTriggerPalette = LdPalette(
  isDark: false,
  primary: shadSky,
  secondary: shadGreen,
  success: shadGreen,
  warning: shadAmber,
  error: shadRed,
);

LdTypeaheadTrigger _mentionTrigger({
  LdTypeaheadTriggerFormatter? formatter,
  List<LdTypeaheadSuggestionGroup>? groups,
  LdTypeaheadAsyncSuggestionGroupSource? asyncGroups,
}) {
  return LdTypeaheadTrigger(
    characters: const ['@'],
    constraint: LdTypeaheadTriggerConstraint.wordStart,
    suggestionGroups:
        groups ??
        const [
          LdTypeaheadSuggestionGroup(
            title: 'People',
            hint: 'Tagging teammates...',
            suggestions: [
              LdTypeaheadSuggestion(
                title: 'Alice',
                subtitle: 'Admin',
                leading: Icon(LucideIcons.user),
                trailing: LdBadgeWidget(child: Text('Owner')),
                value: 'alice',
                filterText: 'alice',
              ),
              LdTypeaheadSuggestion(
                title: 'Bob',
                subtitle: 'Member',
                value: 'bob',
                filterText: 'bob',
              ),
            ],
          ),
          LdTypeaheadSuggestionGroup(
            title: 'Teams',
            hint: 'Notify a team',
            suggestions: [
              LdTypeaheadSuggestion(
                title: 'Design',
                subtitle: 'Design systems team',
                leading: Icon(LucideIcons.users),
                value: 'design',
                filterText: 'design',
              ),
            ],
          ),
        ],
    asyncSuggestionGroups: asyncGroups,
    formatter: formatter,
  );
}

String _flattenSpan(InlineSpan span) {
  if (span is TextSpan) {
    final buf = StringBuffer();
    if (span.text != null) buf.write(span.text);
    if (span.children != null) {
      for (final child in span.children!) {
        buf.write(_flattenSpan(child));
      }
    }
    return buf.toString();
  }
  if (span is WidgetSpan) {
    return '\uFFFC';
  }
  return '';
}

int _widgetSpanCount(InlineSpan span) {
  if (span is WidgetSpan) return 1;
  if (span is TextSpan) {
    var count = 0;
    for (final child in span.children ?? const <InlineSpan>[]) {
      count += _widgetSpanCount(child);
    }
    return count;
  }
  return 0;
}

bool _hasTextSpanWith(
  InlineSpan span,
  String text,
  bool Function(TextStyle? style) test,
) {
  if (span is TextSpan) {
    if (span.text == text && test(span.style)) return true;
    for (final child in span.children ?? const <InlineSpan>[]) {
      if (_hasTextSpanWith(child, text, test)) return true;
    }
  }
  return false;
}

void main() {
  group('LdMarkdownEditingController — trigger tokens', () {
    testWidgets(
      'renders a trigger mention as a styled span while keeping canonical source and flat-text invariant',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: 'Hello @sam and **bold**',
          triggers: [_mentionTrigger()],
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, 'Hello @sam and **bold**');
        expect(_flattenSpan(span), controller.text);
        expect(
          controller.query.tokens[1].kind,
          LdQueryTokenKind.triggerMention,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@sam',
            (style) => style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'opt-in chipBuilder replaces a trigger mention with an inline chip preserving flat-text length',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: 'Hi @sam there',
          triggers: [_mentionTrigger()],
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              key: ValueKey('chip-${token.raw}'),
              child: Text(token.raw),
            ),
          ),
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        await tester.pumpWidget(
          _withTheme(
            Builder(
              builder: (context) {
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, 'Hi @sam there');
        expect(_flattenSpan(span).length, controller.text.length);
        expect(_widgetSpanCount(span), 1);
        expect(_flattenSpan(span), contains('\uFFFC'));
      },
    );

    testWidgets(
      'renders a # trigger token with trigger styling instead of hashtag styling and preserves canonical source',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: 'Tag #flutter today',
          triggers: [
            const LdTypeaheadTrigger(
              characters: ['#'],
              constraint: LdTypeaheadTriggerConstraint.wordStart,
              suggestionGroups: [
                LdTypeaheadSuggestionGroup(
                  title: 'Tags',
                  suggestions: [
                    LdTypeaheadSuggestion(title: 'Flutter', value: 'flutter'),
                  ],
                ),
              ],
            ),
          ],
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, 'Tag #flutter today');
        expect(_flattenSpan(span), controller.text);
        expect(
          controller.query.tokens[1].kind,
          LdQueryTokenKind.triggerMention,
        );
        expect(controller.query.tokens[1].raw, '#flutter');
        expect(
          _hasTextSpanWith(
            span,
            '#flutter',
            (style) => style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '#flutter',
            (style) => style?.color == theme.primaryColor,
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      'opt-in chipBuilder replaces a # trigger token with an inline chip preserving canonical source and flat-text length',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: 'Tag #flutter today',
          triggers: [
            const LdTypeaheadTrigger(
              characters: ['#'],
              constraint: LdTypeaheadTriggerConstraint.wordStart,
              suggestionGroups: [
                LdTypeaheadSuggestionGroup(
                  title: 'Tags',
                  suggestions: [
                    LdTypeaheadSuggestion(title: 'Flutter', value: 'flutter'),
                  ],
                ),
              ],
            ),
          ],
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              key: ValueKey('tag-chip-${token.raw}'),
              child: Text(token.raw),
            ),
          ),
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        await tester.pumpWidget(
          _withTheme(
            Builder(
              builder: (context) {
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, 'Tag #flutter today');
        expect(_flattenSpan(span).length, controller.text.length);
        expect(_widgetSpanCount(span), 1);
        expect(_flattenSpan(span), contains('\uFFFC'));
        expect(
          controller.query.tokens[1].kind,
          LdQueryTokenKind.triggerMention,
        );
      },
    );

    testWidgets(
      'hashtags keep their default inline hashtag styling when no # trigger is configured',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: 'Tag #flutter today',
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(_flattenSpan(span), 'Tag #flutter today');
        expect(
          _hasTextSpanWith(
            span,
            '#flutter',
            (style) => style?.color == theme.primaryColor,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '#flutter',
            (style) => style?.color == theme.secondaryColor,
          ),
          isFalse,
        );
        expect(_widgetSpanCount(span), 0);
      },
    );

    testWidgets(
      'without triggers or with word-start violation, mentions render as plain text',
      (tester) async {
        final plain = LdMarkdownEditingController(text: 'Hello @sam');
        addTearDown(plain.dispose);
        final trigger = _mentionTrigger();
        final nonWordStart = LdMarkdownEditingController(
          text: 'email@sam',
          triggers: [trigger],
        );
        addTearDown(nonWordStart.dispose);

        late TextSpan plainSpan;
        late TextSpan nonWordStartSpan;
        await tester.pumpWidget(
          _withTheme(
            Builder(
              builder: (context) {
                plainSpan = plain.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                nonWordStartSpan = nonWordStart.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(plain.query.tokens[1].kind, LdQueryTokenKind.freeText);
        expect(_widgetSpanCount(plainSpan), 0);
        expect(
          nonWordStart.query.tokens.single.kind,
          LdQueryTokenKind.freeText,
        );
        expect(_flattenSpan(nonWordStartSpan), 'email@sam');
      },
    );

    testWidgets(
      'preserves bold, italic, and strikethrough Markdown formatting around trigger mentions',
      (tester) async {
        const source = '**@sam** *@bob* _@design_ ~~@team~~';
        final controller = LdMarkdownEditingController(
          text: source,
          triggers: [_mentionTrigger()],
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, source);
        expect(_flattenSpan(span), source);
        expect(
          _hasTextSpanWith(
            span,
            '@sam',
            (style) =>
                style?.fontWeight == FontWeight.bold &&
                style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@bob',
            (style) =>
                style?.fontStyle == FontStyle.italic &&
                style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@design',
            (style) =>
                style?.fontStyle == FontStyle.italic &&
                style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@team',
            (style) =>
                style?.decoration == TextDecoration.lineThrough &&
                style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'does not turn trigger-like text inside inline code, links, or fenced code into trigger tokens',
      (tester) async {
        const source = '`@sam` [@sam](https://x)\n```\n@sam\n```';
        final controller = LdMarkdownEditingController(
          text: source,
          triggers: [_mentionTrigger()],
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(key: ValueKey('unexpected-chip-${token.raw}')),
          ),
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, source);
        expect(_flattenSpan(span), source);
        expect(_widgetSpanCount(span), 0);
        expect(
          _hasTextSpanWith(
            span,
            '@sam',
            (style) => style?.fontFamily?.contains('monospace') ?? false,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@sam',
            (style) =>
                style?.color == theme.primaryColor &&
                style?.decoration == TextDecoration.underline,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@sam',
            (style) => style?.color == theme.secondaryColor,
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      'word-start constraint applies after a closing underscore emphasis delimiter',
      (tester) async {
        final trigger = _mentionTrigger();
        final closing = LdMarkdownEditingController(
          text: '_foo_@bar',
          triggers: [trigger],
        );
        addTearDown(closing.dispose);
        final opening = LdMarkdownEditingController(
          text: '_@design_',
          triggers: [trigger],
        );
        addTearDown(opening.dispose);

        late TextSpan closingSpan;
        late TextSpan openingSpan;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                closingSpan = closing.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                openingSpan = opening.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(
          closing.query.tokens.where((token) => token.isTriggerMention),
          isEmpty,
        );
        expect(_flattenSpan(closingSpan), '_foo_@bar');
        final mentions = opening.query.tokens
            .where((token) => token.isTriggerMention)
            .map((token) => token.raw)
            .toList();
        expect(mentions, ['@design']);
        expect(_flattenSpan(openingSpan), '_@design_');
      },
    );

    testWidgets(
      'query tokenizes trigger mentions Markdown-aware and excludes code, links, images, fences, and tables',
      (tester) async {
        final controller = LdMarkdownEditingController(
          text: '',
          triggers: [_mentionTrigger()],
        );
        addTearDown(controller.dispose);

        for (final source in const [
          '`@sam`',
          '[@sam](https://x)',
          '![@sam](https://x/a.png)',
          '```\n@sam\n```',
          '    @sam',
          '| @sam |\n| --- |',
        ]) {
          controller.text = source;
          expect(
            controller.query.tokens.where((token) => token.isTriggerMention),
            isEmpty,
            reason: source,
          );
          expect(controller.query.text, source);
        }

        const source = 'Hi @sam and **@ali**';
        controller.text = source;
        final query = controller.query;
        final mentions =
            query.tokens.where((token) => token.isTriggerMention).toList();
        expect(mentions.map((token) => token.raw).toList(), ['@sam', '@ali']);
        expect(mentions[1].start, source.indexOf('@ali'));
        expect(mentions[1].end, source.indexOf('@ali') + '@ali'.length);
        expect(query.serialize(), source);
      },
    );

    testWidgets(
      'preserves Markdown formatting around a # trigger in bold, code, and link constructs',
      (tester) async {
        const tagTrigger = LdTypeaheadTrigger(
          characters: ['#'],
          constraint: LdTypeaheadTriggerConstraint.wordStart,
          suggestionGroups: [
            LdTypeaheadSuggestionGroup(
              title: 'Tags',
              suggestions: [
                LdTypeaheadSuggestion(title: 'Flutter', value: 'flutter'),
              ],
            ),
          ],
        );
        const source = '`#tag` [#tag](https://x)\n**#tag**';
        final controller = LdMarkdownEditingController(
          text: source,
          triggers: const [tagTrigger],
        );
        addTearDown(controller.dispose);

        late TextSpan span;
        late LdTheme theme;
        await tester.pumpWidget(
          _withTheme(
            palette: _distinctTriggerPalette,
            Builder(
              builder: (context) {
                theme = LdTheme.of(context);
                span = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(controller.text, source);
        expect(_flattenSpan(span), source);
        expect(
          _hasTextSpanWith(
            span,
            '#tag',
            (style) => style?.fontFamily?.contains('monospace') ?? false,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '#tag',
            (style) =>
                style?.color == theme.primaryColor &&
                style?.decoration == TextDecoration.underline,
          ),
          isTrue,
        );
        expect(
          _hasTextSpanWith(
            span,
            '#tag',
            (style) =>
                style?.fontWeight == FontWeight.bold &&
                style?.color == theme.secondaryColor,
          ),
          isTrue,
        );
      },
    );
  });

  group('LdMarkdownEditor — inline triggers', () {
    Future<
      ({
        LdMarkdownEditingController controller,
        FocusNode focusNode,
        List<String> changes,
      })
    >
    pumpEditor(
      WidgetTester tester, {
      String text = '',
      List<LdTypeaheadTrigger>? triggers,
      LdTypeaheadTriggerFormatter? formatter,
      List<LdTypeaheadSuggestionGroup>? groups,
      LdTypeaheadAsyncSuggestionGroupSource? asyncGroups,
      LdQueryChipBuilder? chipBuilder,
      bool disabled = false,
      Locale? locale,
      String? loadingLabel,
      String? retryLabel,
      String? errorMessage,
      ValueChanged<String>? onSubmitted,
    }) async {
      final resolvedTriggers =
          triggers ??
          [
            _mentionTrigger(
              formatter: formatter,
              groups: groups,
              asyncGroups: asyncGroups,
            ),
          ];
      final controller = LdMarkdownEditingController(
        text: text,
        triggers: resolvedTriggers,
        chipBuilder: chipBuilder,
      );
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        _withTheme(
          LdMarkdownEditor(
            controller: controller,
            focusNode: focusNode,
            triggers: resolvedTriggers,
            onChanged: changes.add,
            onSubmitted: onSubmitted,
            disabled: disabled,
            loadingLabel: loadingLabel,
            retryLabel: retryLabel,
            errorMessage: errorMessage,
          ),
          locale: locale,
        ),
      );
      await tester.pump();
      if (!disabled) {
        focusNode.requestFocus();
        await tester.pump();
      }
      return (controller: controller, focusNode: focusNode, changes: changes);
    }

    RenderEditable? findRenderEditable(WidgetTester tester) {
      final root = tester.renderObject(find.byType(EditableText));
      RenderEditable? found;
      void visit(RenderObject node) {
        if (found != null) return;
        if (node is RenderEditable) {
          found = node;
          return;
        }
        node.visitChildren(visit);
      }

      visit(root);
      return found;
    }

    testWidgets(
      'typing @ opens a caret-anchored menu with grouped rich rows; accepting inserts the mention plus trailing space and closes',
      (tester) async {
        final fixture = await pumpEditor(tester, text: 'Hello @');
        final controller = fixture.controller;

        await tester.enterText(find.byType(TextField), 'Hello @');
        await tester.pumpAndSettle();

        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('People'), findsOneWidget);
        expect(find.text('Tagging teammates...'), findsOneWidget);
        expect(find.text('Teams'), findsOneWidget);
        expect(find.text('Notify a team'), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('Owner'), findsOneWidget);
        expect(find.byIcon(LucideIcons.user), findsOneWidget);
        expect(find.text('Design'), findsOneWidget);
        expect(find.text('Design systems team'), findsOneWidget);
        expect(find.byIcon(LucideIcons.users), findsOneWidget);

        final editable = findRenderEditable(tester);
        expect(editable, isNotNull);
        final caretOffset = controller.selection.extentOffset;
        final localCaret = editable!.getLocalRectForCaret(
          TextPosition(offset: caretOffset),
        );
        final globalCaretTopLeft = editable.localToGlobal(localCaret.topLeft);
        final caretRect = globalCaretTopLeft & localCaret.size;
        final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
        expect(menuRect.left, closeTo(caretRect.left, 1.5));
        expect(menuRect.top, closeTo(caretRect.bottom + 4, 1.5));

        await tester.enterText(find.byType(TextField), 'Hello @ali');
        await tester.pumpAndSettle();
        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('Design'), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(controller.text, 'Hello @alice ');
        expect(controller.selection.isCollapsed, isTrue);
        expect(controller.selection.extentOffset, controller.text.length);
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(fixture.changes.last, 'Hello @alice ');
        expect(
          controller.query.tokens.last.kind,
          LdQueryTokenKind.triggerMention,
        );
        expect(controller.query.tokens.last.raw, '@alice');

        // Canonical markdown source continues to edit normally after accepting.
        await tester.enterText(find.byType(TextField), 'Hello @alice **bold**');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(controller.text, 'Hello @alice **bold**');
        expect(fixture.changes.last, 'Hello @alice **bold**');
      },
    );

    testWidgets(
      'accepting a rich Suggestion by tap inserts formatted mention and preserves canonical markdown with chips',
      (tester) async {
        final fixture = await pumpEditor(
          tester,
          text: '# Notes\n\nPing @',
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              key: ValueKey('markdown-chip-${token.raw}'),
              child: Text(token.raw),
            ),
          ),
        );

        await tester.enterText(
          find.byType(TextField),
          '# Notes\n\nPing @design',
        );
        await tester.pumpAndSettle();
        expect(find.text('Design'), findsOneWidget);
        expect(find.text('Alice'), findsNothing);

        await tester.tap(find.text('Design'));
        await tester.pumpAndSettle();

        expect(fixture.controller.text, '# Notes\n\nPing @design ');
        expect(fixture.controller.query.tokens.last.isTriggerMention, isTrue);
        expect(
          find.byKey(const ValueKey('markdown-chip-@design')),
          findsOneWidget,
        );
        expect(find.byType(LdTypeaheadMenu), findsNothing);
      },
    );

    testWidgets(
      '# trigger completes into a chip while preserving canonical Markdown source',
      (tester) async {
        const tagTrigger = LdTypeaheadTrigger(
          characters: ['#'],
          constraint: LdTypeaheadTriggerConstraint.wordStart,
          suggestionGroups: [
            LdTypeaheadSuggestionGroup(
              title: 'Tags',
              suggestions: [
                LdTypeaheadSuggestion(title: 'Flutter', value: 'flutter'),
              ],
            ),
          ],
        );
        final fixture = await pumpEditor(
          tester,
          text: '',
          triggers: const [tagTrigger],
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Text(token.raw, key: ValueKey('hash-chip-${token.raw}')),
          ),
        );

        await tester.enterText(find.byType(TextField), 'Tag #flu');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Flutter'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(fixture.controller.text, 'Tag #flutter ');
        expect(fixture.changes.last, 'Tag #flutter ');
        expect(
          fixture.controller.query.tokens.last.kind,
          LdQueryTokenKind.triggerMention,
        );
        expect(
          find.byKey(const ValueKey('hash-chip-#flutter')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'deleting the trigger closes the menu and Backspace edits one character at a time',
      (tester) async {
        final fixture = await pumpEditor(tester, text: '@al');
        final controller = fixture.controller;

        await tester.enterText(find.byType(TextField), '@al');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();
        expect(controller.text, '@a');
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();
        expect(controller.text, '@');
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();
        expect(controller.text, '');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
      },
    );

    testWidgets(
      'arrow/Tab navigation highlights rows, Enter accepts, and Esc closes',
      (tester) async {
        final suggestions = [
          for (var i = 0; i < 10; i++)
            LdTypeaheadSuggestion(
              title: 'Row $i',
              subtitle: 'Subtitle $i',
              value: 'row$i',
              filterText: 'row$i',
            ),
        ];
        final fixture = await pumpEditor(
          tester,
          text: '@row',
          formatter: (suggestion) => '@${suggestion.value}',
          groups: [
            LdTypeaheadSuggestionGroup(title: 'Rows', suggestions: suggestions),
          ],
        );

        await tester.enterText(find.byType(TextField), '@row');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '@row2 ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);

        await tester.enterText(find.byType(TextField), '@row');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(fixture.controller.text, '@row');
      },
    );

    testWidgets(
      'soft-keyboard submit while the menu is open accepts the highlighted Suggestion instead of submitting',
      (tester) async {
        final submissions = <String>[];
        final fixture = await pumpEditor(
          tester,
          text: 'Hello @ali',
          formatter: (suggestion) => '@${suggestion.value}',
          onSubmitted: submissions.add,
        );

        await tester.enterText(find.byType(TextField), 'Hello @ali');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(fixture.controller.text, 'Hello @alice ');
        expect(
          fixture.controller.query.tokens.last.kind,
          LdQueryTokenKind.triggerMention,
        );
        expect(fixture.controller.query.tokens.last.raw, '@alice');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(submissions, isEmpty);
      },
    );

    testWidgets(
      'soft-keyboard submit while the menu is closed submits to the host',
      (tester) async {
        final submissions = <String>[];
        await pumpEditor(
          tester,
          text: 'Hello @alice ',
          formatter: (suggestion) => '@${suggestion.value}',
          onSubmitted: submissions.add,
        );

        await tester.enterText(find.byType(TextField), 'Hello @alice ');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsNothing);

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(submissions, ['Hello @alice ']);
      },
    );

    testWidgets(
      'soft-keyboard submit is consumed while async menu shows loading',
      (tester) async {
        final calls = <String>[];
        final loadingCompleter = Completer<List<LdTypeaheadSuggestionGroup>>();
        final submissions = <String>[];
        await pumpEditor(
          tester,
          text: '@sam',
          formatter: (suggestion) => '@${suggestion.value}',
          asyncGroups: (fragment) {
            calls.add(fragment);
            return loadingCompleter.future;
          },
          onSubmitted: submissions.add,
        );

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump(const Duration(milliseconds: 200));
        expect(calls, ['sam']);
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.byType(LdLoader), findsOneWidget);

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(submissions, isEmpty);

        loadingCompleter.complete(const []);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'soft-keyboard submit retries while async menu shows an error',
      (tester) async {
        final calls = <String>[];
        final submissions = <String>[];
        await pumpEditor(
          tester,
          text: '@sam',
          formatter: (suggestion) => '@${suggestion.value}',
          asyncGroups: (fragment) {
            calls.add(fragment);
            return Future<List<LdTypeaheadSuggestionGroup>>.error(
              StateError('offline'),
            );
          },
          onSubmitted: submissions.add,
        );

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, ['sam']);
        expect(find.text('Could not load suggestions'), findsOneWidget);

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(submissions, isEmpty);
        expect(calls, ['sam', 'sam']);
      },
    );

    testWidgets(
      'exposes accessibility semantics for groups and suggestions in the markdown editor',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final fixture = await pumpEditor(
          tester,
          text: '@',
          formatter: (suggestion) => '@${suggestion.value}',
        );

        await tester.enterText(find.byType(TextField), '@');
        await tester.pumpAndSettle();

        final menuSemantics = tester.getSemantics(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == 'Suggestions',
          ),
        );
        expect(menuSemantics.label, 'Suggestions');
        expect(menuSemantics.hint, contains('Enter to accept'));
        expect(
          menuSemantics.getSemanticsData().hasAction(SemanticsAction.dismiss),
          isTrue,
        );

        final groupSemantics = tester.getSemantics(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'People' &&
                widget.properties.hint == 'Tagging teammates...',
          ),
        );
        expect(
          groupSemantics.getSemanticsData().flagsCollection.isHeader,
          isTrue,
        );

        final aliceSemantics = tester.getSemantics(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'Alice, Admin',
          ),
        );
        expect(
          aliceSemantics.getSemanticsData().flagsCollection.isButton,
          isTrue,
        );
        expect(
          aliceSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '@alice ');
        semantics.dispose();
      },
    );

    testWidgets(
      'pasted canonical markdown round-trips unchanged with mentions rendered as chips',
      (tester) async {
        final fixture = await pumpEditor(
          tester,
          text: '',
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Text(token.raw, key: ValueKey('pasted-chip-${token.raw}')),
          ),
        );
        const source = '# Title\n\nHi @alice and @design\n\n- item';

        await tester.enterText(find.byType(TextField), source);
        await tester.pumpAndSettle();

        expect(fixture.controller.text, source);
        expect(fixture.changes.last, source);
        expect(
          find.byKey(const ValueKey('pasted-chip-@alice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('pasted-chip-@design')),
          findsOneWidget,
        );
        expect(find.byType(LdTypeaheadMenu), findsNothing);
      },
    );

    testWidgets(
      'copy and paste round-trip keeps the canonical Markdown source and chips intact',
      (tester) async {
        var clipboardText = '';
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final arguments = call.arguments as Map<Object?, Object?>;
              clipboardText = arguments['text'] as String;
              return null;
            }
            if (call.method == 'Clipboard.getData') {
              return <String, Object?>{'text': clipboardText};
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        final fixture = await pumpEditor(
          tester,
          text: '',
          chipBuilder: (context, token) => WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Text(
              token.raw,
              key: ValueKey('roundtrip-chip-${token.raw}'),
            ),
          ),
        );
        const source = '# Title\n\nHi @alice and @design\n\n- item';
        await tester.enterText(find.byType(TextField), source);
        await tester.pumpAndSettle();

        fixture.controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: source.length,
        );
        await tester.pump();
        final editableState = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editableState.copySelection(SelectionChangedCause.toolbar);
        await tester.pumpAndSettle();
        expect(clipboardText, source);

        await tester.enterText(find.byType(TextField), '');
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '');

        await editableState.pasteText(SelectionChangedCause.toolbar);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, source);
        expect(
          find.byKey(const ValueKey('roundtrip-chip-@alice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('roundtrip-chip-@design')),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField), '$source edited');
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '$source edited');
        expect(
          fixture.controller.query.tokens.last.kind,
          LdQueryTokenKind.freeText,
        );
      },
    );

    testWidgets(
      'inline trigger completion is opt-in and stays off by default',
      (tester) async {
        final fixture = await pumpEditor(tester, text: '', triggers: const []);

        await tester.enterText(find.byType(TextField), 'Hello @');
        await tester.pumpAndSettle();

        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(fixture.controller.text, 'Hello @');
        expect(fixture.controller.triggers, isEmpty);
      },
    );

    testWidgets(
      'an external controller configured with triggers enables completion without editor trigger params',
      (tester) async {
        final trigger = _mentionTrigger(formatter: (s) => '@${s.value}');
        final controller = LdMarkdownEditingController(triggers: [trigger]);
        addTearDown(controller.dispose);
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(controller: controller, focusNode: focusNode),
          ),
        );
        await tester.pump();
        focusNode.requestFocus();
        await tester.pump();

        await tester.enterText(find.byType(TextField), '@ali');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(controller.text, '@alice ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
      },
    );

    testWidgets(
      'async trigger source debounces, shows loading, and recovers from errors with retry',
      (tester) async {
        final calls = <String>[];
        var attempts = 0;
        final fixture = await pumpEditor(
          tester,
          text: '@sa',
          formatter: (suggestion) => '@${suggestion.value}',
          asyncGroups: (fragment) async {
            calls.add(fragment);
            attempts++;
            if (fragment == 'sam') {
              if (attempts == 2) throw StateError('offline');
              return const [
                LdTypeaheadSuggestionGroup(
                  title: 'People',
                  hint: 'From the server',
                  suggestions: [
                    LdTypeaheadSuggestion(
                      title: 'Samantha Reed',
                      subtitle: 'Design',
                      value: 'samantha',
                    ),
                  ],
                ),
              ];
            }
            return const [
              LdTypeaheadSuggestionGroup(
                title: 'People',
                hint: 'From the server',
                suggestions: [
                  LdTypeaheadSuggestion(
                    title: 'Sam Lee',
                    subtitle: 'Product',
                    value: 'sam',
                  ),
                ],
              ),
            ];
          },
        );

        await tester.enterText(find.byType(TextField), '@sa');
        await tester.pump();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.byType(LdLoader), findsOneWidget);
        expect(calls, isEmpty);

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, ['sa']);
        expect(find.byType(LdLoader), findsNothing);
        expect(find.text('From the server'), findsOneWidget);
        expect(find.text('Sam Lee'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, ['sa', 'sam']);
        expect(find.text('Could not load suggestions'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Sam Lee'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(calls, ['sa', 'sam', 'sam']);
        expect(find.text('Could not load suggestions'), findsNothing);
        expect(find.text('Samantha Reed'), findsOneWidget);
        expect(find.text('Sam Lee'), findsNothing);
        expect(fixture.controller.text, '@sam');
      },
    );

    testWidgets(
      'completes a trigger mention inside bold and italic Markdown while preserving delimiters',
      (tester) async {
        final fixture = await pumpEditor(
          tester,
          text: '',
          formatter: (suggestion) => '@${suggestion.value}',
        );

        await tester.enterText(find.byType(TextField), '**@ali**');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);

        fixture.controller.selection = const TextSelection.collapsed(offset: 6);
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '**@alice** ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        final editorContext = tester.element(find.byType(LdMarkdownEditor));
        final editorTheme = LdTheme.of(editorContext);
        var span = fixture.controller.buildTextSpan(
          context: editorContext,
          style: const TextStyle(),
          withComposing: false,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@alice',
            (style) =>
                style?.fontWeight == FontWeight.bold &&
                style?.color == editorTheme.secondaryColor,
          ),
          isTrue,
        );

        await tester.enterText(find.byType(TextField), '*@bo*');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Bob'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '*@bob* ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        span = fixture.controller.buildTextSpan(
          context: editorContext,
          style: const TextStyle(),
          withComposing: false,
        );
        expect(
          _hasTextSpanWith(
            span,
            '@bob',
            (style) =>
                style?.fontStyle == FontStyle.italic &&
                style?.color == editorTheme.secondaryColor,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'completes handles with multiple intraword underscores without closing the menu',
      (tester) async {
        final trigger = _mentionTrigger(
          groups: const [
            LdTypeaheadSuggestionGroup(
              title: 'People',
              suggestions: [
                LdTypeaheadSuggestion(
                  title: 'Sam Lee X',
                  value: 'sam_lee_x',
                  filterText: 'sam_lee_x',
                ),
              ],
            ),
          ],
          formatter: (suggestion) => '@${suggestion.value}',
        );
        final fixture = await pumpEditor(
          tester,
          text: '',
          triggers: [trigger],
        );

        await tester.enterText(find.byType(TextField), '@sam_lee_x');
        await tester.pumpAndSettle();
        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(find.text('Sam Lee X'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(fixture.controller.text, '@sam_lee_x ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
      },
    );

    testWidgets(
      'does not open trigger completion inside inline code, links, or fenced code',
      (tester) async {
        await pumpEditor(
          tester,
          text: '',
          formatter: (suggestion) => '@${suggestion.value}',
        );

        for (final source in const [
          '`@ali`',
          '[@ali](https://x)',
          '```\n@ali\n```',
        ]) {
          await tester.enterText(find.byType(TextField), source);
          await tester.pumpAndSettle();
          expect(find.byType(LdTypeaheadMenu), findsNothing, reason: source);
        }
      },
    );

    testWidgets(
      're-queries an async trigger source when its callback changes for unchanged text',
      (tester) async {
        final firstCalls = <String>[];
        final secondCalls = <String>[];
        Future<List<LdTypeaheadSuggestionGroup>> firstSource(
          String fragment,
        ) async {
          firstCalls.add(fragment);
          return const [
            LdTypeaheadSuggestionGroup(
              title: 'First',
              suggestions: [
                LdTypeaheadSuggestion(title: 'First Person', value: 'first'),
              ],
            ),
          ];
        }

        Future<List<LdTypeaheadSuggestionGroup>> secondSource(
          String fragment,
        ) async {
          secondCalls.add(fragment);
          return const [
            LdTypeaheadSuggestionGroup(
              title: 'Second',
              suggestions: [
                LdTypeaheadSuggestion(title: 'Second Person', value: 'second'),
              ],
            ),
          ];
        }

        final fixture = await pumpEditor(
          tester,
          text: '',
          triggers: [_mentionTrigger(asyncGroups: firstSource)],
        );

        await tester.enterText(find.byType(TextField), '@sa');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(firstCalls, ['sa']);
        expect(find.text('First Person'), findsOneWidget);

        await tester.pumpWidget(
          _withTheme(
            LdMarkdownEditor(
              controller: fixture.controller,
              focusNode: fixture.focusNode,
              triggers: [_mentionTrigger(asyncGroups: secondSource)],
            ),
          ),
        );
        fixture.focusNode.requestFocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        expect(secondCalls, ['sa']);
        expect(find.text('Second Person'), findsOneWidget);
        expect(find.text('First Person'), findsNothing);
      },
    );

    testWidgets(
      'markdown async retry shows loading immediately and hides the error while pending',
      (tester) async {
        final calls = <String>[];
        final retryCompleter = Completer<List<LdTypeaheadSuggestionGroup>>();
        var attempts = 0;
        final fixture = await pumpEditor(
          tester,
          text: '',
          formatter: (suggestion) => '@${suggestion.value}',
          asyncGroups: (fragment) {
            calls.add(fragment);
            attempts++;
            if (attempts == 1) {
              return Future<List<LdTypeaheadSuggestionGroup>>.error(
                StateError('offline'),
              );
            }
            return retryCompleter.future;
          },
        );

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, ['sam']);
        expect(find.text('Could not load suggestions'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(calls, ['sam', 'sam']);
        expect(find.text('Could not load suggestions'), findsNothing);
        expect(find.text('Retry'), findsNothing);
        expect(find.byType(LdLoader), findsOneWidget);

        retryCompleter.complete(const [
          LdTypeaheadSuggestionGroup(
            title: 'Recovered',
            suggestions: [
              LdTypeaheadSuggestion(title: 'Samantha', value: 'samantha'),
            ],
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.byType(LdLoader), findsNothing);
        expect(find.text('Recovered'), findsOneWidget);
        expect(find.text('Samantha'), findsOneWidget);
        expect(fixture.controller.text, '@sam');
      },
    );

    testWidgets(
      'localizes async loading and error labels in the German locale',
      (tester) async {
        await pumpEditor(
          tester,
          text: '',
          formatter: (suggestion) => '@${suggestion.value}',
          locale: const Locale('de'),
          asyncGroups: (fragment) =>
              Future<List<LdTypeaheadSuggestionGroup>>.error(
                StateError('offline'),
              ),
        );

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump();
        expect(find.text('Vorschläge werden geladen...'), findsOneWidget);
        expect(find.text('Loading suggestions'), findsNothing);

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(
          find.text('Vorschläge konnten nicht geladen werden.'),
          findsOneWidget,
        );
        expect(find.text('Erneut versuchen'), findsOneWidget);
        expect(find.text('Could not load suggestions'), findsNothing);
        expect(find.text('Retry'), findsNothing);
      },
    );

    testWidgets(
      'honors async loading and error label overrides in the Markdown editor',
      (tester) async {
        await pumpEditor(
          tester,
          text: '',
          formatter: (suggestion) => '@${suggestion.value}',
          loadingLabel: 'Looking up people',
          retryLabel: 'Try again',
          errorMessage: 'People unavailable',
          asyncGroups: (fragment) =>
              Future<List<LdTypeaheadSuggestionGroup>>.error(
                StateError('offline'),
              ),
        );

        await tester.enterText(find.byType(TextField), '@sam');
        await tester.pump();
        expect(find.text('Looking up people'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('People unavailable'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.text('Could not load suggestions'), findsNothing);
        expect(find.text('Retry'), findsNothing);
      },
    );
  });
}
