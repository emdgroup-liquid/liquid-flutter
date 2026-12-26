import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:material_ui/material_ui.dart';

import 'ld_reference_chip.dart';

/// Hidden style used for the source characters covered by a reference chip.
const TextStyle _hiddenReferenceStyle = TextStyle(
  fontSize: 0.001,
  height: 0.001,
  letterSpacing: 0,
  wordSpacing: 0,
  color: Color(0x00000000),
);

/// A [TextEditingController] that renders parsed prompt references as inline
/// [LdReferenceChip]s inside a text field.
///
/// Hosts own this controller and pass it to `LdComposeBar(controller:)`.
/// References are inserted through [insertFileReference] and
/// [insertTextReference]; editing operations that intersect a reference remove
/// the whole token atomically.
class LdReferenceEditingController extends TextEditingController {
  LdReferenceEditingController({super.text});

  /// Called when the user taps a rendered reference chip.
  void Function(LdReference reference)? onTap;

  bool _transforming = false;
  String? _referencesCacheText;
  List<LdReference>? _referencesCache;

  /// The parsed references currently present in [text], in source order,
  /// deduplicated and cached per text value.
  List<LdReference> get references {
    final source = text;
    if (_referencesCacheText == source) return _referencesCache!;

    final unique = <LdReference>[];
    for (final reference in LdReference.parseAll(source)) {
      if (!unique.contains(reference)) unique.add(reference);
    }
    final result = List<LdReference>.unmodifiable(unique);
    _referencesCacheText = source;
    _referencesCache = result;
    return result;
  }

  /// Inserts a file reference at the caret or replaces the current selection.
  ///
  /// A leading space is added when the insertion point is adjacent to a
  /// non-whitespace character, and a trailing space follows the token. The
  /// caret is placed after the inserted text. The keystroke is ignored when
  /// the resulting token would not parse back to [path], [line], [endLine].
  void insertFileReference(String path, {int? line, int? endLine}) {
    _insertReference(LdFileReference(path: path, line: line, endLine: endLine));
  }

  /// Inserts a quoted-text reference at the caret or replaces the current
  /// selection.
  ///
  /// The insertion is ignored when the resulting token would not parse back
  /// to [reference].
  void insertTextReference(LdTextReference reference) {
    _insertReference(reference);
  }

  void _insertReference(LdReference reference) {
    final token = reference.toToken();
    final source = text;
    final selection = value.selection;
    int start;
    int end;
    if (selection.isValid) {
      start = selection.start.clamp(0, source.length);
      end = selection.end.clamp(0, source.length);
    } else {
      start = source.length;
      end = source.length;
    }

    // Expand the replacement range over any existing token it intersects so
    // inserting never leaves a broken token fragment behind.
    var expandedStart = start;
    var expandedEnd = end;
    for (final match in _scanMatches(source)) {
      final intersects = start == end
          ? start > match.start && start < match.end
          : start < match.end && end > match.start;
      if (!intersects) continue;
      if (match.start < expandedStart) expandedStart = match.start;
      if (match.end > expandedEnd) expandedEnd = match.end;
    }

    final needsLeading =
        expandedStart > 0 &&
        !_isWhitespace(source.codeUnitAt(expandedStart - 1));
    final insertion = '${needsLeading ? ' ' : ''}$token ';
    final tokenStart = expandedStart + (needsLeading ? 1 : 0);
    final updated = source.replaceRange(expandedStart, expandedEnd, insertion);

    // Validate the complete resulting text before committing.
    final match = ReferenceScanner.matchAt(updated, tokenStart);
    final parsed = LdReference.parseAll(updated);
    if (match == null ||
        match.reference != reference ||
        match.token != token ||
        !parsed.contains(reference)) {
      return;
    }

    _transforming = true;
    try {
      value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(
          offset: tokenStart + token.length + 1,
        ),
      );
    } finally {
      _transforming = false;
    }
  }

  static bool _isWhitespace(int codeUnit) =>
      codeUnit == 0x20 ||
      codeUnit == 0x09 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D ||
      codeUnit == 0x0B ||
      codeUnit == 0x0C;

  @override
  set value(TextEditingValue newValue) {
    if (_transforming) {
      super.value = newValue;
      return;
    }

    final oldValue = value;
    final oldText = oldValue.text;
    final newText = newValue.text;
    if (oldText == newText) {
      super.value = newValue.copyWith(
        selection: _snapCollapsedSelection(
          newValue.selection,
          oldValue.selection,
          _scanMatches(oldText),
        ),
      );
      return;
    }

    final tokens = _scanMatches(oldText);
    if (tokens.isEmpty) {
      super.value = newValue;
      return;
    }

    final edit = _resolveEdit(oldValue, newValue);

    var expandedStart = edit.start;
    var expandedEnd = edit.end;
    for (final match in tokens) {
      final intersects = edit.start == edit.end
          ? edit.start > match.start && edit.start < match.end
          : edit.start < match.end && edit.end > match.start;
      if (!intersects) continue;
      if (match.start < expandedStart) expandedStart = match.start;
      if (match.end > expandedEnd) expandedEnd = match.end;
    }

    if (expandedStart == edit.start && expandedEnd == edit.end) {
      super.value = newValue;
      return;
    }

    final correctedText =
        oldText.substring(0, expandedStart) +
        edit.inserted +
        oldText.substring(expandedEnd);
    final mappedSelection = _mapSelectionAfterExpansion(
      newValue.selection,
      editStart: edit.start,
      editEnd: edit.end,
      insertedLength: edit.inserted.length,
      expandedStart: expandedStart,
      expandedEnd: expandedEnd,
    );

    _transforming = true;
    try {
      value = TextEditingValue(
        text: correctedText,
        selection: _snapCollapsedSelection(
          mappedSelection,
          oldValue.selection,
          _scanMatches(correctedText),
        ),
      );
    } finally {
      _transforming = false;
    }
  }

  /// Keeps a collapsed caret from landing inside a token's hidden characters.
  ///
  /// The token is rendered as a single chip, so an interior caret would look
  /// like it sits at the chip edge while any edit there expands to whole-token
  /// removal. Moving into a token jumps to the edge in the direction of
  /// travel: step left onto the token's start, step right onto its end.
  static TextSelection _snapCollapsedSelection(
    TextSelection selection,
    TextSelection previousSelection,
    List<ReferenceMatch> matches,
  ) {
    if (!selection.isValid || !selection.isCollapsed) return selection;
    if (!previousSelection.isValid) return selection;

    final offset = selection.baseOffset;
    for (final match in matches) {
      if (offset <= match.start || offset >= match.end) continue;
      int snapped;
      if (previousSelection.isCollapsed) {
        final previous = previousSelection.baseOffset;
        if (offset < previous) {
          snapped = match.start;
        } else if (offset > previous) {
          snapped = match.end;
        } else {
          snapped = offset - match.start <= match.end - offset
              ? match.start
              : match.end;
        }
      } else {
        snapped = selection.affinity == TextAffinity.upstream
            ? match.start
            : match.end;
      }
      if (snapped == offset) return selection;
      return TextSelection.collapsed(offset: snapped);
    }
    return selection;
  }

  static ({int start, int end, String inserted}) _resolveEdit(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final oldText = oldValue.text;
    final newText = newValue.text;
    final selection = oldValue.selection;

    if (selection.isValid && !selection.isCollapsed) {
      final start = selection.start.clamp(0, oldText.length);
      final end = selection.end.clamp(0, oldText.length);
      final insertedLength = newText.length - (oldText.length - (end - start));
      if (insertedLength >= 0 &&
          newText.length >= start + insertedLength &&
          newText.substring(0, start) == oldText.substring(0, start) &&
          newText.substring(start + insertedLength) == oldText.substring(end)) {
        return (
          start: start,
          end: end,
          inserted: newText.substring(start, start + insertedLength),
        );
      }
    }

    if (selection.isValid && selection.isCollapsed) {
      final caret = selection.baseOffset.clamp(0, oldText.length);
      if (oldText.length == newText.length + 1) {
        final candidates = <int>[];
        if (caret > 0 && _removingCharEquals(oldText, caret - 1, newText)) {
          candidates.add(caret - 1);
        }
        if (caret < oldText.length &&
            _removingCharEquals(oldText, caret, newText)) {
          candidates.add(caret);
        }
        if (candidates.isNotEmpty) {
          var removedIndex = candidates.first;
          if (candidates.length > 1) {
            final newSelection = newValue.selection;
            if (newSelection.isValid && newSelection.isCollapsed) {
              if (newSelection.baseOffset == caret) {
                removedIndex = caret;
              } else if (newSelection.baseOffset == caret - 1) {
                removedIndex = caret - 1;
              }
            }
          }
          return (start: removedIndex, end: removedIndex + 1, inserted: '');
        }
      }

      final insertedLength = newText.length - oldText.length;
      if (insertedLength >= 0 &&
          oldText.substring(0, caret) == newText.substring(0, caret) &&
          oldText.substring(caret) ==
              newText.substring(caret + insertedLength)) {
        return (
          start: caret,
          end: caret,
          inserted: newText.substring(caret, caret + insertedLength),
        );
      }
    }

    var prefix = 0;
    final minLength = oldText.length < newText.length
        ? oldText.length
        : newText.length;
    while (prefix < minLength &&
        oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
      prefix++;
    }
    var oldEnd = oldText.length;
    var newEnd = newText.length;
    while (oldEnd > prefix &&
        newEnd > prefix &&
        oldText.codeUnitAt(oldEnd - 1) == newText.codeUnitAt(newEnd - 1)) {
      oldEnd--;
      newEnd--;
    }
    return (
      start: prefix,
      end: oldEnd,
      inserted: newText.substring(prefix, newEnd),
    );
  }

  static bool _removingCharEquals(String oldText, int index, String newText) {
    return oldText.substring(0, index) + oldText.substring(index + 1) ==
        newText;
  }

  static TextSelection _mapSelectionAfterExpansion(
    TextSelection selection, {
    required int editStart,
    required int editEnd,
    required int insertedLength,
    required int expandedStart,
    required int expandedEnd,
  }) {
    if (!selection.isValid) return selection;

    int map(int offset) {
      if (offset <= editStart) {
        return offset <= expandedStart ? offset : expandedStart;
      }
      final insertedEnd = editStart + insertedLength;
      if (offset <= insertedEnd) {
        return expandedStart + (offset - editStart);
      }
      final oldOffset = editEnd + (offset - insertedEnd);
      if (oldOffset <= expandedEnd) {
        return expandedStart + insertedLength;
      }
      return expandedStart + insertedLength + (oldOffset - expandedEnd);
    }

    return selection.copyWith(
      baseOffset: map(selection.baseOffset),
      extentOffset: map(selection.extentOffset),
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // Pass through to the engine while an IME composing region is active.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final source = text;
    if (source.isEmpty) return TextSpan(style: style, text: '');

    final matches = _scanMatches(source);
    if (matches.isEmpty) return TextSpan(style: style, text: source);

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: source.substring(cursor, match.start), style: style),
        );
      }
      final tokenLength = match.end - match.start;
      if (tokenLength > 1) {
        spans.add(
          TextSpan(
            text: source.substring(match.start + 1, match.end),
            style: _hiddenReferenceStyle,
          ),
        );
      }
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: LdReferenceChip(
            reference: match.reference,
            onTap: onTap == null ? null : () => onTap!(match.reference),
            onDismiss: () => _removeRange(match.start, match.end),
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < source.length) {
      spans.add(TextSpan(text: source.substring(cursor), style: style));
    }

    return TextSpan(style: style, children: spans);
  }

  void _removeRange(int start, int end) {
    final source = text;
    if (start < 0 || end > source.length || start >= end) return;

    final updated = source.replaceRange(start, end, '');
    final selection = value.selection;
    final mappedSelection = selection.isValid
        ? selection.copyWith(
            baseOffset: _mapOffsetAfterRemoval(
              selection.baseOffset,
              start,
              end,
            ),
            extentOffset: _mapOffsetAfterRemoval(
              selection.extentOffset,
              start,
              end,
            ),
          )
        : selection;

    _transforming = true;
    try {
      value = TextEditingValue(text: updated, selection: mappedSelection);
    } finally {
      _transforming = false;
    }
  }

  static int _mapOffsetAfterRemoval(int offset, int start, int end) {
    if (offset <= start) return offset;
    if (offset >= end) return offset - (end - start);
    return start;
  }

  static List<ReferenceMatch> _scanMatches(String source) {
    final matches = <ReferenceMatch>[];
    var index = 0;
    while (index < source.length) {
      final match = ReferenceScanner.matchAt(source, index);
      if (match != null) {
        matches.add(match);
        index = match.end;
      } else {
        index++;
      }
    }
    return matches;
  }
}
