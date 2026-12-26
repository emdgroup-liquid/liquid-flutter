import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/src/markdown/markdown.dart' as md;
import 'package:liquid_flutter_md/src/markdown/reference.dart';

export 'package:liquid_flutter_md/src/markdown/reference.dart'
    show LdReference, LdFileReference, LdTextReference;

// ---------------------------------------------------------------------------
// Parsing helpers (private)
// ---------------------------------------------------------------------------

md.Document? _sharedDocument;
md.Document? _sharedReferenceDocument;

md.Document _getDocument({bool parseReferences = false}) {
  if (parseReferences) {
    _sharedReferenceDocument ??= md.Document(
      extensionSet: md.ExtensionSet.gitHubWebWithReferences,
      encodeHtml: false,
    );
    return _sharedReferenceDocument!;
  }
  _sharedDocument ??= md.Document(
    extensionSet: md.ExtensionSet.gitHubWeb,
    encodeHtml: false,
  );
  return _sharedDocument!;
}

/// Parses [data] into markdown AST nodes.
/// Private – use [LdMarkdown] for rendering.
List<md.Node> _parseMarkdownNodes(
  String data, {
  bool parseReferences = false,
}) => _getDocument(parseReferences: parseReferences).parse(data);

// ---------------------------------------------------------------------------
// Debug helpers (kept public for tooling / tests)
// ---------------------------------------------------------------------------

/// Returns a human-readable debug representation of the markdown AST for [data].
String formatMarkdownTree(String data) {
  final nodes = _parseMarkdownNodes(data);
  if (nodes.isEmpty) return '';
  return nodes.map((node) => node.toDebugString()).join('\n');
}

extension MarkdownNodeDebug on md.Node {
  String toDebugString({int indent = 0}) {
    final indentString = ' ' * indent;
    if (this is md.Element) {
      final element = this as md.Element;
      final children =
          element.children
              ?.map((child) => child.toDebugString(indent: indent + 2))
              .join('\n') ??
          '';
      final attributes = element.attributes.isEmpty
          ? ''
          : ', attributes: ${element.attributes}';
      return '$indentString Element(tag: ${element.tag}$attributes, children: [\n$children\n$indentString])';
    } else if (this is md.Text) {
      final text = this as md.Text;
      return '$indentString Text(textContent: ${text.textContent})';
    } else if (this is md.UnparsedContent) {
      final unparsedContent = this as md.UnparsedContent;
      return '$indentString UnparsedContent(textContent: ${unparsedContent.textContent})';
    }
    return '$indentString $runtimeType(textContent: $textContent)';
  }
}

// ---------------------------------------------------------------------------
// LdMarkdown — viewer widget
// ---------------------------------------------------------------------------

/// Renders a markdown string using native Liquid Flutter components.
///
/// The parser uses the GitHub Web extension set, supporting tables, fenced
/// code blocks, strikethrough, task lists, GitHub-flavored alerts
/// (`> [!NOTE]`, `> [!WARNING]`, etc.), and GFM footnotes (`[^label]`).
/// Footnote references open their definition in an [LdContextMenu].
///
/// The parsed AST is cached: re-rendering with the same [data] string does
/// not re-parse.
///
/// ## Basic usage
///
/// ```dart
/// LdMarkdown(
///   data: '# Hello\n\nThis is **bold** and *italic*.',
/// )
/// ```
///
/// ## Link handling
///
/// Supply [onLinkTap] to intercept link taps; the widget does not launch
/// URLs automatically.
///
/// ```dart
/// LdMarkdown(
///   data: '[Visit us](https://example.com)',
///   onLinkTap: (url, title) => launchUrl(Uri.parse(url)),
/// )
/// ```
///
/// ## Live demo
///
/// <!-- demo:LdMarkdownLive -->
class LdMarkdown extends StatefulWidget {
  /// The markdown source string to render.
  final String data;

  /// When `true` (default), wraps the output in [LdAutoSpace] which adds
  /// automatic spacing between block elements. Set to `false` to use a plain
  /// [Column] instead.
  final bool shrinkWrap;

  /// Padding applied around the rendered content.
  final EdgeInsets padding;

  /// Called when the user taps a link. `url` is the href; `title` is the
  /// optional link title attribute (may be empty). The consumer is responsible
  /// for navigation or URL launching.
  final void Function(String url, String title)? onLinkTap;

  /// Called when the user taps a hashtag (e.g. `#flutter`).
  /// `tag` is the text without the `#` prefix.
  final void Function(String tag)? onHashtagTap;

  /// Called to build an image widget for a given [src] / [alt] pair.
  /// Return `null` to fall back to a plain [Image.network].
  final Widget? Function(String src, String alt)? imageBuilder;

  /// Whether inline prompt reference tokens are parsed.
  ///
  /// When `false` (the default) the markdown is parsed with the standard
  /// GitHub Web extension set and reference tokens stay plain text.
  final bool parseReferences;

  /// Builds a widget for a parsed [LdReference].
  ///
  /// When no builder is supplied (or it returns `null`), the reference falls
  /// back to its literal token text.
  ///
  /// Rendered references are `WidgetSpan`s; Flutter contributes `U+FFFC`
  /// (object replacement character) for each chip in copied/plain text. The
  /// compose field is the canonical copy path.
  final Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder;

  /// Called when a rendered reference chip is tapped.
  final void Function(LdReference reference)? onReferenceTap;

  final bool animated;

  const LdMarkdown({
    super.key,
    required this.data,
    this.shrinkWrap = true,
    this.padding = EdgeInsets.zero,
    this.animated = false,
    this.onLinkTap,
    this.onHashtagTap,
    this.imageBuilder,
    this.parseReferences = false,
    this.referenceBuilder,
    this.onReferenceTap,
  });

  @override
  State<LdMarkdown> createState() => _LdMarkdownState();
}

class _LdMarkdownState extends State<LdMarkdown> {
  String? _cachedData;
  bool? _cachedParseReferences;
  List<md.Node>? _cachedNodes;
  Map<String, List<md.Node>> _cachedFootnotes = const {};

  void _ensureParsed() {
    if (_cachedData != widget.data ||
        _cachedParseReferences != widget.parseReferences ||
        _cachedNodes == null) {
      _cachedData = widget.data;
      _cachedParseReferences = widget.parseReferences;
      final extracted = _extractFootnotes(
        _parseMarkdownNodes(
          widget.data,
          parseReferences: widget.parseReferences,
        ),
      );
      _cachedNodes = extracted.$1;
      _cachedFootnotes = extracted.$2;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.isEmpty) return const SizedBox.shrink();

    _ensureParsed();
    final nodes = _cachedNodes!;
    if (nodes.isEmpty) return const SizedBox.shrink();

    return _FootnoteScope(
      definitions: _cachedFootnotes,
      child: Builder(
        builder: (context) {
          final options = _MarkdownRenderOptions(
            onLinkTap: widget.onLinkTap,
            onHashtagTap: widget.onHashtagTap,
            imageBuilder: widget.imageBuilder,
            referenceBuilder: widget.parseReferences
                ? widget.referenceBuilder
                : null,
            onReferenceTap: widget.parseReferences
                ? widget.onReferenceTap
                : null,
          );
          final widgets = _markdownToWidgets(context, nodes, options: options);

          if (widgets.isEmpty) return const SizedBox.shrink();

          return Padding(
            padding: widget.padding,
            child: widget.shrinkWrap
                ? LdAutoSpace(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: widgets,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: widgets,
                  ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Internal rendering helpers
// ---------------------------------------------------------------------------

TextStyle _paragraphStyle(BuildContext context) {
  final theme = LdTheme.of(context);
  return ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.m);
}

class _MarkdownRenderOptions {
  const _MarkdownRenderOptions({
    this.onLinkTap,
    this.onHashtagTap,
    this.imageBuilder,
    this.referenceBuilder,
    this.onReferenceTap,
  });

  final void Function(String url, String title)? onLinkTap;
  final void Function(String tag)? onHashtagTap;
  final Widget? Function(String src, String alt)? imageBuilder;
  final Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder;
  final void Function(LdReference reference)? onReferenceTap;
}

List<Widget> markdownToWidgets(
  BuildContext context,
  List<md.Node> nodes, {
  void Function(String url, String title)? onLinkTap,
  void Function(String tag)? onHashtagTap,
  Widget? Function(String src, String alt)? imageBuilder,
  Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder,
  void Function(LdReference reference)? onReferenceTap,
}) {
  return _markdownToWidgets(
    context,
    nodes,
    options: _MarkdownRenderOptions(
      onLinkTap: onLinkTap,
      onHashtagTap: onHashtagTap,
      imageBuilder: imageBuilder,
      referenceBuilder: referenceBuilder,
      onReferenceTap: onReferenceTap,
    ),
  );
}

List<Widget> _markdownToWidgets(
  BuildContext context,
  List<md.Node> nodes, {
  required _MarkdownRenderOptions options,
}) {
  return nodes
      .map((node) => _nodeToBlockWidget(context, node, options: options))
      .whereType<Widget>()
      .toList();
}

Widget? _nodeToBlockWidget(
  BuildContext context,
  md.Node node, {
  required _MarkdownRenderOptions options,
}) {
  if (node is md.Element) {
    return _elementToBlockWidget(context, node, options: options);
  }
  if (node is md.Text) {
    return _orphanTextWidget(context, node.textContent);
  }
  if (node is md.UnparsedContent) {
    return Text.rich(
      TextSpan(text: node.textContent, style: _paragraphStyle(context)),
    );
  }
  return null;
}

Widget _orphanTextWidget(BuildContext context, String text) {
  return Text.rich(TextSpan(text: text, style: _paragraphStyle(context)));
}

Widget _elementToBlockWidget(
  BuildContext context,
  md.Element node, {
  required _MarkdownRenderOptions options,
}) {
  final theme = LdTheme.of(context, listen: true);

  return switch (node.tag) {
    'p' ||
    'h1' ||
    'h2' ||
    'h3' ||
    'h4' ||
    'h5' ||
    'h6' ||
    'em' ||
    'i' => _buildText(context, node, options: options),

    'ul' => _buildList(context, node, ordered: false, options: options),
    'ol' => _buildList(context, node, ordered: true, options: options),

    'img' => () {
      final src = node.attributes['src'] ?? '';
      final alt = node.attributes['alt'] ?? '';
      return options.imageBuilder?.call(src, alt) ?? Image.network(src);
    }(),

    'br' => ldSpacerL,
    'hr' => LdDivider(),

    'li' => _buildStandaloneListItem(context, node, options: options),

    'input' => LdCheckbox(checked: node.attributes['checked'] == 'true'),

    'strong' => Text.rich(
      TextSpan(
        style: _paragraphStyle(context),
        children: [_buildTextSpan(context, node, options: options)],
      ),
    ),

    'pre' => LdBundle(
      children: [
        LdCard(
          child: _combineBlockWidgets(
            context,
            node.children ?? [],
            options: options,
          ),
        ),
      ],
    ),

    'code' => _MarkdownCode(
      code: node.textContent,
      language: _codeLanguage(node),
    ),

    'blockquote' => LdCard(
      child: LdAutoSpace(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _markdownToWidgets(
          context,
          node.children ?? [],
          options: options,
        ),
      ),
    ),

    'table' => LdCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: (node.children ?? [])
            .map(
              (child) => _elementToBlockWidget(
                context,
                child as md.Element,
                options: options,
              ),
            )
            .toList(),
      ),
    ),
    'tbody' => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: (node.children ?? [])
          .map(
            (child) => _elementToBlockWidget(
              context,
              child as md.Element,
              options: options,
            ),
          )
          .toList(),
    ),
    'thead' => LdAutoBackground(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: (node.children ?? [])
            .map(
              (child) => _elementToBlockWidget(
                context,
                child as md.Element,
                options: options,
              ),
            )
            .toList(),
      ),
    ),
    'th' || 'td' => Expanded(
      child: Padding(
        padding: theme.pad(size: LdSize.s),
        child: _tableCellContent(context, node, options: options),
      ),
    ),
    'tr' => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: (node.children ?? [])
          .map(
            (child) => _elementToBlockWidget(
              context,
              child as md.Element,
              options: options,
            ),
          )
          .toList(),
    ),

    'div' => switch (node.attributes['class']?.split(' ').firstOrNull) {
      'markdown-alert' => LdHint(
        type: switch (node.attributes['class']?.split('-').last) {
          'note' => LdHintType.info,
          'tip' => LdHintType.info,
          'important' => LdHintType.warning,
          'caution' => LdHintType.warning,
          'warning' => LdHintType.warning,
          _ => throw Exception(
            'Invalid hint type: ${node.attributes['class']?.split('-').last}',
          ),
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _markdownToWidgets(
            context,
            node.children ?? [],
            options: options,
          ),
        ),
      ),
      _ => SizedBox(
        width: double.infinity,
        child: _combineBlockWidgets(
          context,
          node.children ?? [],
          options: options,
        ),
      ),
    },

    'section' => switch (node.attributes['class']?.split(' ').firstOrNull) {
      'footnotes' => const SizedBox.shrink(),
      _ => SizedBox(
        width: double.infinity,
        child: _combineBlockWidgets(
          context,
          node.children ?? [],
          options: options,
        ),
      ),
    },

    _ => Text(node.tag),
  };
}

Widget _combineBlockWidgets(
  BuildContext context,
  List<md.Node> nodes, {
  required _MarkdownRenderOptions options,
}) {
  final widgets = _markdownToWidgets(context, nodes, options: options);
  return switch (widgets.length) {
    0 => const SizedBox.shrink(),
    1 => widgets.first,
    _ => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    ),
  };
}

Widget _tableCellContent(
  BuildContext context,
  md.Element cell, {
  required _MarkdownRenderOptions options,
}) {
  final children = cell.children ?? [];
  if (children.isEmpty) return const SizedBox.shrink();

  if (children.length == 1 && children.first is md.Element) {
    final child = children.first as md.Element;
    if (child.tag == 'p') {
      return _buildText(context, child, options: options);
    }
  }

  return Text.rich(
    TextSpan(
      style: _paragraphStyle(context),
      children: _inlineNodesToSpans(context, children, options: options),
    ),
  );
}

bool _listHasNestedLists(md.Element list) {
  for (final node in list.children ?? []) {
    if (node is! md.Element || node.tag != 'li') continue;
    for (final child in node.children ?? []) {
      if (child is md.Element && (child.tag == 'ul' || child.tag == 'ol')) {
        return true;
      }
    }
  }
  return false;
}

EdgeInsets _listPadding(BuildContext context, {required int indent}) {
  final theme = LdTheme.of(context, listen: true);
  final step = theme.pad(size: LdSize.s.adjust(-1)).left;
  if (indent == 0) {
    return theme
        .pad(size: LdSize.s.adjust(-1))
        .copyWith(top: 0, bottom: 0, right: 0);
  }
  return EdgeInsets.only(left: step);
}

Widget _buildList(
  BuildContext context,
  md.Element list, {
  required bool ordered,
  int indent = 0,
  required _MarkdownRenderOptions options,
}) {
  if (_listHasNestedLists(list)) {
    return Padding(
      padding: _listPadding(context, indent: indent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < (list.children?.length ?? 0); i++)
            if (list.children![i] is md.Element)
              _buildNestedListItem(
                context,
                list.children![i] as md.Element,
                ordered: ordered,
                index: i,
                indent: indent,
                options: options,
              ),
        ],
      ),
    );
  }

  return Padding(
    padding: _listPadding(context, indent: indent),
    child: Text.rich(
      TextSpan(
        style: _paragraphStyle(context),
        children: _flatListSpans(
          context,
          list,
          ordered: ordered,
          options: options,
        ),
      ),
    ),
  );
}

List<InlineSpan> _flatListSpans(
  BuildContext context,
  md.Element list, {
  required bool ordered,
  required _MarkdownRenderOptions options,
}) {
  final style = _paragraphStyle(context);
  final spans = <InlineSpan>[];
  var itemIndex = 0;

  for (final node in list.children ?? []) {
    if (node is! md.Element || node.tag != 'li') continue;
    if (itemIndex > 0) spans.add(TextSpan(text: '\n', style: style));
    spans.addAll(
      _listItemPrefixSpans(context, node, ordered: ordered, index: itemIndex),
    );
    spans.addAll(
      _listItemInlineSpans(context, node, style: style, options: options),
    );
    itemIndex++;
  }

  return spans;
}

Widget _buildStandaloneListItem(
  BuildContext context,
  md.Element li, {
  required _MarkdownRenderOptions options,
}) {
  return _buildNestedListItem(
    context,
    li,
    ordered: false,
    index: 0,
    indent: 0,
    options: options,
  );
}

Widget _buildNestedListItem(
  BuildContext context,
  md.Element li, {
  required bool ordered,
  required int index,
  required int indent,
  required _MarkdownRenderOptions options,
}) {
  final style = _paragraphStyle(context);
  final inlineSpans = <InlineSpan>[
    ..._listItemPrefixSpans(context, li, ordered: ordered, index: index),
    ..._listItemInlineSpans(context, li, style: style, options: options),
  ];

  final nestedLists = <Widget>[];
  for (final child in li.children ?? []) {
    if (child is md.Element && (child.tag == 'ul' || child.tag == 'ol')) {
      nestedLists.add(
        _buildList(
          context,
          child,
          ordered: child.tag == 'ol',
          indent: indent + 1,
          options: options,
        ),
      );
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text.rich(TextSpan(style: style, children: inlineSpans)),
      ...nestedLists,
    ],
  );
}

List<InlineSpan> _listItemPrefixSpans(
  BuildContext context,
  md.Element li, {
  required bool ordered,
  required int index,
}) {
  final theme = LdTheme.of(context, listen: true);
  final style = _paragraphStyle(context);
  final input = li.children?.whereType<md.Element>().firstWhereOrNull(
    (e) => e.tag == 'input',
  );

  if (input != null) {
    return [
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: EdgeInsets.only(right: theme.pad(size: LdSize.xs).right),
          child: LdCheckbox(checked: input.attributes['checked'] == 'true'),
        ),
      ),
    ];
  }

  final prefix = ordered ? '${index + 1}.' : '•';
  return [
    TextSpan(text: prefix, style: style),
    TextSpan(text: ' ', style: style),
  ];
}

List<InlineSpan> _listItemInlineSpans(
  BuildContext context,
  md.Element li, {
  required TextStyle style,
  required _MarkdownRenderOptions options,
}) {
  final spans = <InlineSpan>[];
  var paragraphIndex = 0;

  for (final child in li.children ?? []) {
    if (child is md.Element) {
      switch (child.tag) {
        case 'input':
        case 'ul':
        case 'ol':
          continue;
        case 'p':
          if (paragraphIndex > 0) spans.add(TextSpan(text: '\n', style: style));
          spans.addAll(
            _inlineNodesToSpans(
              context,
              child.children ?? [],
              options: options,
            ),
          );
          paragraphIndex++;
        default:
          spans.add(_buildTextSpan(context, child, options: options));
      }
    } else {
      spans.add(_buildTextSpan(context, child, options: options));
    }
  }

  return spans;
}

List<InlineSpan> _inlineNodesToSpans(
  BuildContext context,
  List<md.Node> nodes, {
  required _MarkdownRenderOptions options,
}) {
  return nodes
      .map((node) => _buildTextSpan(context, node, options: options))
      .toList();
}

/// Maps a highlight.js theme to use dynamic LdTheme surface/text colors for
/// the 'root' entry while keeping all token colors from the chosen theme.
Map<String, TextStyle> _themedHighlightMap(
  Map<String, TextStyle> base,
  Color background,
  Color foreground,
) {
  return {
    ...base,
    'root': (base['root'] ?? const TextStyle()).copyWith(
      backgroundColor: background,
      color: foreground,
    ),
  };
}

const _kCodeFontSize = 13.0;

final _hashtagRegex = RegExp(r'(?<!\w)#(\w[\w-]*)');

List<TextSpan> _splitTextByHashtags(
  String text,
  void Function(String tag) onHashtagTap,
  BuildContext context,
) {
  final theme = LdTheme.of(context);
  final spans = <TextSpan>[];
  var lastEnd = 0;

  for (final m in _hashtagRegex.allMatches(text)) {
    if (m.start > lastEnd) {
      spans.add(TextSpan(text: text.substring(lastEnd, m.start)));
    }
    final tag = m.group(1)!;
    spans.add(
      TextSpan(
        text: m.group(0),
        style: TextStyle(color: theme.primaryColor),
        recognizer: TapGestureRecognizer()..onTap = () => onHashtagTap(tag),
      ),
    );
    lastEnd = m.end;
  }

  if (lastEnd < text.length) {
    spans.add(TextSpan(text: text.substring(lastEnd)));
  }

  return spans;
}

/// Extracts the code block language from a `code` element's `class` attribute
/// (e.g. `language-dart` → `dart`). Falls back to `'text'` when absent.
String _codeLanguage(md.Element node) {
  final cls = node.attributes['class'];
  if (cls == null) return 'text';
  final lang = cls.replaceFirst('language-', '').trim();
  return lang.isEmpty ? 'text' : lang;
}

class _MarkdownCode extends StatelessWidget {
  final String code;
  final String language;
  const _MarkdownCode({required this.code, required this.language});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final isDark = theme.isDark;

    // Pick a base highlight.js theme that matches the current brightness,
    // then override 'root' background/foreground with LdTheme surface colors
    // so the code block fits naturally into the design system.
    final baseTheme = isDark ? atomOneDarkTheme : githubTheme;
    final highlightTheme = _themedHighlightMap(
      baseTheme,
      theme.surface,
      theme.text,
    );

    // Normalize language: strip any residual "language-" prefix that may
    // survive from older parsers. Never pass a null or unknown language to
    // the highlighter — `highlight.parse` throws on a null language, and
    // unknown ones fall back to plain text anyway, so map them to the
    // registered 'plaintext' grammar explicitly.
    final lang = language.replaceFirst('language-', '');
    final highlightLanguage =
        lang.isEmpty || lang == 'text' || lang == 'plaintext' || lang == 'txt'
        ? 'plaintext'
        : lang;

    return ClipRect(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: HighlightView(
          code,
          language: highlightLanguage,
          theme: highlightTheme,
          padding: theme.pad(size: LdSize.s),
          textStyle: TextStyle(
            fontFamily: theme.monoFontFamily,
            package: theme.monoFontFamilyPackage,
            fontSize: _kCodeFontSize,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

Widget buildText(
  BuildContext context,
  md.Element text, {
  void Function(String url, String title)? onLinkTap,
  void Function(String tag)? onHashtagTap,
  Widget? Function(String src, String alt)? imageBuilder,
  Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder,
  void Function(LdReference reference)? onReferenceTap,
}) {
  return _buildText(
    context,
    text,
    options: _MarkdownRenderOptions(
      onLinkTap: onLinkTap,
      onHashtagTap: onHashtagTap,
      imageBuilder: imageBuilder,
      referenceBuilder: referenceBuilder,
      onReferenceTap: onReferenceTap,
    ),
  );
}

Widget _buildText(
  BuildContext context,
  md.Element text, {
  required _MarkdownRenderOptions options,
}) {
  final theme = LdTheme.of(context, listen: true);
  return Text.rich(
    TextSpan(
      children: _inlineNodesToSpans(
        context,
        text.children ?? [],
        options: options,
      ),
      style: switch (text.tag) {
        'p' => ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.m),
        'h1' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.l),
        'h2' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.m),
        'h3' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.s),
        'h4' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.xs),
        'h5' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.xs),
        'h6' => ldBuildTextStyle(theme, LdTextType.headline, LdSize.xs),
        'em' || 'i' => const TextStyle(fontStyle: FontStyle.italic),
        _ => throw Exception('Invalid text type: ${text.tag}'),
      },
    ),
  );
}

InlineSpan buildTextSpan(
  BuildContext context,
  md.Node node, {
  void Function(String url, String title)? onLinkTap,
  void Function(String tag)? onHashtagTap,
  Widget? Function(String src, String alt)? imageBuilder,
  Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder,
  void Function(LdReference reference)? onReferenceTap,
}) {
  return _buildTextSpan(
    context,
    node,
    options: _MarkdownRenderOptions(
      onLinkTap: onLinkTap,
      onHashtagTap: onHashtagTap,
      imageBuilder: imageBuilder,
      referenceBuilder: referenceBuilder,
      onReferenceTap: onReferenceTap,
    ),
  );
}

InlineSpan _buildTextSpan(
  BuildContext context,
  md.Node node, {
  required _MarkdownRenderOptions options,
}) {
  if (node is md.Text) {
    final text = node.textContent;
    final onHashtagTap = options.onHashtagTap;
    if (onHashtagTap != null && text.contains('#')) {
      final spans = _splitTextByHashtags(text, onHashtagTap, context);
      if (spans.length == 1) return spans.first;
      return TextSpan(children: spans);
    }
    return TextSpan(text: text);
  }
  if (node is md.UnparsedContent) {
    return TextSpan(text: node.textContent);
  }
  if (node is md.Element) {
    final theme = LdTheme.of(context);
    if (node.tag == 'a') {
      return _buildAnchorSpan(
        context,
        node,
        options: options,
        childrenBuilder: () =>
            node.children
                ?.map((e) => _buildTextSpan(context, e, options: options))
                .toList() ??
            const <InlineSpan>[],
      );
    }
    final children =
        node.children
            ?.map((e) => _buildTextSpan(context, e, options: options))
            .toList() ??
        [];
    return switch (node.tag) {
      'strong' => TextSpan(
        children: children,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      'em' || 'i' => TextSpan(
        children: children,
        style: const TextStyle(fontStyle: FontStyle.italic),
      ),
      'ld-ref' => _buildLdRefSpan(context, node, options: options),
      'sup' => _buildSuperscriptSpan(context, node, children, options: options),
      'code' => TextSpan(
        children: children,
        text: children.isEmpty ? node.textContent : null,
        style: TextStyle(
          fontFamily: theme.monoFontFamily,
          package: theme.monoFontFamilyPackage,
          fontSize: _kCodeFontSize,
          background: Paint()..color = theme.neutralShade(3),
        ),
      ),
      'br' => const TextSpan(text: '\n'),
      'p' => TextSpan(children: children),
      _ => TextSpan(children: children),
    };
  }
  return TextSpan(text: node.textContent);
}

InlineSpan _buildLdRefSpan(
  BuildContext context,
  md.Element node, {
  required _MarkdownRenderOptions options,
}) {
  final literalToken = node.textContent;
  if (node.attributes['kind'] != 'file') {
    return TextSpan(text: literalToken);
  }
  final path = node.attributes['path'];
  if (path == null) return TextSpan(text: literalToken);
  final reference = LdFileReference(
    path: path,
    line: int.tryParse(node.attributes['line'] ?? ''),
    endLine: int.tryParse(node.attributes['endLine'] ?? ''),
  );
  return _buildReferenceSpan(
    context,
    reference,
    literalToken,
    options: options,
  );
}

InlineSpan _buildReferenceSpan(
  BuildContext context,
  LdReference reference,
  String literalToken, {
  required _MarkdownRenderOptions options,
}) {
  final builder = options.referenceBuilder;
  if (builder == null) return TextSpan(text: literalToken);
  final child = builder(context, reference);
  if (child == null) return TextSpan(text: literalToken);
  final onReferenceTap = options.onReferenceTap;
  final Widget widget = LdWrapConditional(
    condition: onReferenceTap != null,
    builder: (context, child) => MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onReferenceTap!(reference),
        child: child,
      ),
    ),
    child: child,
  );
  return WidgetSpan(alignment: PlaceholderAlignment.middle, child: widget);
}

bool _isFootnoteHref(String href) =>
    href.startsWith('#fn-') || href.startsWith('#fnref-');

InlineSpan _buildAnchorSpan(
  BuildContext context,
  md.Element node, {
  required _MarkdownRenderOptions options,
  required List<InlineSpan> Function() childrenBuilder,
}) {
  final theme = LdTheme.of(context);
  final href = node.attributes['href'] ?? '';
  final title = node.attributes['title'] ?? '';

  const referencePrefix = '#ld-ref:';
  if (href.startsWith(referencePrefix)) {
    final encoded = href.substring(referencePrefix.length);
    final String messageId;
    try {
      messageId = Uri.decodeComponent(encoded);
    } catch (_) {
      return TextSpan(text: node.textContent);
    }
    final reference = LdTextReference(
      messageId: messageId,
      excerpt: node.textContent,
    );
    return _buildReferenceSpan(
      context,
      reference,
      reference.toToken(),
      options: options,
    );
  }

  final children = childrenBuilder();
  final classes = (node.attributes['class'] ?? '').split(' ');
  final isBackref = classes.contains('footnote-backref');

  if (isBackref) {
    return TextSpan(
      children: children,
      style: TextStyle(color: theme.textMuted),
    );
  }

  if (_isFootnoteHref(href)) {
    return TextSpan(
      children: children,
      style: TextStyle(color: theme.primaryColor),
    );
  }

  return TextSpan(
    children: children,
    mouseCursor: SystemMouseCursors.click,
    recognizer: TapGestureRecognizer()
      ..onTap = () {
        options.onLinkTap?.call(href, title);
      },
    style: TextStyle(color: theme.primaryColor),
  );
}

class _FootnoteScope extends InheritedWidget {
  const _FootnoteScope({required this.definitions, required super.child});

  final Map<String, List<md.Node>> definitions;

  static _FootnoteScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_FootnoteScope>();
  }

  @override
  bool updateShouldNotify(_FootnoteScope oldWidget) =>
      !identical(definitions, oldWidget.definitions);
}

(List<md.Node>, Map<String, List<md.Node>>) _extractFootnotes(
  List<md.Node> nodes,
) {
  final definitions = <String, List<md.Node>>{};
  final content = <md.Node>[];
  for (final node in nodes) {
    if (node is md.Element &&
        node.tag == 'section' &&
        (node.attributes['class'] ?? '').split(' ').contains('footnotes')) {
      final ol = node.children?.whereType<md.Element>().firstWhereOrNull(
        (e) => e.tag == 'ol',
      );
      for (final child in ol?.children ?? const <md.Node>[]) {
        if (child is! md.Element || child.tag != 'li') continue;
        final id = child.attributes['id'];
        if (id == null) continue;
        definitions[id] = _stripFootnoteBackrefs(child.children ?? []);
      }
    } else {
      content.add(node);
    }
  }
  return (content, definitions);
}

List<md.Node> _stripFootnoteBackrefs(List<md.Node> nodes) {
  final out = <md.Node>[];
  for (final node in nodes) {
    if (node is md.Element) {
      if ((node.attributes['class'] ?? '')
          .split(' ')
          .contains('footnote-backref')) {
        continue;
      }
      final children = node.children;
      if (children == null) {
        out.add(node);
        continue;
      }
      final stripped = _stripFootnoteBackrefs(children);
      while (stripped.isNotEmpty &&
          stripped.last is md.Text &&
          (stripped.last as md.Text).textContent.trim().isEmpty) {
        stripped.removeLast();
      }
      final copy = md.Element(node.tag, stripped);
      copy.attributes.addAll(node.attributes);
      out.add(copy);
    } else {
      out.add(node);
    }
  }
  return out;
}

String? _footnoteDefId(md.Element sup) {
  final anchor = sup.children?.whereType<md.Element>().firstWhereOrNull(
    (e) => e.tag == 'a',
  );
  final href = anchor?.attributes['href'];
  if (href == null || !href.startsWith('#fn-') || href.startsWith('#fnref-')) {
    return null;
  }
  return href.substring(1);
}

TextStyle _footnoteSupStyle(LdTheme theme) {
  return ldBuildTextStyle(
    theme,
    LdTextType.label,
    LdSize.xs,
  ).copyWith(height: 1, fontWeight: FontWeight.w600, color: theme.primaryColor);
}

InlineSpan _buildSuperscriptSpan(
  BuildContext context,
  md.Element node,
  List<InlineSpan> children, {
  required _MarkdownRenderOptions options,
}) {
  final theme = LdTheme.of(context);
  final style = _footnoteSupStyle(theme);
  final isFootnoteRef = (node.attributes['class'] ?? '')
      .split(' ')
      .contains('footnote-ref');
  final defId = isFootnoteRef ? _footnoteDefId(node) : null;
  final body = defId == null
      ? null
      : _FootnoteScope.maybeOf(context)?.definitions[defId];

  if (body == null || body.isEmpty) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.top,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Text.rich(TextSpan(children: children, style: style)),
      ),
    );
  }

  final number = node.textContent;
  return WidgetSpan(
    alignment: PlaceholderAlignment.top,
    child: LdContextMenu(
      positionMode: LdContextPositionMode.relativeTrigger,
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: false,
      builder: (context, isShuttle, open, isOpen, child) {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Text(
                number,
                style: style.copyWith(
                  decoration: isOpen ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        );
      },
      menuBuilder: (menuContext) {
        final menuTheme = LdTheme.of(menuContext);
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: menuTheme.pad(size: LdSize.s),
            child: LdAutoSpace(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _markdownToWidgets(menuContext, body, options: options),
            ),
          ),
        );
      },
    ),
  );
}
