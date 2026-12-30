import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// A Trigger mention detected within canonical Markdown source.
///
/// The range excludes Markdown syntax such as emphasis or code delimiters, and
/// mentions inside inline code, links, fenced code blocks, tables, and
/// indented code are skipped so Markdown formatting and editing stay intact.
class LdMarkdownTriggerMention {
  const LdMarkdownTriggerMention({
    required this.start,
    required this.end,
    required this.raw,
    required this.trigger,
    required this.character,
  });

  /// Inclusive start offset of the Trigger character in the canonical source.
  final int start;

  /// Exclusive end offset of the Trigger mention in the canonical source.
  final int end;

  /// Raw mention text from [start] to [end].
  final String raw;

  /// The Trigger definition that matched this mention.
  final LdTypeaheadTrigger trigger;

  /// The matched Trigger character sequence.
  final String character;

  /// Offset immediately after the Trigger character sequence.
  int get fragmentStart => start + character.length;

  /// Converts this mention into an [LdQueryToken].
  LdQueryToken toQueryToken() {
    return LdQueryToken(
      start: start,
      end: end,
      raw: raw,
      kind: LdQueryTokenKind.triggerMention,
    );
  }
}

class _MarkdownRange {
  const _MarkdownRange(this.start, this.end);

  final int start;
  final int end;
}

enum _InlinePatternKind {
  footnoteRef,
  image,
  link,
  boldItalic,
  bold,
  italic,
  code,
  strikethrough,
}

final _footnoteRefPattern = RegExp(r'\[\^([^\] \r\n\t]+)\](?!:)');
final _imagePattern = RegExp(r'!\[([^\]]*)\]\(([^)]+)(?:\s+"[^"]*")?\)');
final _linkPattern = RegExp(r'\[([^\]]+)\]\(([^)]+)(?:\s+"[^"]*")?\)');
final _boldItalicPattern = RegExp(r'(\*{3})(.*?)\1');
final _boldPattern = RegExp(r'(\*{2})(.*?)\1');
final _italicPattern = RegExp(r'(\*)(.*?)\1');
final _codePattern = RegExp(r'(`+)(.*?)\1');
final _strikethroughPattern = RegExp(r'(~~)(.*?)\1');
final _headingMarkerPattern = RegExp(r'^ {0,3}(#{1,6})');
final _indentedCodePattern = RegExp(r'^( {4}|\t)');
final _tableRowPattern = RegExp(r'^\|(.+)\|$');

bool _isWhitespace(String char) => char.trim().isEmpty;

bool _isWordCharacter(String character) {
  final code = character.codeUnitAt(0);
  final isDigit = code >= 0x30 && code <= 0x39;
  final isUnderscore = code == 0x5F;
  final isLetter = character.toLowerCase() != character.toUpperCase();
  return isDigit || isUnderscore || isLetter;
}

bool _isAlphanumeric(String character) {
  final code = character.codeUnitAt(0);
  final isDigit = code >= 0x30 && code <= 0x39;
  final isLetter = character.toLowerCase() != character.toUpperCase();
  return isDigit || isLetter;
}

bool _isPunctuation(String character) {
  return !_isWhitespace(character) && !_isAlphanumeric(character);
}

class _UnderscoreEmphasisMatch {
  const _UnderscoreEmphasisMatch({
    required this.start,
    required this.end,
    required this.delimiterLength,
  });

  final int start;
  final int end;
  final int delimiterLength;
}

bool _underscoreFlanking(
  String segment,
  int runStart,
  int runEnd, {
  required bool opening,
}) {
  final before = runStart > 0 ? segment[runStart - 1] : null;
  final after = runEnd < segment.length ? segment[runEnd] : null;
  final beforeWhitespace = before == null || _isWhitespace(before);
  final afterWhitespace = after == null || _isWhitespace(after);
  final beforePunctuation = before != null && _isPunctuation(before);
  final afterPunctuation = after != null && _isPunctuation(after);

  final leftFlanking = !afterWhitespace &&
      (!afterPunctuation || beforeWhitespace || beforePunctuation);
  final rightFlanking = !beforeWhitespace &&
      (!beforePunctuation || afterWhitespace || afterPunctuation);

  if (opening) {
    // CommonMark: `_` may open emphasis when left-flanking and either not
    // right-flanking or preceded by punctuation. This prevents intraword
    // underscores from acting as emphasis delimiters.
    return leftFlanking && (!rightFlanking || beforePunctuation);
  }
  return rightFlanking && (!leftFlanking || afterPunctuation);
}

_UnderscoreEmphasisMatch? _findUnderscoreEmphasis(
  String segment,
  int from,
) {
  var index = from;
  while (index < segment.length) {
    if (segment[index] != '_') {
      index++;
      continue;
    }
    final runStart = index;
    var runEnd = index + 1;
    while (runEnd < segment.length && segment[runEnd] == '_') {
      runEnd++;
    }
    final runLength = runEnd - runStart;
    if (_underscoreFlanking(
      segment,
      runStart,
      runEnd,
      opening: true,
    )) {
      var closeIndex = runEnd;
      while (closeIndex < segment.length) {
        if (segment[closeIndex] != '_') {
          closeIndex++;
          continue;
        }
        final closeStart = closeIndex;
        var closeEnd = closeIndex + 1;
        while (closeEnd < segment.length && segment[closeEnd] == '_') {
          closeEnd++;
        }
        if (closeEnd - closeStart == runLength &&
            _underscoreFlanking(
              segment,
              closeStart,
              closeEnd,
              opening: false,
            )) {
          return _UnderscoreEmphasisMatch(
            start: runStart,
            end: closeEnd,
            delimiterLength: runLength,
          );
        }
        closeIndex = closeEnd;
      }
    }
    index = runEnd;
  }
  return null;
}

bool _isTriggerAllowedAt(
  String text,
  int index,
  LdTypeaheadTriggerConstraint constraint,
) {
  if (constraint == LdTypeaheadTriggerConstraint.none) return true;
  if (index == 0) return true;
  return !_isWordCharacter(text[index - 1]);
}

List<TextRange> _fencedCodeRanges(String text) {
  if (text.isEmpty) return const [];
  final ranges = <TextRange>[];
  final lines = text.split('\n');
  var offset = 0;
  String? fenceChar;
  var fenceLength = 0;
  var fenceStart = 0;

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
        }
      }
    } else {
      final closePattern = RegExp(
        '^[ ]{0,3}${RegExp.escape(fenceChar)}{$fenceLength,}\\s*\$',
      );
      if (closePattern.hasMatch(line)) {
        ranges.add(TextRange(start: fenceStart, end: lineEnd));
        fenceChar = null;
        fenceLength = 0;
      }
    }

    offset = lineEnd + 1;
  }

  if (fenceChar != null) {
    ranges.add(TextRange(start: fenceStart, end: text.length));
  }
  return ranges;
}

bool _lineInFence(int lineStart, List<TextRange> fences) {
  for (final range in fences) {
    if (lineStart >= range.start && lineStart <= range.end) return true;
  }
  return false;
}

bool _inLocalRanges(int index, List<_MarkdownRange> ranges) {
  for (final range in ranges) {
    if (index >= range.start && index < range.end) return true;
  }
  return false;
}

void _collectInlineRanges(
  String segment,
  int baseOffset,
  List<_MarkdownRange> excluded,
  List<_MarkdownRange> delimiters,
  List<_MarkdownRange> openingUnderscoreDelimiters,
) {
  var cursor = 0;
  while (cursor < segment.length) {
    Match? earliest;
    _InlinePatternKind? earliestKind;
    var earliestStart = segment.length;

    void tryPattern(RegExp pattern, _InlinePatternKind kind) {
      final match = pattern.firstMatch(segment.substring(cursor));
      if (match == null) return;
      final matchStart = cursor + match.start;
      if (matchStart < earliestStart) {
        earliestStart = matchStart;
        earliest = match;
        earliestKind = kind;
      }
    }

    tryPattern(_footnoteRefPattern, _InlinePatternKind.footnoteRef);
    tryPattern(_imagePattern, _InlinePatternKind.image);
    tryPattern(_linkPattern, _InlinePatternKind.link);
    tryPattern(_boldItalicPattern, _InlinePatternKind.boldItalic);
    tryPattern(_boldPattern, _InlinePatternKind.bold);
    tryPattern(_italicPattern, _InlinePatternKind.italic);
    tryPattern(_codePattern, _InlinePatternKind.code);
    tryPattern(_strikethroughPattern, _InlinePatternKind.strikethrough);

    final underscore = _findUnderscoreEmphasis(segment, cursor);
    if (underscore != null && underscore.start < earliestStart) {
      final absStart = baseOffset + underscore.start;
      final delimiter = underscore.delimiterLength;
      final matchLength = underscore.end - underscore.start;
      final opening = _MarkdownRange(absStart, absStart + delimiter);
      delimiters.add(opening);
      openingUnderscoreDelimiters.add(opening);
      delimiters.add(
        _MarkdownRange(
          absStart + matchLength - delimiter,
          absStart + matchLength,
        ),
      );
      final innerStart = underscore.start + delimiter;
      final innerEnd = underscore.end - delimiter;
      _collectInlineRanges(
        segment.substring(innerStart, innerEnd),
        baseOffset + innerStart,
        excluded,
        delimiters,
        openingUnderscoreDelimiters,
      );
      cursor = underscore.end;
      continue;
    }

    if (earliest == null) return;
    final absStart = baseOffset + earliestStart;
    final matchLength = earliest!.group(0)!.length;
    switch (earliestKind!) {
      case _InlinePatternKind.footnoteRef:
      case _InlinePatternKind.image:
      case _InlinePatternKind.link:
      case _InlinePatternKind.code:
        excluded.add(_MarkdownRange(absStart, absStart + matchLength));
      case _InlinePatternKind.boldItalic:
      case _InlinePatternKind.bold:
      case _InlinePatternKind.italic:
      case _InlinePatternKind.strikethrough:
        final delimiter = earliest!.group(1)!;
        delimiters.add(_MarkdownRange(absStart, absStart + delimiter.length));
        delimiters.add(
          _MarkdownRange(
            absStart + matchLength - delimiter.length,
            absStart + matchLength,
          ),
        );
        final inner = earliest!.group(2)!;
        _collectInlineRanges(
          inner,
          absStart + delimiter.length,
          excluded,
          delimiters,
          openingUnderscoreDelimiters,
        );
    }
    cursor = earliestStart + matchLength;
  }
}

/// Builds a Markdown-aware [LdQuery] for the canonical Markdown [text].
///
/// Trigger mention Tokens match [ldScanMarkdownTriggerMentions], so mentions
/// inside inline code, links, images, fenced or indented code blocks, and
/// table rows are not reported as Trigger mentions. Non-mention source text
/// stays Free text with exact source ranges, including Markdown delimiters
/// surrounding a mention.
LdQuery ldBuildMarkdownQuery(
  String text,
  Iterable<LdTypeaheadTrigger> triggers,
) {
  final triggerList = triggers.toList(growable: false);
  final baseTokens = LdQuery.parse(text).tokens;
  if (text.isEmpty || baseTokens.isEmpty) {
    return LdQuery(text: text, tokens: const []);
  }
  if (triggerList.isEmpty) {
    return LdQuery(text: text, tokens: List.unmodifiable(baseTokens));
  }
  final mentions = ldScanMarkdownTriggerMentions(text, triggerList);
  if (mentions.isEmpty) {
    return LdQuery(text: text, tokens: List.unmodifiable(baseTokens));
  }

  final tokens = <LdQueryToken>[];
  var mentionIndex = 0;
  for (final base in baseTokens) {
    while (mentionIndex < mentions.length &&
        mentions[mentionIndex].end <= base.start) {
      mentionIndex++;
    }
    var cursor = base.start;
    var nextMention = mentionIndex;
    while (nextMention < mentions.length &&
        mentions[nextMention].start < base.end) {
      final mention = mentions[nextMention];
      if (mention.start > cursor) {
        tokens.add(
          LdQueryToken(
            start: cursor,
            end: mention.start,
            raw: text.substring(cursor, mention.start),
            kind: LdQueryTokenKind.freeText,
            isNegated: base.isNegated && cursor == base.start,
          ),
        );
      }
      tokens.add(
        LdQueryToken(
          start: mention.start,
          end: mention.end,
          raw: mention.raw,
          kind: LdQueryTokenKind.triggerMention,
        ),
      );
      cursor = mention.end;
      nextMention++;
    }
    if (cursor < base.end) {
      tokens.add(
        LdQueryToken(
          start: cursor,
          end: base.end,
          raw: text.substring(cursor, base.end),
          kind: LdQueryTokenKind.freeText,
          isNegated: base.isNegated && cursor == base.start,
        ),
      );
    }
    mentionIndex = nextMention;
    if (base.isIncomplete && tokens.isNotEmpty) {
      final last = tokens.removeLast();
      tokens.add(
        LdQueryToken(
          start: last.start,
          end: last.end,
          raw: last.raw,
          kind: last.kind,
          isNegated: last.isNegated,
          qualifierId: last.qualifierId,
          rawValue: last.rawValue,
          value: last.value,
          isIncomplete: true,
        ),
      );
    }
  }
  return LdQuery(text: text, tokens: List.unmodifiable(tokens));
}

/// Scans [text] for Markdown-aware Trigger mentions.
///
/// Trigger tokens are limited to inline Markdown content: code spans, links,
/// images, footnote references, fenced/indented code blocks, and table rows
/// are skipped, and emphasis/strikethrough delimiters are excluded from token
/// ranges so Markdown rendering is preserved.
List<LdMarkdownTriggerMention> ldScanMarkdownTriggerMentions(
  String text,
  Iterable<LdTypeaheadTrigger> triggers,
) {
  final triggerList = triggers.toList(growable: false);
  if (text.isEmpty || triggerList.isEmpty) return const [];

  final fences = _fencedCodeRanges(text);
  final mentions = <LdMarkdownTriggerMention>[];
  final lines = text.split('\n');
  var lineStart = 0;

  for (final line in lines) {
    final lineEnd = lineStart + line.length;
    if (!_lineInFence(lineStart, fences) &&
        line.isNotEmpty &&
        !_indentedCodePattern.hasMatch(line) &&
        !_tableRowPattern.hasMatch(line)) {
      final excluded = <_MarkdownRange>[];
      final delimiters = <_MarkdownRange>[];
      final openingUnderscoreDelimiters = <_MarkdownRange>[];
      final headingMatch = _headingMarkerPattern.firstMatch(line);
      if (headingMatch != null) {
        final marker = headingMatch.group(1)!;
        final markerStart = headingMatch.end - marker.length;
        excluded.add(
          _MarkdownRange(lineStart + markerStart, lineStart + headingMatch.end),
        );
      }
      _collectInlineRanges(
        line,
        lineStart,
        excluded,
        delimiters,
        openingUnderscoreDelimiters,
      );
      final blocked = [...excluded, ...delimiters]
        ..sort((a, b) => a.start.compareTo(b.start));

      var i = 0;
      while (i < line.length) {
        if (_inLocalRanges(lineStart + i, blocked)) {
          i++;
          continue;
        }

        LdTypeaheadTrigger? matchedTrigger;
        String? matchedCharacter;
        for (final trigger in triggerList) {
          for (final character in trigger.characters) {
            if (character.isEmpty || i + character.length > line.length) {
              continue;
            }
            if (!line.startsWith(character, i)) continue;
            if (matchedCharacter == null ||
                character.length > matchedCharacter.length) {
              matchedTrigger = trigger;
              matchedCharacter = character;
            }
          }
        }

        if (matchedTrigger != null) {
          final absoluteIndex = lineStart + i;
          final allowedByConstraint = _isTriggerAllowedAt(
            text,
            absoluteIndex,
            matchedTrigger.constraint,
          );
          final delimiterBefore =
              i > 0 &&
              line[i - 1] == '_' &&
              _inLocalRanges(
                lineStart + i - 1,
                openingUnderscoreDelimiters,
              );
          if (allowedByConstraint || delimiterBefore) {
            var end = i + matchedCharacter!.length;
            while (end < line.length &&
                !_isWhitespace(line[end]) &&
                !_inLocalRanges(lineStart + end, blocked)) {
              end++;
            }
            mentions.add(
              LdMarkdownTriggerMention(
                start: absoluteIndex,
                end: lineStart + end,
                raw: text.substring(absoluteIndex, lineStart + end),
                trigger: matchedTrigger,
                character: matchedCharacter,
              ),
            );
            i = end;
            continue;
          }
        }
        i++;
      }
    }
    lineStart = lineEnd + 1;
  }

  mentions.sort((a, b) => a.start.compareTo(b.start));
  return mentions;
}

bool _isClosingMarkdownDelimiter(String character) {
  return character == '*' || character == '_' || character == '~';
}

/// Resolves a Trigger completion context at [caret] in Markdown source.
///
/// Only Markdown-aware Trigger mentions are considered, so completion does not
/// activate inside code, links, or fenced blocks. When the caret sits after
/// closing emphasis delimiters of the active mention, the context still targets
/// the mention content so accepting preserves those delimiters.
LdTypeaheadCompletionContext? ldResolveMarkdownTriggerCompletion({
  required String text,
  required int caret,
  required Iterable<LdTypeaheadTrigger> triggers,
}) {
  final safeCaret = caret.clamp(0, text.length);
  final mentions = ldScanMarkdownTriggerMentions(text, triggers);
  for (final mention in mentions.reversed) {
    final fragmentStart = mention.fragmentStart;
    if (safeCaret < fragmentStart) continue;
    if (safeCaret <= mention.end) {
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.trigger,
        start: mention.start,
        end: mention.end,
        caret: safeCaret,
        fragment: text.substring(fragmentStart, safeCaret),
        triggerCharacter: mention.character,
        trigger: mention.trigger,
      );
    }
    final trailing = text.substring(mention.end, safeCaret);
    if (trailing.isNotEmpty &&
        trailing.split('').every(_isClosingMarkdownDelimiter)) {
      return LdTypeaheadCompletionContext(
        type: LdTypeaheadCompletionType.trigger,
        start: mention.start,
        end: mention.end,
        caret: safeCaret,
        fragment: text.substring(fragmentStart, mention.end),
        triggerCharacter: mention.character,
        trigger: mention.trigger,
      );
    }
  }
  return null;
}
