import '../ast.dart';
import '../charcode.dart';
import '../inline_parser.dart';
import '../reference.dart';
import 'inline_syntax.dart';

/// Parses file reference tokens (`@path`, `@path:line`, `@path:line-endLine`)
/// into `ld-ref` elements.
///
/// The element carries `kind`, `path`, `line` and `endLine` attributes and
/// keeps the literal token as a child [Text] node so renderers that do not
/// understand `ld-ref` still display the original token.
class ReferenceSyntax extends InlineSyntax {
  ReferenceSyntax() : super('@', startCharacter: $at);

  @override
  bool tryMatch(InlineParser parser, [int? startMatchPos]) {
    final pos = startMatchPos ?? parser.pos;
    if (pos >= parser.source.length) return false;
    if (parser.source.codeUnitAt(pos) != $at) return false;
    // File references inside link text are left as literal text.
    if (parser.hasOpenLink) return false;

    final match = ReferenceScanner.matchAt(parser.source, pos);
    if (match == null) return false;
    final reference = match.reference;
    if (reference is! LdFileReference) return false;

    parser.writeText();
    final sourceOffset = parser.baseOffset + pos;
    final sourceLength = match.end - pos;
    final literal = Text(match.token)
      ..sourceOffset = sourceOffset
      ..sourceLength = sourceLength;
    final element = Element('ld-ref', [literal]);
    element.attributes['kind'] = 'file';
    element.attributes['path'] = reference.path;
    if (reference.line != null) {
      element.attributes['line'] = '${reference.line}';
    }
    if (reference.endLine != null) {
      element.attributes['endLine'] = '${reference.endLine}';
    }
    element.sourceOffset = sourceOffset;
    element.sourceLength = sourceLength;
    parser.addNode(element);
    parser.consume(sourceLength);
    return true;
  }

  @override
  bool onMatch(InlineParser parser, Match match) => false;
}
