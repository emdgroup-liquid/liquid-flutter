import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'markdown_format_state.dart';
import 'markdown_footnote_scanning.dart';
import 'markdown_trigger_scanning.dart';

part 'markdown_inline_spans.dart';
part 'markdown_block_commands.dart';

/// Source character for an unchecked task-list marker (`- [ ]`).
const _uncheckedCheckState = ' ';

/// Source character for a checked task-list marker (`- [x]`).
const _checkedCheckState = 'x';

/// Characters accepted inside a task-list marker: space, `x`, or `X`.
const _checkStateChars = ' xX';

bool _isCheckedCheckState(String checkState) =>
    checkState.toLowerCase() == _checkedCheckState;

bool _isValidCheckState(String checkState) =>
    checkState.length == 1 && _checkStateChars.contains(checkState);

String _toggledCheckState(String checkState) => _isCheckedCheckState(checkState)
    ? _uncheckedCheckState
    : _checkedCheckState;

/// A [TextEditingController] that renders its content as WYSIWYG markdown.
///
/// Unlike the old approach, there is no `isEditing` flag — [WidgetSpan]s
/// (tables, HR, blockquote bars, images, checkboxes) are always rendered
/// because the consuming widget is a [RichText] (backed by [RenderParagraph]),
/// not an [EditableText].  [RenderParagraph] has no strut-height clamping, so
/// [WidgetSpan]s size correctly at all times.
///
/// ## Flat-text invariant
/// The total character count of the emitted [TextSpan] tree always equals
/// [text].length.  Hidden characters (delimiter markers, heading `#` prefix,
/// blockquote `>` marker) are emitted with `fontSize: 0.001 / height: 0.001`.
/// [WidgetSpan]s (hr divider, blockquote bar) each replace exactly one source
/// character via the same hidden-N-1 + WidgetSpan pattern.
///
/// ## Inline gestures
/// [buildTextSpan] intentionally emits no [TextSpan.recognizer]s: Flutter's
/// `RenderEditable` asserts that spans with recognizers are only used on
/// read-only, unobscured text, and focus changes update the span before the
/// `readOnly` flag, which crashes on iOS with semantics enabled. Link and
/// hashtag actions are exposed through [LdMarkdownEditor]'s context menu.
class LdMarkdownEditingController extends TextEditingController {
  LdMarkdownEditingController({
    super.text,
    List<LdTypeaheadTrigger> triggers = const [],
    this.chipBuilder,
  }) : _triggers = List.unmodifiable(triggers);

  List<LdTypeaheadTrigger> _triggers;

  /// Opt-in inline Trigger definitions parsed against the Markdown source.
  ///
  /// Trigger mentions stay part of the canonical flat Markdown text and are
  /// only highlighted by [buildTextSpan]. Empty by default.
  List<LdTypeaheadTrigger> get triggers => _triggers;

  set triggers(List<LdTypeaheadTrigger> value) {
    final next = List<LdTypeaheadTrigger>.unmodifiable(value);
    if (_sameTriggers(_triggers, next)) return;
    _triggers = next;
    notifyListeners();
  }

  /// Optional opt-in hook that renders a Trigger Token as an inline chip.
  ///
  /// Return `null` to keep the default styled text span for that Token.
  LdQueryChipBuilder? chipBuilder;

  /// The Query parsed from the current canonical Markdown [text] using
  /// [triggers].
  ///
  /// Trigger mention Tokens are derived from the Markdown-aware trigger scan,
  /// so mentions inside code spans, links, images, fenced/indented code, and
  /// table rows stay Free text just as they render and complete in the editor.
  LdQuery get query => ldBuildMarkdownQuery(text, triggers);

  static bool _sameTriggers(
    List<LdTypeaheadTrigger> a,
    List<LdTypeaheadTrigger> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// Called when the user taps a link.
  void Function(String url, String title)? onLinkTap;

  /// Called when the user taps a hashtag (e.g. `#flutter`).
  /// `tag` is the text without the `#` prefix.
  void Function(String tag)? onHashtagTap;

  /// Called to resolve an image widget for the given src / alt pair.
  Widget? Function(String src, String alt)? imageBuilder;

  /// Called after a rendered task-list checkbox changes the source markdown.
  ValueChanged<String>? onCheckboxChanged;

  /// Called once after a programmatic editing command changes the text.
  ///
  /// This is wired by [LdMarkdownEditor] to its `onChanged` callback so
  /// commands, shortcuts, and gestures all notify through a single path
  /// without double-firing with the text field's own user-input callback.
  ValueChanged<String>? onChanged;

  /// Whether the editor is currently focused/editing.
  /// When true, the line containing the cursor shows raw markdown delimiters
  /// dimmed so the user can edit them; other lines render as WYSIWYG.
  /// When false, all lines render as WYSIWYG.
  bool isEditing = true;

  bool _transforming = false;
  int _programmaticMutationRevision = 0;

  /// Increments whenever a programmatic editing command mutates [value].
  ///
  /// Used by the editor to record an immediate, distinct undo entry per
  /// command instead of relying on the text field's throttled undo history.
  int get programmaticMutationRevision => _programmaticMutationRevision;

  /// Label (lowercased) → 1-based ordinal for footnotes that have both a
  /// reference and a definition. Rebuilt at the start of [buildTextSpan].
  Map<String, int> _footnoteOrdinals = const {};

  /// Intercepts newline insertions from the engine/IME (Flutter 3.44+)
  /// to implement smart list/blockquote continuation.
  @override
  set value(TextEditingValue newValue) {
    if (_transforming) {
      super.value = newValue;
      return;
    }

    final oldValue = value;
    final adjusted =
        _handleNewlineInserted(oldValue, newValue) ??
        _handleSoftTabBackspace(oldValue, newValue) ??
        newValue;
    super.value = adjusted;
  }

  /// Removes a leading two-space indent pair with a single backspace, like a
  /// soft tab. Only spaces at the start of a line are collapsed.
  TextEditingValue? _handleSoftTabBackspace(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length != oldValue.text.length - 1) return null;

    final sel = oldValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return null;

    final deleteIndex = sel.baseOffset - 1;
    if (deleteIndex <= 0) return null;

    final text = oldValue.text;
    if (text[deleteIndex] != ' ' || text[deleteIndex - 1] != ' ') return null;

    final expected =
        text.substring(0, deleteIndex) + text.substring(deleteIndex + 1);
    if (newValue.text != expected) return null;

    final lineStart = text.lastIndexOf('\n', deleteIndex - 1) + 1;
    for (var i = lineStart; i <= deleteIndex; i++) {
      if (text[i] != ' ') return null;
    }

    return TextEditingValue(
      text:
          text.substring(0, deleteIndex - 1) + text.substring(deleteIndex + 1),
      selection: TextSelection.collapsed(offset: deleteIndex - 1),
    );
  }

  TextEditingValue? _handleNewlineInserted(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length != oldValue.text.length + 1) return null;
    if (oldValue.selection.baseOffset < 0) return null;

    final cursorPos = oldValue.selection.baseOffset;
    if (cursorPos >= newValue.text.length) return null;
    if (newValue.text[cursorPos] != '\n') return null;

    final lineStart = oldValue.text.lastIndexOf('\n', cursorPos - 1) + 1;
    final line = oldValue.text.substring(lineStart, cursorPos);

    if (RegExp(r'^(\*{3,}|-{3,}|_{3,})\s*$').hasMatch(line)) return null;

    final orderedMatch = RegExp(r'^(\s*)(\d+)\.\s').firstMatch(line);
    if (orderedMatch != null) {
      final indent = orderedMatch.group(1)!;
      final num = int.parse(orderedMatch.group(2)!);
      if (line.trim() == '${orderedMatch.group(2)}.') {
        return TextEditingValue(
          text:
              oldValue.text.substring(0, lineStart) +
              oldValue.text.substring(cursorPos),
          selection: TextSelection.collapsed(offset: lineStart),
        );
      }
      final continuation = '$indent${num + 1}. ';
      return TextEditingValue(
        text:
            newValue.text.substring(0, cursorPos + 1) +
            continuation +
            newValue.text.substring(cursorPos + 1),
        selection: TextSelection.collapsed(
          offset: cursorPos + 1 + continuation.length,
        ),
      );
    }

    final taskMatch = RegExp(r'^(\s*)([-*+]) \[([ xX])\] ').firstMatch(line);
    if (taskMatch != null) {
      final indent = taskMatch.group(1)!;
      final marker = taskMatch.group(2)!;
      final checkChar = taskMatch.group(3)!;
      if (line.trim() == '$marker [$checkChar]') {
        return TextEditingValue(
          text:
              oldValue.text.substring(0, lineStart) +
              oldValue.text.substring(cursorPos),
          selection: TextSelection.collapsed(offset: lineStart),
        );
      }
      final checkState = _isCheckedCheckState(checkChar)
          ? _checkedCheckState
          : _uncheckedCheckState;
      final continuation = '$indent$marker [$checkState] ';
      return TextEditingValue(
        text:
            newValue.text.substring(0, cursorPos + 1) +
            continuation +
            newValue.text.substring(cursorPos + 1),
        selection: TextSelection.collapsed(
          offset: cursorPos + 1 + continuation.length,
        ),
      );
    }

    final unorderedMatch = RegExp(r'^(\s*)([-*+]) ').firstMatch(line);
    if (unorderedMatch != null) {
      final indent = unorderedMatch.group(1)!;
      final marker = unorderedMatch.group(2)!;
      if (line.trim() == marker) {
        return TextEditingValue(
          text:
              oldValue.text.substring(0, lineStart) +
              oldValue.text.substring(cursorPos),
          selection: TextSelection.collapsed(offset: lineStart),
        );
      }
      final continuation = '$indent$marker ';
      return TextEditingValue(
        text:
            newValue.text.substring(0, cursorPos + 1) +
            continuation +
            newValue.text.substring(cursorPos + 1),
        selection: TextSelection.collapsed(
          offset: cursorPos + 1 + continuation.length,
        ),
      );
    }

    if (line.startsWith('> ')) {
      if (line.trim() == '>') {
        return TextEditingValue(
          text:
              oldValue.text.substring(0, lineStart) +
              oldValue.text.substring(cursorPos),
          selection: TextSelection.collapsed(offset: lineStart),
        );
      }
      const continuation = '> ';
      return TextEditingValue(
        text:
            '${newValue.text.substring(0, cursorPos + 1)}$continuation${newValue.text.substring(cursorPos + 1)}',
        selection: TextSelection.collapsed(
          offset: cursorPos + 1 + continuation.length,
        ),
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // buildTextSpan
  // ---------------------------------------------------------------------------

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // Short-circuit during IME composition.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final source = text;
    if (source.isEmpty) return TextSpan(text: '', style: style);

    final theme = LdTheme.of(context);
    final baseStyle = style ?? const TextStyle();

    final triggerTokens = _triggers.isEmpty
        ? const <LdQueryToken>[]
        : ldScanMarkdownTriggerMentions(
            source,
            _triggers,
          ).map((mention) => mention.toQueryToken()).toList(growable: false);

    // Determine focused line (the line the cursor is on).
    final cursorPos = value.selection.isValid ? value.selection.baseOffset : -1;

    // Split source into lines, tracking each line's start offset.
    final lines = source.split('\n');
    final lineStarts = <int>[];
    {
      var pos = 0;
      for (final line in lines) {
        lineStarts.add(pos);
        pos += line.length + 1;
      }
    }

    int focusedLineIdx = -1;
    if (cursorPos >= 0) {
      for (var li = 0; li < lines.length; li++) {
        final lineEnd = lineStarts[li] + lines[li].length;
        if (cursorPos >= lineStarts[li] && cursorPos <= lineEnd) {
          focusedLineIdx = li;
          break;
        }
      }
    }

    final spans = <InlineSpan>[];

    var footnoteDefOpen = false;
    var footnoteBlankSeen = false;
    _footnoteOrdinals = _collectFootnoteOrdinals(lines);

    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      final isLast = i == lines.length - 1;

      // ── Detect a table block (run of consecutive table lines) ──────────────
      if (_tableRow.hasMatch(line)) {
        var tableEnd = i;
        while (tableEnd + 1 < lines.length &&
            _tableRow.hasMatch(lines[tableEnd + 1])) {
          tableEnd++;
        }

        final tableLines = lines.sublist(i, tableEnd + 1);

        // When editing and cursor is inside this table block, show raw source.
        if (isEditing && focusedLineIdx >= i && focusedLineIdx <= tableEnd) {
          for (var ti = 0; ti < tableLines.length; ti++) {
            spans.add(TextSpan(text: tableLines[ti], style: baseStyle));
            if (ti < tableLines.length - 1) {
              spans.add(TextSpan(text: '\n', style: baseStyle));
            }
          }
          i = tableEnd + 1;
          if (i < lines.length) {
            spans.add(TextSpan(text: '\n', style: baseStyle));
          }
          continue;
        }

        // Render the entire table as a single WidgetSpan.
        // With forceStrutHeight: false, the hidden \n characters inside _hide
        // create near-zero-height lines — no visible gaps between rows.
        final allParsed = tableLines.map(_splitTableRow).toList();
        final dataRows = allParsed
            .where((r) => !r.every((c) => _tableSepCell.hasMatch(c)))
            .toList();
        final colCount = dataRows.fold(
          0,
          (m, r) => r.length > m ? r.length : m,
        );
        final headerStyle = baseStyle
            .merge(ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.m))
            .copyWith(fontWeight: FontWeight.bold);
        final bodyStyle = baseStyle.merge(
          ldBuildTextStyle(theme, LdTextType.paragraph, LdSize.m),
        );

        final allSource = tableLines.join('\n');
        final toHide = allSource.substring(1);
        // Replace \n with spaces so _hide doesn't create visible line breaks.
        // The hidden text (fontSize: 0.001) sits invisibly next to the
        // WidgetSpan on the same line — no empty lines between table rows.
        final hiddenNoBreaks = toHide.replaceAll('\n', ' ');
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.top,
            child: _TableWidget(
              dataRows: dataRows,
              colCount: colCount,
              headerStyle: headerStyle,
              bodyStyle: bodyStyle,
              theme: theme,
            ),
          ),
        );
        if (hiddenNoBreaks.isNotEmpty) _hide(hiddenNoBreaks, spans);

        i = tableEnd + 1;
        if (i < lines.length) {
          spans.add(TextSpan(text: '\n', style: baseStyle));
        }
        continue;
      }

      final isBlank = line.trim().isEmpty;
      final isFootnoteDef = _footnoteDef.hasMatch(line);
      final isIndented = _indentedCode.hasMatch(line);
      var footnoteContinuation = false;
      if (footnoteDefOpen) {
        if (isBlank) {
          if (footnoteBlankSeen) {
            footnoteDefOpen = false;
          } else {
            footnoteBlankSeen = true;
          }
        } else if (isFootnoteDef) {
          footnoteBlankSeen = false;
        } else if (isIndented) {
          footnoteContinuation = true;
          footnoteBlankSeen = false;
        } else {
          footnoteDefOpen = false;
        }
      }
      if (isFootnoteDef) {
        footnoteDefOpen = true;
        footnoteBlankSeen = false;
      }

      // ── Normal single-line rendering ───────────────────────────────────────
      final lineIsFocused = isEditing && i == focusedLineIdx;
      _emitLine(
        line,
        baseStyle,
        theme,
        spans,
        context,
        sourceOffset: lineStarts[i],
        focused: lineIsFocused,
        footnoteContinuation: footnoteContinuation,
        triggerTokens: triggerTokens,
      );

      if (!isLast) {
        spans.add(TextSpan(text: '\n', style: baseStyle));
      }

      i++;
    }

    return TextSpan(style: style, children: spans);
  }

  // ---------------------------------------------------------------------------
  // Shared formatting commands and Format State
  // ---------------------------------------------------------------------------

  /// Active inline Markdown formatting for the current selection or caret.
  ///
  /// Fenced code block content is treated as source and never reports active
  /// Markdown formatting.
  LdMarkdownFormatState get formatState {
    final current = value;
    final sel = current.selection;
    if (!sel.isValid) return const LdMarkdownFormatState();
    final source = current.text;
    final length = source.length;
    if (sel.baseOffset < 0 ||
        sel.extentOffset < 0 ||
        sel.baseOffset > length ||
        sel.extentOffset > length) {
      return const LdMarkdownFormatState();
    }

    final fences = _markdownFencedCodeRanges(source);
    final block = _computeBlockFormatSnapshot(source, sel, fences);
    final active = <LdMarkdownInlineFormat>{};

    if (sel.isCollapsed) {
      final offset = sel.baseOffset;
      if (source.isNotEmpty && !_isInFencedCode(offset, fences)) {
        final spans = _parseMarkdownInlineSpansInDocument(
          source,
        ).where((span) => !_spanOverlapsFence(span, fences)).toList();
        for (final span in spans) {
          if (span.contentStart <= offset && offset <= span.contentEnd) {
            active.add(span.format);
          }
        }
        final empty = _emptyInlineSpanAtCaret(source, offset, spans);
        if (empty != null) active.addAll(empty.formats);
      }
      return _formatStateFrom(active, block);
    }

    final start = sel.start;
    final end = sel.end;
    if (_selectionInsideFence(start, end, fences)) {
      return _formatStateFrom(active, block);
    }
    final spans = _parseMarkdownInlineSpansInDocument(
      source,
    ).where((span) => !_spanOverlapsFence(span, fences));
    for (final span in spans) {
      if (span.openStart < end && span.closeEnd > start) {
        active.add(span.format);
      }
    }
    return _formatStateFrom(active, block);
  }

  static LdMarkdownFormatState _formatStateFrom(
    Set<LdMarkdownInlineFormat> formats,
    ({
      bool bulletList,
      bool orderedList,
      bool taskList,
      bool blockquote,
      bool codeBlock,
      LdMarkdownHeadingState heading,
    })
    block,
  ) {
    return LdMarkdownFormatState(
      bold: formats.contains(LdMarkdownInlineFormat.bold),
      italic: formats.contains(LdMarkdownInlineFormat.italic),
      strikethrough: formats.contains(LdMarkdownInlineFormat.strikethrough),
      inlineCode: formats.contains(LdMarkdownInlineFormat.inlineCode),
      bulletList: block.bulletList,
      orderedList: block.orderedList,
      taskList: block.taskList,
      blockquote: block.blockquote,
      codeBlock: block.codeBlock,
      heading: block.heading,
    );
  }

  /// Toggles bold formatting on the current selection or caret.
  void toggleBold() => _toggleInline(LdMarkdownInlineFormat.bold, '**');

  /// Toggles italic formatting on the current selection or caret.
  void toggleItalic() => _toggleInline(LdMarkdownInlineFormat.italic, '*');

  /// Toggles strikethrough formatting on the current selection or caret.
  void toggleStrikethrough() =>
      _toggleInline(LdMarkdownInlineFormat.strikethrough, '~~');

  /// Toggles inline code formatting on the current selection or caret.
  void toggleInlineCode() =>
      _toggleInline(LdMarkdownInlineFormat.inlineCode, '`');

  /// Sets the ATX heading level (1–6) on every line touched by the current
  /// selection or caret.
  ///
  /// Passing `null` or `0` clears headings to paragraph text. Existing heading
  /// markers are replaced, never duplicated.
  void setHeading(int? level) {
    if (!_canRunCommand()) return;
    final clear = level == null || level == 0;
    if (!clear && (level < 1 || level > 6)) return;

    final source = text;
    final selection = value.selection;
    final touched = _touchedDocumentLines(source, selection);
    final newPrefix = clear ? '' : '${'#' * level} ';
    final edits = <_TextEdit>[];

    for (var i = touched.firstIndex; i <= touched.lastIndex; i++) {
      final line = touched.lines[i];
      final heading = _parseHeadingLine(line.text);

      String oldPrefix;
      String content;
      if (heading != null) {
        content = heading.content;
        oldPrefix = line.text.substring(0, heading.contentStart);
      } else {
        if (clear) continue;
        final stripped = _stripBlockStructure(line.text);
        content = stripped.content;
        oldPrefix = line.text.substring(
          0,
          line.text.length - stripped.content.length,
        );
      }

      final newLine = '$newPrefix$content';
      if (newLine == line.text) continue;
      edits.add(
        _TextEdit(line.start, line.start + oldPrefix.length, newPrefix),
      );
    }

    _applyLinePrefixEdits(this, edits);
  }

  /// Toggles a `- ` bullet list prefix on every line touched by the selection.
  void toggleBulletList() => _toggleListBlock(this, _ListBlockKind.bullet);

  /// Toggles a normalized ordered list (`1. `, `2. `, …) on every line touched
  /// by the selection.
  void toggleOrderedList() => _toggleListBlock(this, _ListBlockKind.ordered);

  /// Toggles a `- [ ] ` task list prefix on every line touched by the
  /// selection.
  void toggleTaskList() => _toggleListBlock(this, _ListBlockKind.task);

  /// Toggles a `> ` blockquote prefix on every line touched by the selection.
  void toggleBlockquote() => _toggleBlockquoteBlock(this);

  /// Toggles a fenced triple-backtick code block around the lines touched by
  /// the selection, or unwraps the enclosing fence.
  void toggleCodeBlock() => _toggleCodeBlockCommand(this);

  /// Inserts a Markdown link `[label](url)` at the caret, replacing any
  /// selected text.
  ///
  /// No-ops when [url] is blank.
  void insertLink(String url, String label) {
    if (url.trim().isEmpty) return;
    _insertInlineText(this, '[$label]($url)');
  }

  /// Inserts a Markdown image `![alt](src)` at the caret, replacing any
  /// selected text.
  ///
  /// No-ops when [src] is blank.
  void insertImage(String src, String alt) {
    if (src.trim().isEmpty) return;
    _insertInlineText(this, '![$alt]($src)');
  }

  /// Inserts a GFM table with [cols] columns and [rows] total rows (one header
  /// row, a separator row, and empty body rows) as its own block.
  ///
  /// No-ops when [rows] or [cols] is less than 1.
  void insertTable(int rows, int cols) => _insertTableCommand(this, rows, cols);

  /// Inserts `---` as its own standalone block with blank-line separation.
  void insertHorizontalRule() => _insertBlockText(this, '---');

  /// Inserts a `[^label]` footnote reference at the caret and appends a
  /// `[^label]: ` definition at the end of the document, placing the caret
  /// after the definition prefix.
  ///
  /// No-ops when [label] is empty, contains whitespace or `]`, or is already
  /// used by a footnote reference or definition in the document (compared
  /// case-insensitively).
  void insertFootnote(String label) => _insertFootnoteCommand(this, label);

  /// Indents every line touched by the current selection by two spaces.
  void indent() => _applyLineIndent(indent: true);

  /// Removes one indentation level from every line touched by the selection.
  void unindent() => _applyLineIndent(indent: false);

  bool _canRunCommand() {
    final current = value;
    final sel = current.selection;
    if (!sel.isValid) return false;
    final length = current.text.length;
    if (sel.baseOffset < 0 ||
        sel.extentOffset < 0 ||
        sel.baseOffset > length ||
        sel.extentOffset > length) {
      return false;
    }
    final composing = current.composing;
    if (composing.isValid && !composing.isCollapsed) return false;
    return true;
  }

  /// Applies a programmatic editing result (for example accepting a Typeahead
  /// Suggestion), records an undo entry, and notifies [onChanged] once.
  void applyProgrammaticValue(TextEditingValue newValue) {
    _applyProgrammaticValue(newValue);
  }

  /// Applies a single programmatic value mutation and notifies [onChanged]
  /// exactly once.
  void _applyProgrammaticValue(TextEditingValue newValue) {
    if (newValue == value) return;
    _programmaticMutationRevision++;
    _transforming = true;
    try {
      value = newValue;
    } finally {
      _transforming = false;
    }
    onChanged?.call(newValue.text);
  }

  /// Applies an undo/redo snapshot without running user-input handlers.
  ///
  /// Returns whether the text content changed.
  bool applyHistoryValue(TextEditingValue newValue) {
    final textChanged = newValue.text != text;
    if (newValue == value) return false;
    _transforming = true;
    try {
      value = newValue;
    } finally {
      _transforming = false;
    }
    return textChanged;
  }

  void _toggleInline(LdMarkdownInlineFormat format, String marker) {
    if (!_canRunCommand()) return;
    final source = text;
    final sel = value.selection;
    // Command-side spans include fenced code content so inline toggles can
    // detect and remove existing delimiters inside fences (Format State keeps
    // fenced content excluded separately).
    final spans = _parseMarkdownInlineSpansInDocument(
      source,
      includeFencedContent: true,
    );

    if (sel.isCollapsed) {
      final caret = sel.baseOffset;
      final candidates = spans
          .where(
            (span) =>
                span.format == format &&
                span.contentStart <= caret &&
                caret <= span.contentEnd,
          )
          .toList();

      if (candidates.isNotEmpty) {
        candidates.sort((a, b) {
          final aLength = a.contentEnd - a.contentStart;
          final bLength = b.contentEnd - b.contentStart;
          if (aLength != bLength) return aLength.compareTo(bLength);
          return b.openStart.compareTo(a.openStart);
        });
        final span = candidates.first;
        final edits = <_TextEdit>[
          _TextEdit(span.openStart, span.openEnd, ''),
          _TextEdit(span.closeStart, span.closeEnd, ''),
        ];
        final newText = _applyTextEdits(source, edits);
        _applyProgrammaticValue(
          TextEditingValue(
            text: newText,
            selection: TextSelection.collapsed(
              offset: caret - span.markerLength,
            ),
          ),
        );
        return;
      }

      final empty = _emptyInlineSpanAtCaret(source, caret, spans);
      if (empty != null && empty.formats.contains(format)) {
        final remainingFormats = {...empty.formats}..remove(format);
        final remainingMarker = _markerForEmptyFormats(
          empty.markerChar,
          remainingFormats,
        );
        final edits = <_TextEdit>[
          _TextEdit(caret - empty.markerLength, caret, remainingMarker),
          _TextEdit(caret, caret + empty.markerLength, remainingMarker),
        ];
        final newText = _applyTextEdits(source, edits);
        _applyProgrammaticValue(
          TextEditingValue(
            text: newText,
            selection: TextSelection.collapsed(
              offset: caret - empty.markerLength + remainingMarker.length,
            ),
          ),
        );
        return;
      }

      final newText =
          source.substring(0, caret) +
          marker +
          marker +
          source.substring(caret);
      _applyProgrammaticValue(
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: caret + marker.length),
        ),
      );
      return;
    }

    final start = sel.start;
    final end = sel.end;
    final intersecting = spans
        .where(
          (span) =>
              span.format == format &&
              span.openStart < end &&
              span.closeEnd > start,
        )
        .toList();

    if (intersecting.isNotEmpty) {
      final edits = <_TextEdit>[];
      for (final span in intersecting) {
        edits.add(_TextEdit(span.openStart, span.openEnd, ''));
        edits.add(_TextEdit(span.closeStart, span.closeEnd, ''));
      }
      final newText = _applyTextEdits(source, edits);
      _applyProgrammaticValue(
        TextEditingValue(
          text: newText,
          selection: TextSelection(
            baseOffset: _mapOffsetThroughEdits(sel.baseOffset, edits),
            extentOffset: _mapOffsetThroughEdits(sel.extentOffset, edits),
            affinity: sel.affinity,
            isDirectional: sel.isDirectional,
          ),
        ),
      );
      return;
    }

    final selected = source.substring(start, end);
    final newText =
        source.substring(0, start) +
        marker +
        selected +
        marker +
        source.substring(end);
    _applyProgrammaticValue(
      TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: sel.baseOffset + marker.length,
          extentOffset: sel.extentOffset + marker.length,
          affinity: sel.affinity,
          isDirectional: sel.isDirectional,
        ),
      ),
    );
  }

  /// Indents or unindents every line touched by the current selection.
  void _applyLineIndent({required bool indent}) {
    if (!_canRunCommand()) return;
    final sel = value.selection;
    final source = text;
    final start = sel.start;
    final end = sel.end;

    int lineStartAt(int offset) {
      if (offset <= 0) return 0;
      return source.lastIndexOf('\n', offset - 1) + 1;
    }

    final startLineStart = lineStartAt(start);
    final probe = sel.isCollapsed ? start : end - 1;
    final lastLineStart = lineStartAt(probe);

    final lineStarts = <int>[];
    var lineStart = startLineStart;
    while (true) {
      lineStarts.add(lineStart);
      if (lineStart >= lastLineStart) break;
      final nextBreak = source.indexOf('\n', lineStart);
      if (nextBreak == -1 || nextBreak + 1 > lastLineStart) break;
      lineStart = nextBreak + 1;
    }

    final edits = <({int start, int remove, String insert})>[];
    for (final lineStart in lineStarts) {
      if (indent) {
        edits.add((start: lineStart, remove: 0, insert: '  '));
      } else if (source.startsWith('  ', lineStart)) {
        edits.add((start: lineStart, remove: 2, insert: ''));
      } else if (source.startsWith('\t', lineStart)) {
        edits.add((start: lineStart, remove: 1, insert: ''));
      }
    }
    if (edits.isEmpty) return;

    var newText = source;
    for (final edit in edits.reversed) {
      newText = newText.replaceRange(
        edit.start,
        edit.start + edit.remove,
        edit.insert,
      );
    }

    int mapOffset(int offset) {
      var delta = 0;
      for (final edit in edits) {
        if (edit.remove == 0) {
          if (offset >= edit.start) delta += edit.insert.length;
        } else if (offset > edit.start) {
          final consumed = (offset - edit.start).clamp(0, edit.remove).toInt();
          delta += edit.insert.length - consumed;
        }
      }
      return offset + delta;
    }

    _applyProgrammaticValue(
      TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: mapOffset(sel.baseOffset),
          extentOffset: mapOffset(sel.extentOffset),
          affinity: sel.affinity,
          isDirectional: sel.isDirectional,
        ),
      ),
    );
  }

  /// Toggles the source check-state character at [checkStateOffset].
  ///
  /// The offset must point at the character inside a task-list marker such as
  /// `- [ ]`. The rest of the text and the current selection/composing range
  /// are preserved.
  void toggleCheckboxAt(int checkStateOffset) {
    final source = text;
    if (checkStateOffset < 0 || checkStateOffset >= source.length) return;
    final checkChar = source[checkStateOffset];
    if (!_isValidCheckState(checkChar)) return;

    final lineStart = checkStateOffset == 0
        ? 0
        : source.lastIndexOf('\n', checkStateOffset - 1) + 1;
    final nextNewline = source.indexOf('\n', checkStateOffset);
    final lineEnd = nextNewline == -1 ? source.length : nextNewline;
    final line = source.substring(lineStart, lineEnd);
    final match = _checkbox.firstMatch(line);
    if (match == null) return;
    if (lineStart + match.group(1)!.length != checkStateOffset) return;

    final updated = source.replaceRange(
      checkStateOffset,
      checkStateOffset + 1,
      _toggledCheckState(checkChar),
    );
    _programmaticMutationRevision++;
    _transforming = true;
    try {
      value = value.copyWith(text: updated);
    } finally {
      _transforming = false;
    }
    onCheckboxChanged?.call(updated);
  }

  // ---------------------------------------------------------------------------
  // Line-level rendering
  // ---------------------------------------------------------------------------

  static final _h6 = RegExp(r'^(#{6} ?)(.*)$');
  static final _h5 = RegExp(r'^(#{5} ?)(.*)$');
  static final _h4 = RegExp(r'^(#{4} ?)(.*)$');
  static final _h3 = RegExp(r'^(#{3} ?)(.*)$');
  static final _h2 = RegExp(r'^(#{2} ?)(.*)$');
  static final _h1 = RegExp(r'^(#{1} ?)(.*)$');
  static final _headings = [
    (6, _h6),
    (5, _h5),
    (4, _h4),
    (3, _h3),
    (2, _h2),
    (1, _h1),
  ];

  static final _hr = RegExp(r'^(\*{3,}|-{3,}|_{3,})\s*$');
  static final _blockquote = RegExp(r'^(> ?)(.*)$');
  static final _ul = RegExp(r'^(\s*)([-*+] )(.*)$');
  static final _ol = RegExp(r'^(\s*\d+\. )(.*)$');
  static final _fencedFence = RegExp(r'^(```|~~~)');
  static final _checkbox = RegExp(
    '^(\\s*[-*+] \\[)([$_checkStateChars])(\\] )(.*)\$',
  );
  static final _indentedCode = RegExp(r'^( {4}|\t)(.*)$');
  static final _footnoteDef = RegExp(
    r'^([ ]{0,3}\[\^([^\] \r\n\t]+)\]:[ \t]*)(.*)$',
  );

  static final _tableRow = RegExp(r'^\|(.+)\|$');
  static final _tableSepCell = RegExp(r'^\s*:?-+:?\s*$');

  void _emitLine(
    String line,
    TextStyle baseStyle,
    LdTheme theme,
    List<InlineSpan> out,
    BuildContext context, {
    required int sourceOffset,
    bool focused = false,
    bool footnoteContinuation = false,
    List<LdQueryToken> triggerTokens = const [],
  }) {
    if (line.isEmpty) return;

    // ── Horizontal rule ────────────────────────────────────────────────────
    if (_hr.hasMatch(line)) {
      if (focused) {
        out.add(TextSpan(text: line, style: baseStyle));
        return;
      }
      _hide(line.substring(0, line.length - 1), out);
      out.add(
        WidgetSpan(alignment: PlaceholderAlignment.middle, child: _HrWidget()),
      );
      return;
    }

    // ── Fenced code fence line ─────────────────────────────────────────────
    if (_fencedFence.hasMatch(line)) {
      out.add(
        TextSpan(
          text: line,
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            color: theme.textMuted,
            fontSize: theme.paragraphSize(LdSize.s),
          ),
        ),
      );
      return;
    }

    // ── Footnote definition ────────────────────────────────────────────────
    final fnDefMatch = _footnoteDef.firstMatch(line);
    if (fnDefMatch != null) {
      final marker = fnDefMatch.group(1)!;
      final label = fnDefMatch.group(2)!;
      final content = fnDefMatch.group(3)!;
      final paraStyle = _paragraphStyle(theme, baseStyle);
      final ordinal = _footnoteOrdinals[label.toLowerCase()];
      if (!focused && ordinal != null) {
        if (marker.length > 1) {
          _hide(marker.substring(0, marker.length - 1), out);
        }
        out.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _FootnoteDefMarker(number: '$ordinal'),
          ),
        );
      } else {
        out.add(
          TextSpan(
            text: marker,
            style: paraStyle.copyWith(color: theme.textMuted),
          ),
        );
      }
      _emitInline(
        content,
        baseStyle,
        paraStyle,
        theme,
        out,
        context,
        focused: focused,
        sourceOffset: sourceOffset + marker.length,
        triggerTokens: triggerTokens,
      );
      return;
    }

    // ── Indented code block line ───────────────────────────────────────────
    if (!footnoteContinuation && _indentedCode.hasMatch(line)) {
      out.add(
        TextSpan(
          text: line,
          style: baseStyle.copyWith(fontFamily: 'monospace'),
        ),
      );
      return;
    }

    // ── Blockquote ─────────────────────────────────────────────────────────
    final bqMatch = _blockquote.firstMatch(line);
    if (bqMatch != null) {
      if (focused) {
        out.add(TextSpan(text: line, style: baseStyle));
        return;
      }
      final marker = bqMatch.group(1)!;
      final content = bqMatch.group(2)!;
      if (marker.length > 1) {
        _hide(marker.substring(0, marker.length - 1), out);
      }
      out.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: const _BlockquoteBar(),
        ),
      );
      final contentStyle = _paragraphStyle(
        theme,
        baseStyle,
      ).copyWith(fontStyle: FontStyle.italic, color: theme.textMuted);
      _emitInline(
        content,
        baseStyle,
        contentStyle,
        theme,
        out,
        context,
        sourceOffset: sourceOffset + marker.length,
        triggerTokens: triggerTokens,
      );
      return;
    }

    // ── Headings ───────────────────────────────────────────────────────────
    for (final (level, pattern) in _headings) {
      final m = pattern.firstMatch(line);
      if (m != null) {
        final prefix = m.group(1)!;
        final content = m.group(2)!;
        final hStyle = _headingStyle(level, theme, baseStyle);
        _emitMarker(prefix, hStyle, theme, out, focused: focused);
        _emitInline(
          content,
          baseStyle,
          hStyle,
          theme,
          out,
          context,
          focused: focused,
          sourceOffset: sourceOffset + prefix.length,
          triggerTokens: triggerTokens,
        );
        return;
      }
    }

    // ── Checkbox list item ─────────────────────────────────────────────────
    final cbMatch = _checkbox.firstMatch(line);
    if (cbMatch != null) {
      if (focused) {
        out.add(TextSpan(text: line, style: baseStyle));
        return;
      }
      final beforeBracket = cbMatch.group(1)!;
      final checkChar = cbMatch.group(2)!;
      final afterBracket = cbMatch.group(3)!;
      final content = cbMatch.group(4)!;
      final checked = _isCheckedCheckState(checkChar);
      final markerLen =
          beforeBracket.length + checkChar.length + afterBracket.length;
      _hide(line.substring(0, markerLen - 1), out);
      out.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ExcludeFocus(
              child: LdCheckbox(
                checked: checked,
                onChanged: (_) =>
                    toggleCheckboxAt(sourceOffset + beforeBracket.length),
              ),
            ),
          ),
        ),
      );
      _emitInline(
        content,
        baseStyle,
        _paragraphStyle(theme, baseStyle),
        theme,
        out,
        context,
        sourceOffset: sourceOffset + markerLen,
        triggerTokens: triggerTokens,
      );
      return;
    }

    // ── Unordered list item ────────────────────────────────────────────────
    final ulMatch = _ul.firstMatch(line);
    if (ulMatch != null) {
      final indent = ulMatch.group(1)!;
      final marker = ulMatch.group(2)!;
      final content = ulMatch.group(3)!;
      final paraStyle = _paragraphStyle(theme, baseStyle);
      if (indent.isNotEmpty) {
        out.add(TextSpan(text: indent, style: baseStyle));
      }
      if (focused) {
        out.add(
          TextSpan(
            text: marker,
            style: baseStyle.copyWith(color: theme.textMuted),
          ),
        );
      } else {
        // Replace the raw markdown marker (`* `, `- `, `+ `) with a bullet.
        // Both markers are two characters, so the flat-text invariant holds.
        out.add(TextSpan(text: '• ', style: paraStyle));
      }
      _emitInline(
        content,
        baseStyle,
        paraStyle,
        theme,
        out,
        context,
        focused: focused,
        sourceOffset: sourceOffset + indent.length + marker.length,
        triggerTokens: triggerTokens,
      );
      return;
    }

    // ── Ordered list item ──────────────────────────────────────────────────
    final olMatch = _ol.firstMatch(line);
    if (olMatch != null) {
      final marker = olMatch.group(1)!;
      final content = olMatch.group(2)!;
      final paraStyle = _paragraphStyle(theme, baseStyle);
      out.add(
        TextSpan(
          text: marker,
          style: baseStyle.copyWith(color: theme.textMuted),
        ),
      );
      _emitInline(
        content,
        baseStyle,
        paraStyle,
        theme,
        out,
        context,
        focused: focused,
        sourceOffset: sourceOffset + marker.length,
        triggerTokens: triggerTokens,
      );
      return;
    }

    // ── Default: paragraph ─────────────────────────────────────────────────
    _emitInline(
      line,
      baseStyle,
      _paragraphStyle(theme, baseStyle),
      theme,
      out,
      context,
      focused: focused,
      sourceOffset: sourceOffset,
      triggerTokens: triggerTokens,
    );
  }

  // ---------------------------------------------------------------------------
  // Inline rendering (within a single line)
  // ---------------------------------------------------------------------------

  static final _boldItalic = RegExp(r'(\*{3}|_{3})(.*?)\1');
  static final _bold = RegExp(r'(\*{2}|_{2})(.*?)\1');
  static final _italic = RegExp(r'(\*|_)(.*?)\1');
  static final _inlineCode = RegExp(r'(`+)(.*?)\1');
  static final _link = RegExp(r'\[([^\]]+)\]\(([^)]+)(?:\s+"[^"]*")?\)');
  static final _image = RegExp(r'!\[([^\]]*)\]\(([^)]+)(?:\s+"[^"]*")?\)');
  static final _strikethrough = RegExp(r'(~~)(.*?)\1');
  static final _hashtag = RegExp(r'(?<!\w)#(\w[\w-]*)');
  static final _footnoteRef = RegExp(r'\[\^([^\] \r\n\t]+)\](?!:)');

  void _emitInline(
    String text,
    TextStyle baseStyle,
    TextStyle lineStyle,
    LdTheme theme,
    List<InlineSpan> out,
    BuildContext context, {
    bool focused = false,
    int sourceOffset = 0,
    List<LdQueryToken> triggerTokens = const [],
  }) {
    int cursor = 0;

    while (cursor < text.length) {
      Match? earliest;
      _InlineKind? earliestKind;
      int earliestStart = text.length;

      void tryPattern(RegExp pat, _InlineKind kind) {
        final m = pat.firstMatch(text.substring(cursor));
        if (m == null) return;
        final mStart = cursor + m.start;
        if (mStart < earliestStart) {
          earliestStart = mStart;
          earliest = m;
          earliestKind = kind;
        }
      }

      tryPattern(_footnoteRef, _InlineKind.footnoteRef);
      tryPattern(_image, _InlineKind.image);
      tryPattern(_link, _InlineKind.link);
      tryPattern(_boldItalic, _InlineKind.boldItalic);
      tryPattern(_bold, _InlineKind.bold);
      tryPattern(_italic, _InlineKind.italic);
      tryPattern(_inlineCode, _InlineKind.code);
      tryPattern(_strikethrough, _InlineKind.strikethrough);
      tryPattern(_hashtag, _InlineKind.hashtag);

      final absCursor = sourceOffset + cursor;
      final absEnd = sourceOffset + text.length;
      LdQueryToken? nextToken;
      for (final token in triggerTokens) {
        if (token.start < absCursor || token.end > absEnd) continue;
        if (nextToken == null || token.start < nextToken.start) {
          nextToken = token;
        }
      }
      final tokenStart = nextToken == null
          ? null
          : nextToken.start - sourceOffset;
      // Trigger tokens win ties with inline patterns (for example a `#`
      // trigger sharing an offset with the hashtag pattern).
      final tokenBeforePattern =
          tokenStart != null &&
          (earliest == null || tokenStart <= earliestStart);

      if (tokenBeforePattern) {
        if (tokenStart > cursor) {
          out.add(
            TextSpan(
              text: text.substring(cursor, tokenStart),
              style: lineStyle,
            ),
          );
        }
        _emitTriggerToken(nextToken!, lineStyle, theme, out, context);
        cursor = nextToken.end - sourceOffset;
        continue;
      }

      if (earliest == null) {
        out.add(TextSpan(text: text.substring(cursor), style: lineStyle));
        return;
      }

      if (earliestStart > cursor) {
        out.add(
          TextSpan(
            text: text.substring(cursor, earliestStart),
            style: lineStyle,
          ),
        );
      }

      final matchLen = earliest!.group(0)!.length;
      final matchStr = text.substring(earliestStart, earliestStart + matchLen);

      switch (earliestKind!) {
        case _InlineKind.boldItalic:
          final delim = earliest!.group(1)!;
          final inner = earliest!.group(2)!;
          final innerStyle = lineStyle.copyWith(
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);
          _emitInline(
            inner,
            baseStyle,
            innerStyle,
            theme,
            out,
            context,
            focused: focused,
            sourceOffset: sourceOffset + earliestStart + delim.length,
            triggerTokens: triggerTokens,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);

        case _InlineKind.bold:
          final delim = earliest!.group(1)!;
          final inner = earliest!.group(2)!;
          final innerStyle = lineStyle.copyWith(fontWeight: FontWeight.bold);
          _conceal(delim, lineStyle, theme, out, focused: focused);
          _emitInline(
            inner,
            baseStyle,
            innerStyle,
            theme,
            out,
            context,
            focused: focused,
            sourceOffset: sourceOffset + earliestStart + delim.length,
            triggerTokens: triggerTokens,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);

        case _InlineKind.italic:
          final delim = earliest!.group(1)!;
          final inner = earliest!.group(2)!;
          final innerStyle = lineStyle.copyWith(fontStyle: FontStyle.italic);
          _conceal(delim, lineStyle, theme, out, focused: focused);
          _emitInline(
            inner,
            baseStyle,
            innerStyle,
            theme,
            out,
            context,
            focused: focused,
            sourceOffset: sourceOffset + earliestStart + delim.length,
            triggerTokens: triggerTokens,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);

        case _InlineKind.code:
          final delim = earliest!.group(1)!;
          final inner = earliest!.group(2)!;
          final codeStyle = lineStyle.copyWith(
            fontFamily: 'monospace',
            background: Paint()..color = theme.surface,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);
          out.add(TextSpan(text: inner, style: codeStyle));
          _conceal(delim, lineStyle, theme, out, focused: focused);

        case _InlineKind.footnoteRef:
          final label = earliest!.group(1)!;
          final ordinal = _footnoteOrdinals[label.toLowerCase()];
          if (!focused && ordinal != null) {
            if (matchLen > 1) {
              _hide(matchStr.substring(0, matchLen - 1), out);
            }
            out.add(
              WidgetSpan(
                alignment: PlaceholderAlignment.top,
                child: _FootnoteSupWidget(number: '$ordinal'),
              ),
            );
          } else {
            _conceal('[^', lineStyle, theme, out, focused: focused);
            out.add(
              TextSpan(
                text: label,
                style: lineStyle.copyWith(
                  color: theme.primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
            _conceal(']', lineStyle, theme, out, focused: focused);
          }

        case _InlineKind.link:
          final linkText = earliest!.group(1)!;
          _conceal('[', lineStyle, theme, out, focused: focused);
          out.add(
            TextSpan(
              text: linkText,
              style: lineStyle.copyWith(
                color: theme.primaryColor,
                decoration: TextDecoration.underline,
                decorationColor: theme.primaryColor,
              ),
            ),
          );
          final hiddenSuffix = matchStr.substring(1 + linkText.length);
          _conceal(hiddenSuffix, lineStyle, theme, out, focused: focused);

        case _InlineKind.image:
          if (focused) {
            out.add(
              TextSpan(
                text: matchStr,
                style: lineStyle.copyWith(color: theme.textMuted),
              ),
            );
          } else {
            final src = earliest!.group(2)!;
            final alt = earliest!.group(1)!;
            final imgWidget =
                imageBuilder?.call(src, alt) ??
                Image.network(
                  src,
                  height: 80,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                );
            if (matchLen > 1) _hide(matchStr.substring(0, matchLen - 1), out);
            out.add(
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: imgWidget,
              ),
            );
          }

        case _InlineKind.strikethrough:
          final delim = earliest!.group(1)!;
          final inner = earliest!.group(2)!;
          final innerStyle = lineStyle.copyWith(
            decoration: TextDecoration.lineThrough,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);
          _emitInline(
            inner,
            baseStyle,
            innerStyle,
            theme,
            out,
            context,
            focused: focused,
            sourceOffset: sourceOffset + earliestStart + delim.length,
            triggerTokens: triggerTokens,
          );
          _conceal(delim, lineStyle, theme, out, focused: focused);

        case _InlineKind.hashtag:
          final fullMatch = earliest!.group(0)!;
          out.add(
            TextSpan(
              text: fullMatch,
              style: lineStyle.copyWith(color: theme.primaryColor),
            ),
          );
      }

      cursor = earliestStart + matchLen;
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Emits a Trigger mention Token either as an inline chip from [chipBuilder]
  /// or as the default secondary-color text span.
  void _emitTriggerToken(
    LdQueryToken token,
    TextStyle lineStyle,
    LdTheme theme,
    List<InlineSpan> out,
    BuildContext context,
  ) {
    final chip = chipBuilder?.call(context, token);
    if (chip != null) {
      out.add(chip);
      if (token.raw.length > 1) _hide(token.raw.substring(1), out);
      return;
    }
    var body = token.raw;
    if (token.isNegated && body.startsWith('-')) {
      out.add(
        TextSpan(
          text: '-',
          style: lineStyle.copyWith(
            color: theme.errorColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      body = body.substring(1);
    }
    final triggerWeight = switch (lineStyle.fontWeight) {
      FontWeight.w600 ||
      FontWeight.w700 ||
      FontWeight.w800 ||
      FontWeight.w900 => lineStyle.fontWeight!,
      _ => FontWeight.w500,
    };
    out.add(
      TextSpan(
        text: body,
        style: lineStyle.copyWith(
          color: theme.secondaryColor,
          fontWeight: triggerWeight,
        ),
      ),
    );
  }

  /// Emits [text] invisible so it occupies buffer positions (preserves the
  /// char-count invariant) but contributes zero visual advance.
  static void _hide(String text, List<InlineSpan> out) {
    if (text.isEmpty) return;
    out.add(
      TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 0.001,
          height: 0.001,
          letterSpacing: 0,
          wordSpacing: 0,
          color: Color(0x00000000),
        ),
      ),
    );
  }

  /// Emits a block-level marker (e.g. `## `) either hidden (non-focused) or
  /// dimmed to [hStyle]'s size but muted color (focused).
  static void _emitMarker(
    String marker,
    TextStyle hStyle,
    LdTheme theme,
    List<InlineSpan> out, {
    required bool focused,
  }) {
    if (marker.isEmpty) return;
    if (focused) {
      out.add(
        TextSpan(
          text: marker,
          style: hStyle.copyWith(
            color: theme.textMuted,
            fontWeight: FontWeight.normal,
          ),
        ),
      );
    } else {
      _hide(marker, out);
    }
  }

  /// On unfocused lines: fully hides [text] (fontSize 0).
  /// On focused lines: shows [text] at the same size as [lineStyle] but muted.
  static void _conceal(
    String text,
    TextStyle lineStyle,
    LdTheme theme,
    List<InlineSpan> out, {
    required bool focused,
  }) {
    if (text.isEmpty) return;
    if (focused) {
      out.add(
        TextSpan(
          text: text,
          style: lineStyle.copyWith(
            color: theme.textMuted,
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
          ),
        ),
      );
    } else {
      _hide(text, out);
    }
  }

  static TextStyle _paragraphStyle(LdTheme theme, TextStyle base) =>
      ldMarkdownBlockTextStyle(theme, base);

  static Map<String, int> _collectFootnoteOrdinals(List<String> lines) {
    final defined = <String>{};
    for (final line in lines) {
      final m = _footnoteDef.firstMatch(line);
      if (m != null) defined.add(m.group(2)!.toLowerCase());
    }
    final ordinals = <String, int>{};
    for (final line in lines) {
      for (final m in _footnoteRef.allMatches(line)) {
        final key = m.group(1)!.toLowerCase();
        if (defined.contains(key) && !ordinals.containsKey(key)) {
          ordinals[key] = ordinals.length + 1;
        }
      }
    }
    return ordinals;
  }

  static TextStyle _headingStyle(int level, LdTheme theme, TextStyle base) {
    return ldMarkdownBlockTextStyle(theme, base, headingLevel: level);
  }

  /// Returns the link URL at [offset] in the current text, or null.
  String? linkAtOffset(int offset) {
    for (final m in _link.allMatches(text)) {
      if (offset >= m.start && offset <= m.end) {
        return m.group(2);
      }
    }
    return null;
  }

  /// Returns the hashtag (without `#`) at [offset], or null.
  String? hashtagAtOffset(int offset) {
    for (final m in _hashtag.allMatches(text)) {
      if (offset >= m.start && offset <= m.end) {
        return m.group(1);
      }
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// Internal types
// ---------------------------------------------------------------------------

enum _InlineKind {
  boldItalic,
  bold,
  italic,
  code,
  footnoteRef,
  link,
  image,
  strikethrough,
  hashtag,
}

// ---------------------------------------------------------------------------
// Footnote widgets
// ---------------------------------------------------------------------------

class _FootnoteSupWidget extends StatelessWidget {
  const _FootnoteSupWidget({required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Text(
        number,
        style: ldBuildTextStyle(theme, LdTextType.label, LdSize.xs).copyWith(
          height: 1,
          fontWeight: FontWeight.w600,
          color: theme.primaryColor,
        ),
      ),
    );
  }
}

class _FootnoteDefMarker extends StatelessWidget {
  const _FootnoteDefMarker({required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    return Padding(
      padding: EdgeInsets.only(right: theme.pad(size: LdSize.xs).right),
      child: Text(
        '$number.',
        style: ldBuildTextStyle(
          theme,
          LdTextType.label,
          LdSize.s,
        ).copyWith(color: theme.textMuted),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Horizontal rule widget
// ---------------------------------------------------------------------------

class _HrWidget extends StatelessWidget {
  const _HrWidget();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0) - 5;
        return SizedBox(
          width: width,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: LdDivider(),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Blockquote bar widget
// ---------------------------------------------------------------------------

class _BlockquoteBar extends StatelessWidget {
  const _BlockquoteBar();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);

    return Padding(
      padding: const EdgeInsets.only(right: 4.0),
      child: SizedBox(
        width: theme.borderWidth,
        height: 18,
        child: DecoratedBox(decoration: BoxDecoration(color: theme.border)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Table helpers
// ---------------------------------------------------------------------------

List<String> _splitTableRow(String line) {
  final inner = line.substring(1, line.length - 1);
  return inner.split('|').map((c) => c.trim()).toList();
}

/// Renders an entire GFM table block as a single widget inside a [WidgetSpan].
/// Uses [LayoutBuilder] to fill the available width from the paragraph.
class _TableWidget extends StatelessWidget {
  const _TableWidget({
    required this.dataRows,
    required this.colCount,
    required this.headerStyle,
    required this.bodyStyle,
    required this.theme,
  });

  final List<List<String>> dataRows;
  final int colCount;
  final TextStyle headerStyle;
  final TextStyle bodyStyle;
  final LdTheme theme;

  @override
  Widget build(BuildContext context) {
    final bw = theme.borderWidth;
    final bc = theme.border;
    final cellPad = theme.pad(size: LdSize.s);
    final radius = theme.radius(LdSize.s);

    final tableRows = <TableRow>[];
    for (var ri = 0; ri < dataRows.length; ri++) {
      final cells = dataRows[ri];
      final isHeader = ri == 0;
      final style = isHeader ? headerStyle : bodyStyle;
      final isLast = ri == dataRows.length - 1;

      final topBorder = ri == 0
          ? BorderSide(color: bc, width: bw)
          : ri == 1
          ? BorderSide(color: bc, width: bw * 2)
          : BorderSide.none;
      final bottomBorder = isLast
          ? BorderSide(color: bc, width: bw)
          : BorderSide.none;

      tableRows.add(
        TableRow(
          decoration: BoxDecoration(color: isHeader ? theme.surface : null),
          children: List.generate(colCount, (ci) {
            final text = ci < cells.length ? cells[ci] : '';
            final isLastCol = ci == colCount - 1;
            return DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: topBorder,
                  bottom: bottomBorder,
                  left: BorderSide(color: bc, width: bw),
                  right: isLastCol
                      ? BorderSide(color: bc, width: bw)
                      : BorderSide.none,
                ),
              ),
              child: Padding(
                padding: cellPad,
                child: Text(text, style: style),
              ),
            );
          }),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW =
            (constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0) - 5;
        return ClipRRect(
          borderRadius: radius,
          child: SizedBox(
            width: availW,
            child: Table(
              border: TableBorder.symmetric(
                inside: BorderSide(color: bc, width: bw),
              ),
              defaultColumnWidth: const FlexColumnWidth(),
              children: tableRows,
            ),
          ),
        );
      },
    );
  }
}
