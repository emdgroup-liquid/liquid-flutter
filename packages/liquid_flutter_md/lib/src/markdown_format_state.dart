import 'package:material_ui/material_ui.dart';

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

/// Active Markdown formatting reported for the current selection or caret in
/// an [LdMarkdownEditingController].
///
/// Inline flags are derived from the Markdown surrounding the selection or
/// caret. Content inside fenced code blocks is treated as source and does not
/// report active Markdown formatting.
@immutable
class LdMarkdownFormatState {
  const LdMarkdownFormatState({
    this.bold = false,
    this.italic = false,
    this.strikethrough = false,
    this.inlineCode = false,
  });

  /// Whether bold formatting is active.
  final bool bold;

  /// Whether italic formatting is active.
  final bool italic;

  /// Whether strikethrough formatting is active.
  final bool strikethrough;

  /// Whether inline code formatting is active.
  final bool inlineCode;

  /// Returns whether the inline [format] is active.
  bool isInlineActive(LdMarkdownInlineFormat format) => switch (format) {
    LdMarkdownInlineFormat.bold => bold,
    LdMarkdownInlineFormat.italic => italic,
    LdMarkdownInlineFormat.strikethrough => strikethrough,
    LdMarkdownInlineFormat.inlineCode => inlineCode,
  };

  /// The set of inline formats that are currently active.
  Set<LdMarkdownInlineFormat> get activeInlineFormats => {
    if (bold) LdMarkdownInlineFormat.bold,
    if (italic) LdMarkdownInlineFormat.italic,
    if (strikethrough) LdMarkdownInlineFormat.strikethrough,
    if (inlineCode) LdMarkdownInlineFormat.inlineCode,
  };

  @override
  bool operator ==(Object other) {
    return other is LdMarkdownFormatState &&
        other.bold == bold &&
        other.italic == italic &&
        other.strikethrough == strikethrough &&
        other.inlineCode == inlineCode;
  }

  @override
  int get hashCode => Object.hash(bold, italic, strikethrough, inlineCode);

  @override
  String toString() {
    return 'LdMarkdownFormatState(bold: $bold, italic: $italic, '
        'strikethrough: $strikethrough, inlineCode: $inlineCode)';
  }
}
