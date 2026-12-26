import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:liquid_flutter_md/src/markdown/markdown.dart' as md;

List<md.Node> _parseWithReferences(String source) {
  final document = md.Document(
    extensionSet: md.ExtensionSet.gitHubWebWithReferences,
    encodeHtml: false,
  );
  return document.parse(source);
}

Iterable<md.Element> _descendants(md.Node node, String tag) sync* {
  if (node is md.Element) {
    if (node.tag == tag) yield node;
    for (final child in node.children ?? const <md.Node>[]) {
      yield* _descendants(child, tag);
    }
  }
}

void main() {
  group('file references', () {
    test('token round-trips path, line and line range', () {
      const pathOnly = LdFileReference(path: 'lib/src/event.tl');
      const line = LdFileReference(path: 'lib/src/event.tl', line: 19);
      const range = LdFileReference(
        path: 'lib/src/event.tl',
        line: 19,
        endLine: 24,
      );

      expect(pathOnly.toToken(), '@lib/src/event.tl');
      expect(line.toToken(), '@lib/src/event.tl:19');
      expect(range.toToken(), '@lib/src/event.tl:19-24');

      expect(LdReference.tryParse(pathOnly.toToken()), pathOnly);
      expect(LdReference.tryParse(line.toToken()), line);
      expect(LdReference.tryParse(range.toToken()), range);
      expect(LdReference.parseAll(line.toToken()), [line]);
      expect(LdReference.parseAll(range.toToken()), [range]);
    });

    test('strips a leading ./ from the path', () {
      final refs = LdReference.parseAll('see @./lib/a.dart:19');
      expect(refs, [const LdFileReference(path: 'lib/a.dart', line: 19)]);
      expect(refs.single.toToken(), '@lib/a.dart:19');
    });

    test('rejects email-like, extension-less and invalid line tokens', () {
      expect(LdReference.parseAll('user@host.com'), isEmpty);
      expect(LdReference.parseAll('contact user@host.com today'), isEmpty);
      expect(LdReference.parseAll('@word'), isEmpty);
      expect(LdReference.parseAll('@file'), isEmpty);
      expect(LdReference.parseAll('@lib/file'), isEmpty);
      expect(LdReference.parseAll('@lib/a.dart:0'), isEmpty);
      expect(LdReference.parseAll('@lib/a.dart:19-12'), isEmpty);
      expect(LdReference.parseAll('@@lib/a.dart:19'), isEmpty);
    });

    test('excludes trailing punctuation', () {
      expect(LdReference.parseAll('@lib/a.dart,'), [
        const LdFileReference(path: 'lib/a.dart'),
      ]);
      expect(LdReference.parseAll('see (@lib/a.dart:19).'), [
        const LdFileReference(path: 'lib/a.dart', line: 19),
      ]);
      expect(LdReference.parseAll('**@lib/a.dart:19**'), [
        const LdFileReference(path: 'lib/a.dart', line: 19),
      ]);
      expect(LdReference.parseAll('@lib/a.dart:19,'), [
        const LdFileReference(path: 'lib/a.dart', line: 19),
      ]);
    });

    test('scans multiple references in source order', () {
      final refs = LdReference.parseAll(
        'Check @lib/a.dart:19 and [note](#ld-ref:msg-1) then @lib/b.dart.',
      );
      expect(refs, [
        const LdFileReference(path: 'lib/a.dart', line: 19),
        const LdTextReference(messageId: 'msg-1', excerpt: 'note'),
        const LdFileReference(path: 'lib/b.dart'),
      ]);
    });
  });

  group('text references', () {
    test('token round-trips ids with reserved characters', () {
      const expectedTokens = {
        'msg 1': '[quoted text](#ld-ref:msg%201)',
        'msg(1)': '[quoted text](#ld-ref:msg%281%29)',
        'msg()': '[quoted text](#ld-ref:msg%28%29)',
        'a)b': '[quoted text](#ld-ref:a%29b)',
        'a(b': '[quoted text](#ld-ref:a%28b)',
        '100%': '[quoted text](#ld-ref:100%25)',
        'path/to/message': '[quoted text](#ld-ref:path%2Fto%2Fmessage)',
        'hello 😀': '[quoted text](#ld-ref:hello%20%F0%9F%98%80)',
      };
      expectedTokens.forEach((id, expectedToken) {
        final reference = LdTextReference(
          messageId: id,
          excerpt: 'quoted text',
        );
        final token = reference.toToken();
        expect(token, expectedToken, reason: 'messageId "$id"');
        // Parentheses must be percent-encoded so Markdown link syntax cannot
        // terminate the destination early.
        final destination = token.substring(
          token.indexOf('#ld-ref:') + 8,
          token.length - 1,
        );
        expect(destination, isNot(contains('(')), reason: 'messageId "$id"');
        expect(destination, isNot(contains(')')), reason: 'messageId "$id"');
        expect(LdReference.tryParse(token), reference);
        expect(LdReference.parseAll(token), [reference]);
        expect(LdReference.parseAll('before $token after'), [reference]);
      });
    });

    test('escapes markdown metacharacters in the excerpt', () {
      const excerpt =
          r'**bold** _it_ `code` [link](https://x) # h & <tag> | pipe \ slash';
      const reference = LdTextReference(messageId: 'msg-1', excerpt: excerpt);
      final token = reference.toToken();
      expect(token, contains(r'\*\*bold\*\*'));
      expect(LdReference.parseAll(token), [reference]);
    });

    test('empty excerpt still round-trips', () {
      const reference = LdTextReference(messageId: 'm', excerpt: '');
      expect(reference.toToken(), '[](#ld-ref:m)');
      expect(LdReference.parseAll(reference.toToken()), [reference]);
    });
  });

  group('capture', () {
    test('collapses whitespace runs and trims', () {
      final ref = LdReference.capture(
        messageId: 'm',
        selection: '  hello   world\n\nnext\tline  ',
      );
      expect(ref.messageId, 'm');
      expect(ref.excerpt, 'hello world next line');
    });

    test('handles CRLF line endings', () {
      final ref = LdReference.capture(
        messageId: 'm',
        selection: 'line1\r\nline2\r\nline3',
      );
      expect(ref.excerpt, 'line1 line2 line3');
      expect(ref.toToken(), isNot(contains('\r')));
      expect(ref.toToken(), isNot(contains('\n')));
    });

    test('empty and whitespace-only selections produce an empty excerpt', () {
      expect(
        LdReference.capture(messageId: 'm', selection: '').excerpt,
        isEmpty,
      );
      expect(
        LdReference.capture(messageId: 'm', selection: ' \n\t\r\n ').excerpt,
        isEmpty,
      );
    });

    test('caps a 5 KB selection to a bounded single-line excerpt', () {
      final selection = List.filled(5000, 'a').join();
      final ref = LdReference.capture(messageId: 'm', selection: selection);
      expect(ref.excerpt.characters.length, lessThanOrEqualTo(200));
      expect(ref.excerpt, endsWith('…'));
      expect(ref.excerpt, isNot(contains('\n')));
      expect(ref.toToken(), isNot(contains('\n')));
    });

    test('truncation is grapheme-safe for emoji', () {
      final selection = List.filled(300, '👩‍👩‍👧‍👦').join();
      final ref = LdReference.capture(messageId: 'm', selection: selection);
      expect(ref.excerpt.characters.length, lessThanOrEqualTo(200));
      expect(ref.excerpt, endsWith('…'));
      // Every kept grapheme is an intact family emoji — no split ZWJ sequence.
      final kept = ref.excerpt.characters.take(
        ref.excerpt.characters.length - 1,
      );
      expect(kept.join(), List.filled(kept.length, '👩‍👩‍👧‍👦').join());
      expect(ref.excerpt.runes.contains(0xFFFD), isFalse);
    });

    test('markdown metacharacters survive capture and token round-trip', () {
      const selection =
          'Use **bold**, _italic_, `code`, [link](https://x), a | pipe and \\';
      final ref = LdReference.capture(messageId: 'm(1)', selection: selection);
      expect(ref.excerpt, selection);
      final parsed = LdReference.parseAll(ref.toToken());
      expect(parsed, [ref]);
    });

    test('multi-paragraph selection produces one single-line token', () {
      final ref = LdReference.capture(
        messageId: 'msg-1',
        selection: 'first paragraph\n\nsecond paragraph',
      );
      expect(ref.excerpt, 'first paragraph second paragraph');
      final token = ref.toToken();
      expect(token, isNot(contains('\n')));
      expect(token, isNot(contains('\r')));
      expect(LdReference.parseAll(token), [ref]);
    });
  });

  group('reference inline syntax', () {
    test('parses file tokens into ld-ref elements with attributes and literal '
        'token child', () {
      const source = 'Hi @lib/src/event.tl:19-24!';
      final paragraph = _parseWithReferences(source).single as md.Element;
      expect(paragraph.tag, 'p');
      final elements = _descendants(paragraph, 'ld-ref').toList();
      expect(elements, hasLength(1));
      final element = elements.single;
      expect(element.attributes, {
        'kind': 'file',
        'path': 'lib/src/event.tl',
        'line': '19',
        'endLine': '24',
      });
      expect(element.children, hasLength(1));
      expect(element.children!.single, isA<md.Text>());
      expect(element.textContent, '@lib/src/event.tl:19-24');
      expect(element.sourceOffset, source.indexOf('@'));
      expect(element.sourceLength, '@lib/src/event.tl:19-24'.length);
    });

    test('omits line attributes when the token has no line', () {
      final paragraph =
          _parseWithReferences('open @lib/a.dart').single as md.Element;
      final element = _descendants(paragraph, 'ld-ref').single;
      expect(element.attributes, {'kind': 'file', 'path': 'lib/a.dart'});
    });

    test('text tokens stay standard markdown links with #ld-ref hrefs', () {
      final token = const LdTextReference(
        messageId: 'msg 1',
        excerpt: 'quoted text',
      ).toToken();
      final paragraph = _parseWithReferences('say $token').single as md.Element;
      final anchor = _descendants(paragraph, 'a').single;
      expect(anchor.attributes['href'], '#ld-ref:msg%201');
      expect(anchor.textContent, 'quoted text');
      expect(_descendants(paragraph, 'ld-ref'), isEmpty);
    });

    test('gitHubWeb leaves file tokens untouched', () {
      final document = md.Document(
        extensionSet: md.ExtensionSet.gitHubWeb,
        encodeHtml: false,
      );
      final paragraph = document.parse('@lib/a.dart:19').single as md.Element;
      expect(_descendants(paragraph, 'ld-ref'), isEmpty);
      expect(paragraph.textContent, '@lib/a.dart:19');
    });

    group('parse inventory', () {
      test('inline code leaves tokens untouched', () {
        final paragraph =
            _parseWithReferences('`@lib/a.dart:19`').single as md.Element;
        expect(_descendants(paragraph, 'ld-ref'), isEmpty);
        final code = _descendants(paragraph, 'code').single;
        expect(code.textContent, '@lib/a.dart:19');
      });

      test('fenced code leaves tokens untouched', () {
        final nodes = _parseWithReferences('```\n@lib/a.dart:19\n```\n');
        expect(_descendants(nodes.first, 'ld-ref'), isEmpty);
        expect(nodes.first.textContent, contains('@lib/a.dart:19'));
      });

      test('link text leaves tokens untouched', () {
        final paragraph =
            _parseWithReferences(
                  '[see @lib/a.dart:19](https://example.com)',
                ).single
                as md.Element;
        expect(_descendants(paragraph, 'ld-ref'), isEmpty);
        final anchor = _descendants(paragraph, 'a').single;
        expect(anchor.textContent, 'see @lib/a.dart:19');
        expect(anchor.attributes['href'], 'https://example.com');
      });

      test('reference link text leaves tokens untouched', () {
        final paragraph =
            _parseWithReferences(
                  '[see @lib/a.dart:19][ref]\n\n'
                  '[ref]: https://example.com\n',
                ).single
                as md.Element;
        expect(_descendants(paragraph, 'ld-ref'), isEmpty);
        final anchor = _descendants(paragraph, 'a').single;
        expect(anchor.textContent, 'see @lib/a.dart:19');
        expect(anchor.attributes['href'], 'https://example.com');
      });

      test('image alt text leaves tokens untouched', () {
        final paragraph =
            _parseWithReferences(
                  '![see @lib/a.dart:19](https://example.com/image.png)',
                ).single
                as md.Element;
        expect(_descendants(paragraph, 'ld-ref'), isEmpty);
        final image = _descendants(paragraph, 'img').single;
        expect(image.attributes['alt'], 'see @lib/a.dart:19');
        expect(
          image.attributes['src'],
          'https://example.com/image.png',
        );
      });

      test('unclosed opening bracket does not hide later file tokens', () {
        const source = 'a [broken link see @lib/a.dart:19';
        final paragraph = _parseWithReferences(source).single as md.Element;
        final elements = _descendants(paragraph, 'ld-ref').toList();
        expect(elements, hasLength(1));
        expect(elements.single.attributes['path'], 'lib/a.dart');
        expect(elements.single.attributes['line'], '19');
        expect(paragraph.textContent, source);
      });

      test('unclosed image bracket does not hide later file tokens', () {
        const source = '![alt see @lib/a.dart:19';
        final paragraph = _parseWithReferences(source).single as md.Element;
        final elements = _descendants(paragraph, 'ld-ref').toList();
        expect(elements, hasLength(1));
        expect(elements.single.attributes['path'], 'lib/a.dart');
        expect(elements.single.attributes['line'], '19');
        expect(paragraph.textContent, source);
      });

      test('unresolved shortcut link does not hide file tokens', () {
        const source = '[see @lib/a.dart:19]';
        final paragraph = _parseWithReferences(source).single as md.Element;
        final elements = _descendants(paragraph, 'ld-ref').toList();
        expect(elements, hasLength(1));
        expect(elements.single.attributes['path'], 'lib/a.dart');
        expect(elements.single.attributes['line'], '19');
        expect(paragraph.textContent, source);
      });

      test('unclosed bracket before inline link still parses link text '
          'and later tokens', () {
        const source =
            'a [broken [see @lib/a.dart:19](https://example.com) '
            'then @lib/b.dart';
        final paragraph = _parseWithReferences(source).single as md.Element;
        final elements = _descendants(paragraph, 'ld-ref').toList();
        expect(elements, hasLength(1));
        expect(elements.single.attributes['path'], 'lib/b.dart');
        final anchor = _descendants(paragraph, 'a').single;
        expect(anchor.textContent, 'see @lib/a.dart:19');
        expect(
          paragraph.textContent,
          'a [broken see @lib/a.dart:19 then @lib/b.dart',
        );
      });

      test('link destination leaves tokens untouched', () {
        final paragraph =
            _parseWithReferences('[x](@lib/a.dart:19)').single as md.Element;
        expect(_descendants(paragraph, 'ld-ref'), isEmpty);
        final anchor = _descendants(paragraph, 'a').single;
        expect(anchor.attributes['href'], '@lib/a.dart:19');
        expect(anchor.textContent, 'x');
      });

      test('heading leaves file and text tokens untouched', () {
        final heading =
            _parseWithReferences(
                  '# @lib/a.dart:19 and [quote](#ld-ref:msg-1)',
                ).single
                as md.Element;
        expect(_descendants(heading, 'ld-ref'), isEmpty);
        expect(_descendants(heading, 'a'), isEmpty);
        expect(heading.textContent, contains('@lib/a.dart:19'));
        expect(heading.textContent, contains('[quote](#ld-ref:msg-1)'));
      });

      test('table cell leaves file and text tokens untouched', () {
        final table =
            _parseWithReferences(
                  '| file | quote |\n'
                  '| --- | --- |\n'
                  '| @lib/a.dart:19 | [quote](#ld-ref:msg-1) |\n',
                ).single
                as md.Element;
        expect(_descendants(table, 'ld-ref'), isEmpty);
        expect(_descendants(table, 'a'), isEmpty);
        expect(table.textContent, contains('@lib/a.dart:19'));
        expect(table.textContent, contains('[quote](#ld-ref:msg-1)'));
      });

      test('footnote definition leaves file and text tokens untouched', () {
        final nodes = _parseWithReferences(
          'Note.[^1]\n\n'
          '[^1]: see @lib/a.dart:19 and [quote](#ld-ref:msg-1)\n',
        );
        expect(_descendants(nodes.first, 'ld-ref'), isEmpty);
        final section = nodes.whereType<md.Element>().firstWhere(
          (e) => e.tag == 'section' && e.attributes['class'] == 'footnotes',
        );
        expect(_descendants(section, 'ld-ref'), isEmpty);
        expect(
          _descendants(
            section,
            'a',
          ).where((a) => (a.attributes['href'] ?? '').startsWith('#ld-ref:')),
          isEmpty,
        );
        expect(section.textContent, contains('@lib/a.dart:19'));
        expect(section.textContent, contains('[quote](#ld-ref:msg-1)'));
      });

      test('list item parses tokens', () {
        final list =
            _parseWithReferences(
                  '- @lib/a.dart:19 and [quote](#ld-ref:msg-1)',
                ).single
                as md.Element;
        expect(_descendants(list, 'ld-ref'), hasLength(1));
        expect(_descendants(list, 'a'), hasLength(1));
        expect(list.textContent, contains('@lib/a.dart:19'));
        expect(list.textContent, contains('quote'));
      });
    });
  });
}
