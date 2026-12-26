part of 'markdown_editing_controller.dart';

/// A parsed inline formatting span within a single line of Markdown source.
class _InlineSpanRange {
  const _InlineSpanRange({
    required this.format,
    required this.markerChar,
    required this.markerLength,
    required this.openStart,
    required this.openEnd,
    required this.closeStart,
    required this.closeEnd,
  });

  final LdMarkdownInlineFormat format;
  final String markerChar;
  final int markerLength;
  final int openStart;
  final int openEnd;
  final int closeStart;
  final int closeEnd;

  int get contentStart => openEnd;
  int get contentEnd => closeStart;
  int get fullStart => openStart;
  int get fullEnd => closeEnd;

  _InlineSpanRange shifted(int delta) {
    if (delta == 0) return this;
    return _InlineSpanRange(
      format: format,
      markerChar: markerChar,
      markerLength: markerLength,
      openStart: openStart + delta,
      openEnd: openEnd + delta,
      closeStart: closeStart + delta,
      closeEnd: closeEnd + delta,
    );
  }
}

class _OpenInlineDelimiter {
  const _OpenInlineDelimiter({
    required this.char,
    required this.format,
    required this.markerLength,
    required this.start,
  });

  final String char;
  final LdMarkdownInlineFormat format;
  final int markerLength;
  final int start;
}

class _TextEdit {
  const _TextEdit(this.start, this.end, this.replacement);

  final int start;
  final int end;
  final String replacement;
}

class _EmptyInlineSpan {
  const _EmptyInlineSpan({
    required this.formats,
    required this.markerChar,
    required this.markerLength,
    required this.openStart,
    required this.openEnd,
    required this.closeStart,
    required this.closeEnd,
  });

  final Set<LdMarkdownInlineFormat> formats;
  final String markerChar;
  final int markerLength;
  final int openStart;
  final int openEnd;
  final int closeStart;
  final int closeEnd;
}

final RegExp _markdownWordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _isMarkdownWhitespace(String? char) => char == null || char.trim().isEmpty;

/// Parses inline Markdown formatting spans in [text] with offsets relative to
/// [text].
///
/// The parser is intentionally lightweight and token-aware: escaped markers and
/// markers inside inline code spans are ignored, runs are decomposed into
/// nested markers (for example `***text***` becomes a bold span wrapping an
/// italic span), and delimiter runs must be adjacent to non-whitespace content
/// to open or close a span. Spans may cross line breaks, so callers can pass
/// either a single line or a whole document.
List<_InlineSpanRange> _parseMarkdownInlineSpans(String text) {
  final spans = <_InlineSpanRange>[];
  final stack = <_OpenInlineDelimiter>[];
  final length = text.length;
  var i = 0;

  void pushOpenRun(String char, int runStart, int runLength) {
    if (char == '~') {
      var remaining = runLength;
      var pos = runStart;
      while (remaining >= 2) {
        stack.add(
          _OpenInlineDelimiter(
            char: '~',
            format: LdMarkdownInlineFormat.strikethrough,
            markerLength: 2,
            start: pos,
          ),
        );
        pos += 2;
        remaining -= 2;
      }
      return;
    }

    var remaining = runLength;
    var pos = runStart;
    while (remaining > 0) {
      final markerLength = remaining == 1 ? 1 : 2;
      stack.add(
        _OpenInlineDelimiter(
          char: char,
          format: markerLength == 2
              ? LdMarkdownInlineFormat.bold
              : LdMarkdownInlineFormat.italic,
          markerLength: markerLength,
          start: pos,
        ),
      );
      pos += markerLength;
      remaining -= markerLength;
    }
  }

  while (i < length) {
    final char = text[i];

    // Backslash escapes the next character.
    if (char == '\\') {
      i += i + 1 < length ? 2 : 1;
      continue;
    }

    // Inline code spans take precedence over markers inside them.
    if (char == '`') {
      var end = i;
      while (end < length && text[end] == '`') {
        end++;
      }
      final runLength = end - i;
      var search = end;
      int? closeStart;
      while (search < length) {
        if (text[search] == '`') {
          var closeEnd = search;
          while (closeEnd < length && text[closeEnd] == '`') {
            closeEnd++;
          }
          if (closeEnd - search == runLength) {
            closeStart = search;
            break;
          }
          search = closeEnd;
        } else {
          search++;
        }
      }
      if (closeStart != null) {
        spans.add(
          _InlineSpanRange(
            format: LdMarkdownInlineFormat.inlineCode,
            markerChar: '`',
            markerLength: runLength,
            openStart: i,
            openEnd: i + runLength,
            closeStart: closeStart,
            closeEnd: closeStart + runLength,
          ),
        );
        i = closeStart + runLength;
      } else {
        i = end;
      }
      continue;
    }

    if (char == '*' || char == '_' || char == '~') {
      var end = i;
      while (end < length && text[end] == char) {
        end++;
      }
      final runLength = end - i;
      final prev = i > 0 ? text[i - 1] : null;
      final next = end < length ? text[end] : null;
      var canOpen = next != null && !_isMarkdownWhitespace(next);
      var canClose = prev != null && !_isMarkdownWhitespace(prev);

      if (char == '_' &&
          prev != null &&
          next != null &&
          _markdownWordChar.hasMatch(prev) &&
          _markdownWordChar.hasMatch(next)) {
        canOpen = false;
        canClose = false;
      }

      if (char == '~' && runLength < 2) {
        i = end;
        continue;
      }

      var closeCursor = i;
      var remaining = runLength;

      if (canClose) {
        while (remaining > 0 && stack.isNotEmpty && stack.last.char == char) {
          final open = stack.last;
          if (remaining < open.markerLength) break;
          stack.removeLast();
          spans.add(
            _InlineSpanRange(
              format: open.format,
              markerChar: char,
              markerLength: open.markerLength,
              openStart: open.start,
              openEnd: open.start + open.markerLength,
              closeStart: closeCursor,
              closeEnd: closeCursor + open.markerLength,
            ),
          );
          closeCursor += open.markerLength;
          remaining -= open.markerLength;
        }
      }

      if (remaining > 0 && canOpen) {
        pushOpenRun(char, closeCursor, remaining);
      }

      i = end;
      continue;
    }

    i++;
  }

  return spans;
}

/// Parses inline spans across paragraph blocks of [text], with document
/// offsets.
///
/// Spans may cross a single line break, but parsing resets at blank lines and
/// fenced code blocks are excluded from inline parsing so fence markers are
/// never mistaken for inline code or emphasis delimiters.
List<_InlineSpanRange> _parseMarkdownInlineSpansInDocument(
  String text, {
  bool includeFencedContent = false,
}) {
  if (text.isEmpty) return const [];
  final blocks = _markdownFencedCodeBlocks(text);
  final fences = [for (final block in blocks) block.range];
  final result = <_InlineSpanRange>[];
  final lines = text.split('\n');
  var lineStart = 0;
  int? segmentStart;
  var segmentEnd = 0;

  void flushSegment() {
    final start = segmentStart;
    if (start == null) return;
    segmentStart = null;
    final segment = text.substring(start, segmentEnd);
    for (final span in _parseMarkdownInlineSpans(segment)) {
      result.add(span.shifted(start));
    }
  }

  for (final line in lines) {
    final start = lineStart;
    final end = start + line.length;
    lineStart = end + 1;
    final isBlank = line.trim().isEmpty;
    final inFence = _lineIntersectsFence(start, end, fences);
    final isFenceContentLine =
        includeFencedContent && _lineInsideFenceContent(start, end, blocks);
    if (isBlank || (inFence && !isFenceContentLine)) {
      flushSegment();
      continue;
    }
    segmentStart ??= start;
    segmentEnd = end;
  }
  flushSegment();
  return result;
}

bool _lineIntersectsFence(int start, int end, List<TextRange> fences) {
  for (final fence in fences) {
    if (start >= fence.start && end <= fence.end) return true;
  }
  return false;
}

bool _lineInsideFenceContent(
  int start,
  int end,
  List<({TextRange range, TextRange content})> blocks,
) {
  for (final block in blocks) {
    if (start >= block.content.start && end <= block.content.end) return true;
  }
  return false;
}

bool _spanOverlapsFence(_InlineSpanRange span, List<TextRange> fences) {
  for (final fence in fences) {
    if (span.openStart < fence.end && span.closeEnd > fence.start) {
      return true;
    }
  }
  return false;
}

bool _selectionInsideFence(int start, int end, List<TextRange> fences) {
  for (final fence in fences) {
    if (start >= fence.start && end <= fence.end) return true;
  }
  return false;
}

/// Finds an empty delimiter pair centered on [caret] in [line].
///
/// Empty delimiter pairs are inserted by collapsed-caret toggles (for example
/// `****` with the caret between the two `**` markers). Returns `null` when the
/// caret is not centered inside an empty marker pair or when the caret lies
/// inside a real span's marker region.
_EmptyInlineSpan? _emptyInlineSpanAtCaret(
  String line,
  int caret,
  List<_InlineSpanRange> lineSpans,
) {
  if (caret <= 0 || caret >= line.length) return null;
  final char = line[caret - 1];
  if (line[caret] != char) return null;
  if (char != '*' && char != '_' && char != '~' && char != '`') return null;

  var left = caret;
  while (left > 0 && line[left - 1] == char) {
    left--;
  }
  var right = caret;
  while (right < line.length && line[right] == char) {
    right++;
  }
  final leftCount = caret - left;
  final rightCount = right - caret;
  if (leftCount == 0 || leftCount != rightCount) return null;

  // Do not interpret a caret placed inside an actual span's markers (for
  // example between the two opening `*` characters of `**bold**`) as an empty
  // marker pair.
  for (final span in lineSpans) {
    if (span.markerChar != char) continue;
    final insideOpen = caret > span.openStart && caret < span.openEnd;
    final insideClose = caret > span.closeStart && caret < span.closeEnd;
    if (insideOpen || insideClose) return null;
  }

  late final Set<LdMarkdownInlineFormat> formats;
  late final int markerLength;

  if (char == '*' || char == '_') {
    switch (leftCount) {
      case 1:
        formats = {LdMarkdownInlineFormat.italic};
        markerLength = 1;
      case 2:
        formats = {LdMarkdownInlineFormat.bold};
        markerLength = 2;
      case 3:
        formats = {LdMarkdownInlineFormat.bold, LdMarkdownInlineFormat.italic};
        markerLength = 3;
      default:
        return null;
    }
  } else if (char == '~') {
    if (leftCount != 2) return null;
    formats = {LdMarkdownInlineFormat.strikethrough};
    markerLength = 2;
  } else {
    formats = {LdMarkdownInlineFormat.inlineCode};
    markerLength = leftCount;
  }

  return _EmptyInlineSpan(
    formats: formats,
    markerChar: char,
    markerLength: markerLength,
    openStart: left,
    openEnd: caret,
    closeStart: caret,
    closeEnd: right,
  );
}

String _markerForEmptyFormats(
  String char,
  Set<LdMarkdownInlineFormat> formats,
) {
  if (char == '`') {
    return formats.contains(LdMarkdownInlineFormat.inlineCode) ? '`' : '';
  }
  if (char == '~') {
    return formats.contains(LdMarkdownInlineFormat.strikethrough) ? '~~' : '';
  }
  final bold = formats.contains(LdMarkdownInlineFormat.bold);
  final italic = formats.contains(LdMarkdownInlineFormat.italic);
  if (bold && italic) return '$char$char$char';
  if (bold) return '$char$char';
  if (italic) return char;
  return '';
}

/// Finds fenced code blocks in [text], pairing each full range (including the
/// fence lines) with its content range (excluding the delimiter lines).
List<({TextRange range, TextRange content})> _markdownFencedCodeBlocks(
  String text,
) {
  if (text.isEmpty) return const [];
  final blocks = <({TextRange range, TextRange content})>[];
  final lines = text.split('\n');
  var offset = 0;
  String? fenceChar;
  var fenceLength = 0;
  int? fenceStart;
  int? contentStart;

  for (final line in lines) {
    final lineStart = offset;
    final lineEnd = offset + line.length;

    if (fenceChar == null) {
      final match = RegExp(r'^[ ]{0,3}(`{3,}|~{3,})').firstMatch(line);
      if (match != null) {
        final run = match.group(1)!;
        final char = run[0];
        final rest = line.substring(match.end);
        final isBacktickRunWithBackticksInInfo =
            char == '`' && rest.contains('`');
        if (!isBacktickRunWithBackticksInInfo) {
          fenceChar = char;
          fenceLength = run.length;
          fenceStart = lineStart;
          contentStart = lineEnd + 1;
        }
      }
    } else {
      final closePattern = RegExp(
        '^[ ]{0,3}${RegExp.escape(fenceChar)}{$fenceLength,}\\s*\$',
      );
      if (closePattern.hasMatch(line)) {
        final start = contentStart!.clamp(0, lineStart).toInt();
        blocks.add((
          range: TextRange(start: fenceStart!, end: lineEnd),
          content: TextRange(start: start, end: lineStart),
        ));
        fenceChar = null;
        fenceLength = 0;
        fenceStart = null;
        contentStart = null;
      }
    }

    offset = lineEnd + 1;
  }

  if (fenceChar != null && fenceStart != null && contentStart != null) {
    final start = contentStart.clamp(0, text.length).toInt();
    blocks.add((
      range: TextRange(start: fenceStart, end: text.length),
      content: TextRange(start: start, end: text.length),
    ));
  }

  return blocks;
}

/// Finds fenced code block ranges in [text], including the fence lines.
List<TextRange> _markdownFencedCodeRanges(String text) => [
  for (final block in _markdownFencedCodeBlocks(text)) block.range,
];

bool _isInFencedCode(int offset, List<TextRange> fences) {
  for (final range in fences) {
    if (offset >= range.start && offset <= range.end) return true;
  }
  return false;
}

String _applyTextEdits(String source, List<_TextEdit> edits) {
  if (edits.isEmpty) return source;
  final sorted = [...edits]..sort((a, b) => b.start.compareTo(a.start));
  var result = source;
  for (final edit in sorted) {
    result = result.replaceRange(edit.start, edit.end, edit.replacement);
  }
  return result;
}

int _mapOffsetThroughEdits(int offset, List<_TextEdit> edits) {
  if (edits.isEmpty) return offset;
  final sorted = [...edits]..sort((a, b) => a.start.compareTo(b.start));
  var delta = 0;
  for (final edit in sorted) {
    if (offset >= edit.end) {
      delta += edit.replacement.length - (edit.end - edit.start);
    } else if (offset > edit.start) {
      return edit.start + delta;
    } else {
      break;
    }
  }
  return offset + delta;
}
