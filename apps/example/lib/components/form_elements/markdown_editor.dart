import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:url_launcher/url_launcher.dart';

const _defaultEditorMarkdown = r'''# Welcome to LdMarkdownEditor

A live WYSIWYG markdown editor — the line you are editing shows raw source,
all other lines render styled.

## Formatting toolbar

This demo enables the opt-in formatting toolbar with `toolbar: true`. On
desktop it is pinned to the top and wraps into rows; on mobile it sits at the
bottom, scrolls horizontally, and stays above the keyboard.

- **Inline**: Bold, Italic, Strikethrough, Inline code, Link
- **Blocks**: Heading (Paragraph, H1–H6), Bullet list, Ordered list, Task list,
  Blockquote, Code block
- **Insert**: Table, Image, Horizontal rule, Footnote

## Keyboard shortcuts

Shortcuts use Cmd/Option on Apple platforms and Ctrl/Alt elsewhere.

- **Cmd/Ctrl + B** — bold
- **Cmd/Ctrl + I** — italic
- **Cmd/Ctrl + E** — inline code
- **Cmd/Ctrl + K** — insert link (opens the link dialog)
- **Shift + Cmd/Ctrl + X** — strikethrough
- **Shift + Cmd/Ctrl + 7** — ordered list
- **Shift + Cmd/Ctrl + 8** — bullet list
- **Shift + Cmd/Ctrl + 9** — task list
- **Option + Cmd / Alt + Ctrl + 1–6** — headings H1–H6
- **Shift + Cmd/Ctrl + .** — blockquote
- **Tab / Shift+Tab** — indent / unindent
- **Enter** — smart list and blockquote continuation
- **Swipe right / left** (mobile) — indent / unindent

No keyboard shortcuts are assigned to code block, table, image, horizontal
rule, or footnote — use the toolbar or controller commands for those.

## Try it out

- Item one
- Item two
  - Nested item

1. First
2. Second

- [ ] Task one
- [x] Task two

> A blockquote that continues when you press Enter.

Inline `code`, ~~strikethrough~~, and a [link](https://flutter.dev).

| Column A | Column B |
| --- | --- |
| Cell 1 | Cell 2 |

---

## Footnotes

A footnote has an inline reference like this[^1] and a definition on a
separate `[^label]: ...` line. The toolbar's Footnote button inserts a new
reference at the cursor, appends its definition at the end of the document,
and moves the cursor there so you can type the note text.

Footnotes can contain multiple paragraphs; indent continuation lines by four
spaces.[^2]

[^1]: This is the first footnote.

[^2]: Here's one with multiple paragraphs and code.

    Indent paragraphs to include them in the footnote.

    `{ my code }`

    Add as many paragraphs as you like.
''';

class MarkdownEditorDemo extends StatefulWidget {
  const MarkdownEditorDemo({super.key});

  @override
  State<MarkdownEditorDemo> createState() => _MarkdownEditorDemoState();
}

class _MarkdownEditorDemoState extends State<MarkdownEditorDemo> {
  late final LdMarkdownEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LdMarkdownEditingController(text: _defaultEditorMarkdown);
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ComponentPage(
      path: "lib/components/form_elements/markdown_editor.dart",
      title: "LdMarkdownEditor",
      category: "Form Elements",
      apiComponents: const [
        "LdMarkdownEditor",
        "LdMarkdownEditingController",
        "LdMarkdownToolbar",
        "LdMarkdownToolbarButton",
        "LdMarkdownFormatState",
      ],
      demo: LdAutoSpace(
        children: [
          LdDivider(),
          LdMarkdownEditor(
            controller: _controller,
            minLines: 10,
            maxLines: 14,
            hintText: "Start writing markdown…",
            toolbar: true,
            onLinkTap: (url, title) {
              launchUrl(Uri.parse(url));
            },
          ),
        ],
      ),
    );
  }
}
