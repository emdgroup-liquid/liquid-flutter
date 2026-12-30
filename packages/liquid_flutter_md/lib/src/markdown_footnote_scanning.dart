/// Code-aware helpers for footnote label discovery and insertion defaults.
///
/// Scanning ignores fenced code blocks and inline code spans so syntax
/// examples such as `` `[^label]: ...` `` do not count as real footnote
/// references or definitions.
library;

final RegExp _footnoteTokenPattern = RegExp(r'\[\^([^\]]+)\]');
final RegExp _footnoteReferencePattern = RegExp(r'\[\^([^\]]+)\](?!:)');
final RegExp _footnoteDefinitionPattern = RegExp(
  r'^[ ]{0,3}\[\^([^\] \r\n\t]+)\]:',
  multiLine: true,
);
final RegExp _fenceOpenPattern = RegExp(r'^[ ]{0,3}(`{3,}|~{3,})');

String _maskFencedCode(String source) {
  if (source.isEmpty) return source;
  final buffer = StringBuffer();
  final lines = source.split('\n');
  String? fenceChar;
  var fenceLength = 0;

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    var fenced = fenceChar != null;

    if (fenceChar == null) {
      final match = _fenceOpenPattern.firstMatch(line);
      if (match != null) {
        final run = match.group(1)!;
        final char = run[0];
        final rest = line.substring(match.end);
        final isBacktickRunWithBackticksInInfo =
            char == '`' && rest.contains('`');
        if (!isBacktickRunWithBackticksInInfo) {
          fenceChar = char;
          fenceLength = run.length;
          fenced = true;
        }
      }
    } else {
      final closePattern = RegExp(
        '^[ ]{0,3}${RegExp.escape(fenceChar)}{$fenceLength,}\\s*\$',
      );
      if (closePattern.hasMatch(line)) {
        fenceChar = null;
        fenceLength = 0;
        fenced = true;
      }
    }

    buffer.write(fenced ? ' ' * line.length : line);
    if (i < lines.length - 1) buffer.write('\n');
  }

  return buffer.toString();
}

String _maskInlineCode(String source) {
  if (!source.contains('`')) return source;
  final chars = source.split('');
  var i = 0;
  while (i < chars.length) {
    if (chars[i] != '`') {
      i++;
      continue;
    }

    var runEnd = i;
    while (runEnd < chars.length && chars[runEnd] == '`') {
      runEnd++;
    }
    final runLength = runEnd - i;
    var search = runEnd;
    var closeStart = -1;
    while (search < chars.length) {
      if (chars[search] != '`') {
        search++;
        continue;
      }
      var closeEnd = search;
      while (closeEnd < chars.length && chars[closeEnd] == '`') {
        closeEnd++;
      }
      if (closeEnd - search == runLength) {
        closeStart = search;
        break;
      }
      search = closeEnd;
    }

    if (closeStart == -1) {
      i = runEnd;
      continue;
    }

    for (var j = i; j < closeStart + runLength; j++) {
      if (chars[j] != '\n') chars[j] = ' ';
    }
    i = closeStart + runLength;
  }
  return chars.join();
}

String _withoutCode(String source) => _maskInlineCode(_maskFencedCode(source));

Set<String> _labelsInCleanText(String text) => {
  for (final match in _footnoteTokenPattern.allMatches(text))
    match.group(1)!.trim().toLowerCase(),
};

int _ordinalCountInCleanText(String text) {
  final defined = {
    for (final match in _footnoteDefinitionPattern.allMatches(text))
      match.group(1)!.trim().toLowerCase(),
  };
  final referenced = <String>{};
  for (final match in _footnoteReferencePattern.allMatches(text)) {
    final label = match.group(1)!.trim().toLowerCase();
    if (defined.contains(label)) referenced.add(label);
  }
  return referenced.length;
}

/// Footnote labels used by references or definitions outside code.
Set<String> footnoteLabelsInSource(String source) =>
    _labelsInCleanText(_withoutCode(source));

/// Whether [label] is already used by a footnote outside code.
bool isFootnoteLabelUsedInSource(String source, String label) =>
    footnoteLabelsInSource(source).contains(label.trim().toLowerCase());

/// The next numeric label suggestion above the rendered footnote count and
/// unused raw numeric labels.
int nextFootnoteLabelInSource(String source) {
  final text = _withoutCode(source);
  final used = <int>{};
  for (final match in _footnoteTokenPattern.allMatches(text)) {
    final value = int.tryParse(match.group(1)!.trim());
    if (value != null && value > 0) used.add(value);
  }
  // Start above the rendered footnote count so the suggested label does not
  // collide with a visible footnote number rendered from a non-numeric label
  // such as `[^bignote]`.
  var next = _ordinalCountInCleanText(text) + 1;
  while (used.contains(next)) {
    next++;
  }
  return next;
}
