import 'package:characters/characters.dart';

import 'charcode.dart';

/// Maximum number of grapheme clusters in a captured excerpt, including the
/// trailing ellipsis.
const int _kMaxExcerptGraphemes = 200;

/// Characters that must be backslash-escaped when an excerpt is embedded in
/// markdown link text.
const String _escapeChars = r'\`*_[]<>&~|';

/// ASCII punctuation, matching CommonMark's backslash-escape set.
const String _asciiPunctuation = r'''!"#$%&'()*+,-./:;<=>?@[\]^_`{|}~''';

/// A reference token embedded in prompt or transcript text.
///
/// Supported forms:
/// * File reference: `@<path>`, `@<path>:<line>`, `@<path>:<line>-<endLine>`
/// * Quoted-text reference: `[<excerpt>](#ld-ref:<messageId>)`
sealed class LdReference {
  const LdReference();

  /// Renders this reference as its literal token string.
  String toToken();

  /// Scans [text] for every reference token, in source order.
  static List<LdReference> parseAll(String text) =>
      ReferenceScanner.parseAll(text);

  /// Parses [text] as a single reference token, ignoring surrounding
  /// whitespace. Returns `null` when [text] is not exactly one token.
  static LdReference? tryParse(String text) => ReferenceScanner.tryParse(text);

  /// Captures [selection] as a quoted-text reference for [messageId].
  ///
  /// Whitespace runs (including newlines) are collapsed to a single space,
  /// leading/trailing whitespace is stripped, and long selections are
  /// truncated grapheme-safely with a trailing ellipsis.
  static LdTextReference capture({
    required String messageId,
    required String selection,
  }) {
    final collapsed = selection.replaceAll(RegExp(r'\s+'), ' ').trim();
    final characters = collapsed.characters;
    final String excerpt;
    if (characters.length <= _kMaxExcerptGraphemes) {
      excerpt = collapsed;
    } else {
      excerpt = '${characters.take(_kMaxExcerptGraphemes - 1).string}…';
    }
    return LdTextReference(messageId: messageId, excerpt: excerpt);
  }
}

/// A reference to a file (optionally a line or inclusive line range).
final class LdFileReference extends LdReference {
  final String path;
  final int? line;
  final int? endLine;

  const LdFileReference({required this.path, this.line, this.endLine});

  @override
  String toToken() {
    final buffer = StringBuffer('@$path');
    if (line != null) {
      buffer.write(':$line');
      if (endLine != null) {
        buffer.write('-$endLine');
      }
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LdFileReference &&
          other.path == path &&
          other.line == line &&
          other.endLine == endLine;

  @override
  int get hashCode => Object.hash(LdFileReference, path, line, endLine);

  @override
  String toString() =>
      'LdFileReference(path: $path, line: $line, endLine: $endLine)';
}

/// A reference to a quoted excerpt in a message with [messageId].
final class LdTextReference extends LdReference {
  final String messageId;
  final String excerpt;

  const LdTextReference({required this.messageId, required this.excerpt});

  @override
  String toToken() {
    final escaped = ReferenceScanner._escapeExcerpt(excerpt);
    return '[$escaped](#ld-ref:${ReferenceScanner._encodeMessageId(messageId)})';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LdTextReference &&
          other.messageId == messageId &&
          other.excerpt == excerpt;

  @override
  int get hashCode => Object.hash(LdTextReference, messageId, excerpt);

  @override
  String toString() =>
      'LdTextReference(messageId: $messageId, excerpt: $excerpt)';
}

/// A reference token found in [text] at [start]..[end].
class ReferenceMatch {
  const ReferenceMatch({
    required this.reference,
    required this.start,
    required this.end,
    required this.token,
  });

  final LdReference reference;
  final int start;
  final int end;
  final String token;
}

/// Locates reference tokens in raw source text.
class ReferenceScanner {
  const ReferenceScanner._();

  static final RegExp _wordOrAt = RegExp(r'[\w@]');
  static final RegExp _wordChar = RegExp(r'[\w]');

  static const String _trailingPathPunctuation = '.,;:!?)]}\'"`*~_>';

  /// Scans [text] for every reference token, in source order.
  static List<LdReference> parseAll(String text) {
    final references = <LdReference>[];
    var index = 0;
    while (index < text.length) {
      final match = matchAt(text, index);
      if (match != null) {
        references.add(match.reference);
        index = match.end;
      } else {
        index++;
      }
    }
    return references;
  }

  /// Parses [text] as a single reference token, ignoring surrounding
  /// whitespace.
  static LdReference? tryParse(String text) {
    final trimmed = text.trim();
    final match = matchAt(trimmed, 0);
    if (match == null || match.end != trimmed.length) return null;
    return match.reference;
  }

  /// Attempts to match a reference token starting at [index] in [text].
  static ReferenceMatch? matchAt(String text, int index) {
    if (index < 0 || index >= text.length) return null;
    final code = text.codeUnitAt(index);
    if (code == $at) return _matchFile(text, index);
    if (code == $lbracket) return _matchText(text, index);
    return null;
  }

  static ReferenceMatch? _matchFile(String text, int index) {
    if (index > 0 && _wordOrAt.hasMatch(text[index - 1])) return null;

    var pathEnd = index + 1;
    final pathStart = pathEnd;
    while (pathEnd < text.length) {
      final code = text.codeUnitAt(pathEnd);
      if (_isWhitespace(code) || code == $colon || code == $at) break;
      pathEnd++;
    }
    if (pathEnd == pathStart) return null;
    final scannedPathEnd = pathEnd;

    // Exclude trailing punctuation from the path.
    while (pathEnd > pathStart &&
        _trailingPathPunctuation.contains(text[pathEnd - 1])) {
      pathEnd--;
    }
    if (pathEnd == pathStart) return null;

    var path = text.substring(pathStart, pathEnd);
    while (path.startsWith('./')) {
      path = path.substring(2);
    }
    if (!_hasExtension(path)) return null;

    var end = pathEnd;
    int? line;
    int? endLine;

    if (pathEnd == scannedPathEnd &&
        pathEnd < text.length &&
        text.codeUnitAt(pathEnd) == $colon) {
      var cursor = pathEnd + 1;
      final lineStart = cursor;
      while (cursor < text.length && _isDigit(text.codeUnitAt(cursor))) {
        cursor++;
      }
      if (cursor > lineStart) {
        final parsedLine = int.tryParse(text.substring(lineStart, cursor));
        if (parsedLine == null || parsedLine < 1) return null;
        line = parsedLine;
        end = cursor;

        if (cursor < text.length && text.codeUnitAt(cursor) == 0x2D) {
          var rangeCursor = cursor + 1;
          final rangeStart = rangeCursor;
          while (rangeCursor < text.length &&
              _isDigit(text.codeUnitAt(rangeCursor))) {
            rangeCursor++;
          }
          if (rangeCursor > rangeStart) {
            final parsedEnd = int.tryParse(
              text.substring(rangeStart, rangeCursor),
            );
            if (parsedEnd == null || parsedEnd < parsedLine) return null;
            endLine = parsedEnd;
            end = rangeCursor;
          }
        }
      }
    }

    final token = text.substring(index, end);
    final reference = LdFileReference(path: path, line: line, endLine: endLine);
    return ReferenceMatch(
      reference: reference,
      start: index,
      end: end,
      token: token,
    );
  }

  static ReferenceMatch? _matchText(String text, int index) {
    var cursor = index + 1;
    while (cursor < text.length) {
      final code = text.codeUnitAt(cursor);
      if (code == $backslash) {
        if (cursor + 1 >= text.length) return null;
        cursor += 2;
        continue;
      }
      if (code == $lf || code == $cr) return null;
      if (code == $rbracket) break;
      cursor++;
    }
    if (cursor >= text.length || text.codeUnitAt(cursor) != $rbracket) {
      return null;
    }

    final closeBracket = cursor;
    const marker = '](#ld-ref:';
    if (!text.startsWith(marker, closeBracket)) return null;

    final destinationStart = closeBracket + marker.length;
    final closingParen = _findClosingParen(text, destinationStart);
    if (closingParen == null) return null;

    final encodedId = text.substring(destinationStart, closingParen);
    final String messageId;
    try {
      messageId = Uri.decodeComponent(encodedId);
    } catch (_) {
      return null;
    }

    final excerpt = _unescapeExcerpt(text.substring(index + 1, closeBracket));
    if (excerpt.contains('\n') || excerpt.contains('\r')) return null;

    final reference = LdTextReference(messageId: messageId, excerpt: excerpt);
    final end = closingParen + 1;
    return ReferenceMatch(
      reference: reference,
      start: index,
      end: end,
      token: text.substring(index, end),
    );
  }

  static int? _findClosingParen(String text, int destinationStart) {
    var cursor = destinationStart;
    var depth = 1;
    int? lastParenInLine;
    while (cursor < text.length) {
      final code = text.codeUnitAt(cursor);
      if (code == $lf || code == $cr) break;
      if (code == $lparen) {
        depth++;
      } else if (code == $rparen) {
        lastParenInLine = cursor;
        depth--;
        if (depth == 0) {
          if (_isTokenBoundary(text, cursor + 1)) return cursor;
          // An unbalanced `)` inside an encoded id: keep scanning.
          depth = 1;
        } else if (depth < 0) {
          depth = 1;
        }
      }
      cursor++;
    }
    // Handles an encoded id containing an unmatched `(`.
    return lastParenInLine;
  }

  static bool _isTokenBoundary(String text, int index) {
    if (index >= text.length) return true;
    final code = text.codeUnitAt(index);
    if (_isWhitespace(code)) return true;
    return !_wordChar.hasMatch(text[index]);
  }

  static bool _hasExtension(String path) {
    final slash = path.lastIndexOf('/');
    final name = slash < 0 ? path : path.substring(slash + 1);
    final dot = name.lastIndexOf('.');
    return dot > 0 && dot < name.length - 1;
  }

  static bool _isWhitespace(int code) =>
      code == 0x20 ||
      code == 0x09 ||
      code == 0x0A ||
      code == 0x0D ||
      code == 0x0B ||
      code == 0x0C;

  static bool _isDigit(int code) => code >= 0x30 && code <= 0x39;

  /// Percent-encodes [messageId] so it survives inside a Markdown link
  /// destination, including parentheses which `Uri.encodeComponent` leaves
  /// unescaped.
  static String _encodeMessageId(String messageId) => Uri.encodeComponent(
    messageId,
  ).replaceAll('(', '%28').replaceAll(')', '%29');

  static String _escapeExcerpt(String excerpt) {
    final normalized = excerpt.replaceAll(RegExp(r'\r\n|\r|\n'), ' ');
    final buffer = StringBuffer();
    for (final rune in normalized.runes) {
      final character = String.fromCharCode(rune);
      if (_escapeChars.contains(character)) {
        buffer.write('\\');
      }
      buffer.write(character);
    }
    return buffer.toString();
  }

  static String _unescapeExcerpt(String raw) {
    if (!raw.contains(r'\')) return raw;
    final buffer = StringBuffer();
    var start = 0;
    var cursor = 0;
    while (cursor < raw.length) {
      if (raw.codeUnitAt(cursor) == $backslash && cursor + 1 < raw.length) {
        final next = raw[cursor + 1];
        if (_asciiPunctuation.contains(next)) {
          buffer.write(raw.substring(start, cursor));
          buffer.write(next);
          cursor += 2;
          start = cursor;
          continue;
        }
      }
      cursor++;
    }
    if (start < raw.length) buffer.write(raw.substring(start));
    return buffer.toString();
  }
}
