import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

const _markdownHeadingSizes = <LdSize>[
  LdSize.l,
  LdSize.m,
  LdSize.s,
  LdSize.xs,
  LdSize.xs,
  LdSize.xs,
];

/// Text style used by the editor for a block line, merged on [base].
///
/// [headingLevel] of `1`–`6` yields the matching Markdown heading style;
/// `null` yields paragraph text. Toolbar previews use the same mapping so menu
/// items match the rendered editor text.
TextStyle ldMarkdownBlockTextStyle(
  LdTheme theme,
  TextStyle base, {
  int? headingLevel,
}) {
  if (headingLevel == null) {
    return base.merge(ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.m));
  }
  final size = _markdownHeadingSizes[(headingLevel - 1).clamp(0, 5)];
  return base.merge(ldBuildTextStyle(theme, LdTextType.headline, size));
}

/// Inline Markdown formatting actions supported by the editor command layer.
enum LdMarkdownInlineFormat {
  /// Bold (`**text**`).
  bold,

  /// Italic (`*text*`).
  italic,

  /// Strikethrough (`~~text~~`).
  strikethrough,

  /// Inline code (`` `text` ``).
  inlineCode,
}

/// Block Markdown formatting actions supported by the editor command layer.
enum LdMarkdownBlockFormat {
  /// Bullet list item (`- `).
  bulletList,

  /// Ordered list item (`1. `).
  orderedList,

  /// Task list item (`- [ ] `).
  taskList,

  /// Blockquote (`> `).
  blockquote,

  /// Fenced code block (` ``` `).
  codeBlock,
}

/// Heading state reported for the lines touched by the current selection or
/// caret.
///
/// A common level is reported when every touched line has the same heading
/// level; [none] when no touched line is a heading; and [indeterminate] when
/// touched lines mix heading levels or mix heading and non-heading lines.
enum LdMarkdownHeadingState {
  /// No touched line is a heading.
  none,

  /// Touched lines mix heading levels or mix heading and non-heading lines.
  indeterminate,

  /// Every touched line is a level 1 heading.
  h1,

  /// Every touched line is a level 2 heading.
  h2,

  /// Every touched line is a level 3 heading.
  h3,

  /// Every touched line is a level 4 heading.
  h4,

  /// Every touched line is a level 5 heading.
  h5,

  /// Every touched line is a level 6 heading.
  h6;

  /// The common heading level (1–6), or null for [none] and [indeterminate].
  int? get level => switch (this) {
    LdMarkdownHeadingState.h1 => 1,
    LdMarkdownHeadingState.h2 => 2,
    LdMarkdownHeadingState.h3 => 3,
    LdMarkdownHeadingState.h4 => 4,
    LdMarkdownHeadingState.h5 => 5,
    LdMarkdownHeadingState.h6 => 6,
    LdMarkdownHeadingState.none || LdMarkdownHeadingState.indeterminate => null,
  };

  /// Whether a common heading level is active.
  bool get isHeading => level != null;

  /// Returns the state for a heading [level], or [none] when [level] is null.
  static LdMarkdownHeadingState fromLevel(int? level) => switch (level) {
    1 => LdMarkdownHeadingState.h1,
    2 => LdMarkdownHeadingState.h2,
    3 => LdMarkdownHeadingState.h3,
    4 => LdMarkdownHeadingState.h4,
    5 => LdMarkdownHeadingState.h5,
    6 => LdMarkdownHeadingState.h6,
    _ => LdMarkdownHeadingState.none,
  };
}

/// Active Markdown formatting reported for the current selection or caret in
/// an [LdMarkdownEditingController].
///
/// Inline flags are derived from the Markdown surrounding the selection or
/// caret. Block flags are active only when every line touched by the selection
/// carries that structure. Content inside fenced code blocks is treated as
/// source and does not report inline or non-code block formatting.
@immutable
class LdMarkdownFormatState {
  const LdMarkdownFormatState({
    this.bold = false,
    this.italic = false,
    this.strikethrough = false,
    this.inlineCode = false,
    this.bulletList = false,
    this.orderedList = false,
    this.taskList = false,
    this.blockquote = false,
    this.codeBlock = false,
    this.heading = LdMarkdownHeadingState.none,
  });

  /// Whether bold formatting is active.
  final bool bold;

  /// Whether italic formatting is active.
  final bool italic;

  /// Whether strikethrough formatting is active.
  final bool strikethrough;

  /// Whether inline code formatting is active.
  final bool inlineCode;

  /// Whether every touched line is a bullet list item.
  final bool bulletList;

  /// Whether every touched line is an ordered list item.
  final bool orderedList;

  /// Whether every touched line is a task list item.
  final bool taskList;

  /// Whether every touched line is a blockquote.
  final bool blockquote;

  /// Whether every touched line is inside a fenced code block.
  final bool codeBlock;

  /// The heading state for the touched lines.
  final LdMarkdownHeadingState heading;

  /// Returns whether the inline [format] is active.
  bool isInlineActive(LdMarkdownInlineFormat format) => switch (format) {
    LdMarkdownInlineFormat.bold => bold,
    LdMarkdownInlineFormat.italic => italic,
    LdMarkdownInlineFormat.strikethrough => strikethrough,
    LdMarkdownInlineFormat.inlineCode => inlineCode,
  };

  /// Returns whether the block [format] is active.
  bool isBlockActive(LdMarkdownBlockFormat format) => switch (format) {
    LdMarkdownBlockFormat.bulletList => bulletList,
    LdMarkdownBlockFormat.orderedList => orderedList,
    LdMarkdownBlockFormat.taskList => taskList,
    LdMarkdownBlockFormat.blockquote => blockquote,
    LdMarkdownBlockFormat.codeBlock => codeBlock,
  };

  /// The set of inline formats that are currently active.
  Set<LdMarkdownInlineFormat> get activeInlineFormats => {
    if (bold) LdMarkdownInlineFormat.bold,
    if (italic) LdMarkdownInlineFormat.italic,
    if (strikethrough) LdMarkdownInlineFormat.strikethrough,
    if (inlineCode) LdMarkdownInlineFormat.inlineCode,
  };

  /// The set of block formats that are currently active.
  Set<LdMarkdownBlockFormat> get activeBlockFormats => {
    if (bulletList) LdMarkdownBlockFormat.bulletList,
    if (orderedList) LdMarkdownBlockFormat.orderedList,
    if (taskList) LdMarkdownBlockFormat.taskList,
    if (blockquote) LdMarkdownBlockFormat.blockquote,
    if (codeBlock) LdMarkdownBlockFormat.codeBlock,
  };

  /// The common heading level (1–6), or null for [LdMarkdownHeadingState.none]
  /// and [LdMarkdownHeadingState.indeterminate].
  int? get headingLevel => heading.level;

  /// Whether a common heading level is active.
  bool get hasHeading => heading.isHeading;

  /// Whether the touched lines mix heading levels or heading/non-heading lines.
  bool get headingIndeterminate =>
      heading == LdMarkdownHeadingState.indeterminate;

  @override
  bool operator ==(Object other) {
    return other is LdMarkdownFormatState &&
        other.bold == bold &&
        other.italic == italic &&
        other.strikethrough == strikethrough &&
        other.inlineCode == inlineCode &&
        other.bulletList == bulletList &&
        other.orderedList == orderedList &&
        other.taskList == taskList &&
        other.blockquote == blockquote &&
        other.codeBlock == codeBlock &&
        other.heading == heading;
  }

  @override
  int get hashCode => Object.hash(
    bold,
    italic,
    strikethrough,
    inlineCode,
    bulletList,
    orderedList,
    taskList,
    blockquote,
    codeBlock,
    heading,
  );

  @override
  String toString() {
    return 'LdMarkdownFormatState(bold: $bold, italic: $italic, '
        'strikethrough: $strikethrough, inlineCode: $inlineCode, '
        'bulletList: $bulletList, orderedList: $orderedList, '
        'taskList: $taskList, blockquote: $blockquote, '
        'codeBlock: $codeBlock, heading: ${heading.name})';
  }
}
