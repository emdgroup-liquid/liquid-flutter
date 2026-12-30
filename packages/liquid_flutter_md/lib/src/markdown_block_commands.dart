part of 'markdown_editing_controller.dart';

// ---------------------------------------------------------------------------
// Block command infrastructure
// ---------------------------------------------------------------------------

class _DocumentLine {
  const _DocumentLine({
    required this.start,
    required this.end,
    required this.text,
  });

  final int start;
  final int end;
  final String text;
}

List<_DocumentLine> _splitDocumentLines(String source) {
  final rawLines = source.split('\n');
  final lines = <_DocumentLine>[];
  var offset = 0;
  for (var i = 0; i < rawLines.length; i++) {
    final line = rawLines[i];
    lines.add(
      _DocumentLine(start: offset, end: offset + line.length, text: line),
    );
    offset += line.length + 1;
  }
  return lines;
}

int _lineIndexAtOffset(List<_DocumentLine> lines, int offset) {
  for (var i = 0; i < lines.length; i++) {
    if (offset <= lines[i].end) return i;
  }
  return lines.length - 1;
}

({List<_DocumentLine> lines, int firstIndex, int lastIndex})
_touchedDocumentLines(String source, TextSelection selection) {
  final lines = _splitDocumentLines(source);
  final first = _lineIndexAtOffset(lines, selection.start);
  final probe = selection.isCollapsed
      ? selection.start
      : (selection.end - 1).clamp(0, source.length);
  final last = _lineIndexAtOffset(lines, probe);
  return (lines: lines, firstIndex: first, lastIndex: last);
}

class _ParsedHeading {
  const _ParsedHeading({
    required this.level,
    required this.content,
    required this.contentStart,
  });

  final int level;
  final String content;
  final int contentStart;
}

final RegExp _blockHeadingLine = RegExp(r'^( {0,3})(#{1,6})(?!#)[ \t]*(.*)$');

_ParsedHeading? _parseHeadingLine(String line) {
  final match = _blockHeadingLine.firstMatch(line);
  if (match == null) return null;
  final content = match.group(3)!;
  return _ParsedHeading(
    level: match.group(2)!.length,
    content: content,
    contentStart: line.length - content.length,
  );
}

class _ParsedListLine {
  const _ParsedListLine({
    required this.indent,
    required this.marker,
    required this.content,
    required this.contentStart,
  });

  final String indent;
  final String marker;
  final String content;
  final int contentStart;
}

final RegExp _blockTaskLine = RegExp(r'^(\s*)([-*+]) \[[ xX]\][ \t]?(.*)$');
final RegExp _blockBulletLine = RegExp(r'^(\s*)([-*+])[ \t]+(.*)$');
final RegExp _blockOrderedLine = RegExp(r'^(\s*)(\d+)\.[ \t]+(.*)$');
final RegExp _blockQuoteLine = RegExp(r'^(> ?)(.*)$');

_ParsedListLine? _parseTaskLine(String line) {
  final match = _blockTaskLine.firstMatch(line);
  if (match == null) return null;
  final content = match.group(3)!;
  return _ParsedListLine(
    indent: match.group(1)!,
    marker: '${match.group(2)!} [ ] ',
    content: content,
    contentStart: line.length - content.length,
  );
}

_ParsedListLine? _parseBulletLine(String line) {
  if (_blockTaskLine.hasMatch(line)) return null;
  final match = _blockBulletLine.firstMatch(line);
  if (match == null) return null;
  final content = match.group(3)!;
  return _ParsedListLine(
    indent: match.group(1)!,
    marker: '${match.group(2)!} ',
    content: content,
    contentStart: line.length - content.length,
  );
}

_ParsedListLine? _parseOrderedLine(String line) {
  final match = _blockOrderedLine.firstMatch(line);
  if (match == null) return null;
  final content = match.group(3)!;
  return _ParsedListLine(
    indent: match.group(1)!,
    marker: '${match.group(2)!}. ',
    content: content,
    contentStart: line.length - content.length,
  );
}

({String content, int contentStart})? _parseBlockquoteLine(String line) {
  final match = _blockQuoteLine.firstMatch(line);
  if (match == null) return null;
  final content = match.group(2)!;
  return (content: content, contentStart: line.length - content.length);
}

({String indent, String content}) _stripBlockStructure(String line) {
  var remaining = line;
  var indent = '';
  var changed = true;
  while (changed && remaining.isNotEmpty) {
    changed = false;

    final heading = _parseHeadingLine(remaining);
    if (heading != null) {
      remaining = heading.content;
      changed = true;
      continue;
    }

    final quote = _parseBlockquoteLine(remaining);
    if (quote != null) {
      remaining = quote.content;
      changed = true;
      continue;
    }

    final task = _parseTaskLine(remaining);
    if (task != null) {
      if (indent.isEmpty) indent = task.indent;
      remaining = task.content;
      changed = true;
      continue;
    }

    final ordered = _parseOrderedLine(remaining);
    if (ordered != null) {
      if (indent.isEmpty) indent = ordered.indent;
      remaining = ordered.content;
      changed = true;
      continue;
    }

    final bullet = _parseBulletLine(remaining);
    if (bullet != null) {
      if (indent.isEmpty) indent = bullet.indent;
      remaining = bullet.content;
      changed = true;
      continue;
    }
  }

  if (indent.isEmpty) {
    final match = RegExp(r'^(\s*)(.*)$').firstMatch(remaining)!;
    if (match.group(1)!.isNotEmpty) {
      indent = match.group(1)!;
      remaining = match.group(2)!;
    }
  }

  return (indent: indent, content: remaining);
}

bool _lineInFences(_DocumentLine line, List<TextRange> fences) {
  for (final range in fences) {
    if (line.start >= range.start && line.end <= range.end) return true;
  }
  return false;
}

bool _lineIsBulletList(String line) =>
    !_blockTaskLine.hasMatch(line) && _blockBulletLine.hasMatch(line);
bool _lineIsOrderedList(String line) => _blockOrderedLine.hasMatch(line);
bool _lineIsTaskList(String line) => _blockTaskLine.hasMatch(line);
bool _lineIsBlockquote(String line) => _blockQuoteLine.hasMatch(line);

LdMarkdownHeadingState _resolveHeadingState(Iterable<int?> levels) {
  final distinct = <int?>{};
  for (final level in levels) {
    distinct.add(level);
    if (distinct.length > 1) return LdMarkdownHeadingState.indeterminate;
  }
  if (distinct.isEmpty) return LdMarkdownHeadingState.none;
  return LdMarkdownHeadingState.fromLevel(distinct.first);
}

({
  bool bulletList,
  bool orderedList,
  bool taskList,
  bool blockquote,
  bool codeBlock,
  LdMarkdownHeadingState heading,
})
_computeBlockFormatSnapshot(
  String source,
  TextSelection selection,
  List<TextRange> fences,
) {
  final touched = _touchedDocumentLines(source, selection);
  var allBullet = true;
  var allOrdered = true;
  var allTask = true;
  var allQuote = true;
  var allInFence = true;
  final headingLevels = <int?>[];

  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    final line = touched.lines[i];
    final inFence = _lineInFences(line, fences);
    if (!inFence) allInFence = false;

    if (inFence) {
      allBullet = false;
      allOrdered = false;
      allTask = false;
      allQuote = false;
      headingLevels.add(null);
      continue;
    }

    final text = line.text;
    if (!_lineIsBulletList(text)) allBullet = false;
    if (!_lineIsOrderedList(text)) allOrdered = false;
    if (!_lineIsTaskList(text)) allTask = false;
    if (!_lineIsBlockquote(text)) allQuote = false;
    headingLevels.add(_parseHeadingLine(text)?.level);
  }

  return (
    bulletList: allBullet,
    orderedList: allOrdered,
    taskList: allTask,
    blockquote: allQuote,
    codeBlock: allInFence,
    heading: _resolveHeadingState(headingLevels),
  );
}

void _applyLinePrefixEdits(
  LdMarkdownEditingController controller,
  List<_TextEdit> edits,
) {
  if (edits.isEmpty) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final newText = _applyTextEdits(source, edits);
  if (newText == source) return;
  controller._applyProgrammaticValue(
    TextEditingValue(
      text: newText,
      selection: TextSelection(
        baseOffset: _mapOffsetThroughEdits(selection.baseOffset, edits),
        extentOffset: _mapOffsetThroughEdits(selection.extentOffset, edits),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
    ),
  );
}

/// Replaces the whole document with [newLines], mapping selection offsets from
/// [oldLines] through [newIndexForOld] (a null entry marks a removed line).
void _applyLineListTransform(
  LdMarkdownEditingController controller, {
  required List<_DocumentLine> oldLines,
  required List<String> newLines,
  required List<int?> newIndexForOld,
}) {
  final source = controller.text;
  final selection = controller.value.selection;
  final newText = newLines.join('\n');
  if (newText == source) return;

  final newStarts = <int>[];
  var offset = 0;
  for (final line in newLines) {
    newStarts.add(offset);
    offset += line.length + 1;
  }

  int mapOffset(int oldOffset) {
    final oldIndex = _lineIndexAtOffset(oldLines, oldOffset);
    final oldLine = oldLines[oldIndex];
    final column = (oldOffset - oldLine.start).clamp(0, oldLine.text.length);
    final mappedIndex = newIndexForOld[oldIndex];
    if (mappedIndex != null) {
      return newStarts[mappedIndex] + column;
    }

    for (var i = oldIndex + 1; i < oldLines.length; i++) {
      final next = newIndexForOld[i];
      if (next != null) return newStarts[next];
    }
    for (var i = oldIndex - 1; i >= 0; i--) {
      final previous = newIndexForOld[i];
      if (previous != null) {
        return newStarts[previous] + newLines[previous].length;
      }
    }
    return 0;
  }

  controller._applyProgrammaticValue(
    TextEditingValue(
      text: newText,
      selection: TextSelection(
        baseOffset: mapOffset(selection.baseOffset),
        extentOffset: mapOffset(selection.extentOffset),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
    ),
  );
}

enum _ListBlockKind { bullet, ordered, task }

void _toggleListBlock(
  LdMarkdownEditingController controller,
  _ListBlockKind kind,
) {
  if (!controller._canRunCommand()) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final touched = _touchedDocumentLines(source, selection);

  bool lineHasKind(String line) => switch (kind) {
    _ListBlockKind.bullet => _lineIsBulletList(line),
    _ListBlockKind.ordered => _lineIsOrderedList(line),
    _ListBlockKind.task => _lineIsTaskList(line),
  };

  var allActive = true;
  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    if (!lineHasKind(touched.lines[i].text)) {
      allActive = false;
      break;
    }
  }

  final edits = <_TextEdit>[];
  final orderedCounters = <String, int>{};

  if (!allActive && kind == _ListBlockKind.ordered && touched.firstIndex > 0) {
    final firstLine = touched.lines[touched.firstIndex];
    final firstIndent = _stripBlockStructure(firstLine.text).indent;
    final previous = _parseOrderedLine(
      touched.lines[touched.firstIndex - 1].text,
    );
    if (previous != null && previous.indent == firstIndent) {
      final previousNumber = int.tryParse(
        previous.marker.substring(0, previous.marker.length - 2),
      );
      if (previousNumber != null && previousNumber > 0) {
        orderedCounters[firstIndent] = previousNumber;
      }
    }
  }

  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    final line = touched.lines[i];
    final lineText = line.text;
    String content;
    String newPrefix;
    int oldPrefixLength;

    if (allActive) {
      final parsed = switch (kind) {
        _ListBlockKind.bullet => _parseBulletLine(lineText)!,
        _ListBlockKind.ordered => _parseOrderedLine(lineText)!,
        _ListBlockKind.task => _parseTaskLine(lineText)!,
      };
      content = parsed.content;
      oldPrefixLength = parsed.contentStart;
      newPrefix = parsed.indent;
    } else {
      final stripped = _stripBlockStructure(lineText);
      final indent = stripped.indent;
      content = stripped.content;
      oldPrefixLength = lineText.length - content.length;
      newPrefix = switch (kind) {
        _ListBlockKind.bullet => '$indent- ',
        _ListBlockKind.ordered => () {
          final next = (orderedCounters[indent] ?? 0) + 1;
          orderedCounters[indent] = next;
          return '$indent$next. ';
        }(),
        _ListBlockKind.task => '$indent- [ ] ',
      };
    }

    final newLine = '$newPrefix$content';
    if (newLine == lineText) continue;
    edits.add(_TextEdit(line.start, line.start + oldPrefixLength, newPrefix));
  }

  _applyLinePrefixEdits(controller, edits);
}

void _toggleBlockquoteBlock(LdMarkdownEditingController controller) {
  if (!controller._canRunCommand()) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final touched = _touchedDocumentLines(source, selection);

  var allActive = true;
  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    if (!_lineIsBlockquote(touched.lines[i].text)) {
      allActive = false;
      break;
    }
  }

  final edits = <_TextEdit>[];
  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    final line = touched.lines[i];
    final lineText = line.text;
    if (allActive) {
      final parsed = _parseBlockquoteLine(lineText)!;
      final oldPrefixLength = parsed.contentStart;
      if (oldPrefixLength == 0) continue;
      edits.add(_TextEdit(line.start, line.start + oldPrefixLength, ''));
    } else {
      if (_lineIsBlockquote(lineText)) continue;
      edits.add(_TextEdit(line.start, line.start, '> '));
    }
  }

  _applyLinePrefixEdits(controller, edits);
}

void _toggleCodeBlockCommand(LdMarkdownEditingController controller) {
  if (!controller._canRunCommand()) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final lines = _splitDocumentLines(source);
  final touched = _touchedDocumentLines(source, selection);
  final fences = _markdownFencedCodeRanges(source);

  var anyInFence = false;
  var allInFence = true;
  for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
    final line = touched.lines[i];
    if (_lineInFences(line, fences)) {
      anyInFence = true;
    } else {
      allInFence = false;
    }
  }

  TextRange? enclosingFence;
  if (allInFence) {
    final firstLine = lines[touched.firstIndex];
    final lastLine = lines[touched.lastIndex];
    for (final range in fences) {
      if (firstLine.start >= range.start && lastLine.end <= range.end) {
        enclosingFence = range;
        break;
      }
    }
  }

  // Touched lines that only partially overlap existing fences (for example
  // starting in plain text and ending inside a fence, or spanning across a
  // fence) cannot be wrapped or unwrapped without re-pairing the existing
  // fences. Leave the document untouched rather than corrupting its structure.
  if (anyInFence && enclosingFence == null) return;

  if (enclosingFence != null) {
    final openIndex = _lineIndexAtOffset(lines, enclosingFence.start);
    final openText = lines[openIndex].text;
    final openMatch = RegExp(r'^[ ]{0,3}(`{3,}|~{3,})').firstMatch(openText);
    if (openMatch == null) return;
    final fenceRun = openMatch.group(1)!;
    final fenceChar = fenceRun[0];
    final fenceLength = fenceRun.length;
    final closePattern = RegExp(
      '^[ ]{0,3}${RegExp.escape(fenceChar)}{$fenceLength,}\\s*\$',
    );
    final endIndex = _lineIndexAtOffset(lines, enclosingFence.end);
    final hasClosingFence =
        endIndex > openIndex && closePattern.hasMatch(lines[endIndex].text);

    final removed = <int>{openIndex};
    if (hasClosingFence) removed.add(endIndex);

    final newLines = <String>[];
    final newIndexForOld = List<int?>.filled(lines.length, null);
    for (var i = 0; i < lines.length; i++) {
      if (removed.contains(i)) continue;
      newIndexForOld[i] = newLines.length;
      newLines.add(lines[i].text);
    }
    _applyLineListTransform(
      controller,
      oldLines: lines,
      newLines: newLines,
      newIndexForOld: newIndexForOld,
    );
    return;
  }

  final newLines = <String>[];
  final newIndexForOld = List<int?>.filled(lines.length, null);
  for (var i = 0; i < lines.length; i++) {
    if (i == touched.firstIndex) newLines.add('```');
    newIndexForOld[i] = newLines.length;
    newLines.add(lines[i].text);
    if (i == touched.lastIndex) newLines.add('```');
  }
  _applyLineListTransform(
    controller,
    oldLines: lines,
    newLines: newLines,
    newIndexForOld: newIndexForOld,
  );
}

// ---------------------------------------------------------------------------
// Insert commands
// ---------------------------------------------------------------------------

void _insertInlineText(LdMarkdownEditingController controller, String text) {
  if (!controller._canRunCommand()) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final newText = source.replaceRange(selection.start, selection.end, text);
  controller._applyProgrammaticValue(
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: selection.start + text.length),
    ),
  );
}

String _blockSeparatorBefore(String before) {
  if (before.isEmpty) return '';
  if (before.endsWith('\n\n')) return '';
  if (before.endsWith('\n')) {
    if (before.length == 1 || before[before.length - 2] == '\n') return '';
    return '\n';
  }
  return '\n\n';
}

String _blockSeparatorAfter(String after) {
  if (after.isEmpty) return '';
  if (after.startsWith('\n\n')) return '';
  if (after.startsWith('\n')) {
    if (after.length == 1) return '';
    return '\n';
  }
  return '\n\n';
}

void _insertBlockText(
  LdMarkdownEditingController controller,
  String block, {
  int? cursorOffsetInBlock,
}) {
  if (!controller._canRunCommand()) return;
  final source = controller.text;
  final selection = controller.value.selection;
  final before = source.substring(0, selection.start);
  final after = source.substring(selection.end);
  final prefix = _blockSeparatorBefore(before);
  final suffix = _blockSeparatorAfter(after);
  final newText = '$before$prefix$block$suffix$after';
  final cursorOffset = (cursorOffsetInBlock ?? block.length).clamp(
    0,
    block.length,
  );
  controller._applyProgrammaticValue(
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: before.length + prefix.length + cursorOffset,
      ),
    ),
  );
}

String _buildGfmTable(int rows, int cols) {
  final header = '|${'  |' * cols}';
  final separator = '|${' --- |' * cols}';
  final lines = <String>[header, separator];
  for (var row = 1; row < rows; row++) {
    lines.add(header);
  }
  return lines.join('\n');
}

void _insertTableCommand(
  LdMarkdownEditingController controller,
  int rows,
  int cols,
) {
  if (rows < 1 || cols < 1) return;
  _insertBlockText(
    controller,
    _buildGfmTable(rows, cols),
    cursorOffsetInBlock: 2,
  );
}

void _insertFootnoteCommand(
  LdMarkdownEditingController controller,
  String label,
) {
  if (!controller._canRunCommand()) return;
  if (!RegExp(r'^[^\]\s]+$').hasMatch(label)) return;

  final source = controller.text;
  if (isFootnoteLabelUsedInSource(source, label)) return;
  final selection = controller.value.selection;
  final reference = '[^$label]';
  final withReference = source.replaceRange(
    selection.start,
    selection.end,
    reference,
  );
  final trimmed = withReference.replaceFirst(RegExp(r'\n+$'), '');
  final definition = '[^$label]: ';
  final newText = trimmed.isEmpty ? definition : '$trimmed\n\n$definition';
  controller._applyProgrammaticValue(
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    ),
  );
}
