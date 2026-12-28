---
name: liquid_flutter_md-markdown
description: Use when rendering or editing Markdown in a Liquid Flutter application — covers LdMarkdown viewer, LdMarkdownEditor, opt-in adaptive formatting toolbar, shortcuts, LdMarkdownEditingController commands, Format State, custom toolbar slots/builder, LdMarkdownToolbarButton, insert dialogs, supported syntax, and link/image customization.
---

# Liquid Flutter Markdown

`liquid_flutter_md` provides Markdown rendering and editing for Liquid Flutter:

- **`LdMarkdown`** — read-only renderer that converts Markdown to native Liquid Flutter widgets.
- **`LdMarkdownEditor`** — WYSIWYG inline editor (Typora/Obsidian style) with live preview and an opt-in adaptive formatting toolbar.
- **`LdMarkdownEditingController`** — text controller with a public shared command layer and Format State query.
- **`LdMarkdownToolbar`** / **`LdMarkdownToolbarButton`** — reusable formatting toolbar and matching custom-tool button.

## Import

```dart
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
```

## LdMarkdown — Read-only Renderer

Parses and renders Markdown using Liquid Flutter components (`LdCard`, `LdHint`, `LdDivider`, `LdCheckbox`, `LdAutoSpace`, etc.). Caches the parsed AST and only re-parses when `data` changes.

```dart
LdMarkdown(
  data: markdownString,
  // optional:
  shrinkWrap: true,                           // default true
  padding: EdgeInsets.all(16),                // default zero
  onLinkTap: (url, title) { /* ... */ },
  imageBuilder: (src, alt) => MyImage(src),   // return null for default
)
```

### Supported Markdown syntax

| Feature | Notes |
|---|---|
| Headings h1–h6 | — |
| Bold / italic / bold-italic / strikethrough | inline |
| Inline code | `` `code` `` |
| Fenced code blocks | ` ``` ` |
| Blockquotes | rendered as `LdCard` |
| Unordered / ordered lists | flat and nested |
| Task lists | `- [x]` rendered as `LdCheckbox` |
| Tables | rendered as `LdCard` + `Table` |
| Images | customizable via `imageBuilder` |
| Links | tappable via `onLinkTap` |
| Horizontal rules | `LdDivider` |
| GFM alerts | `[!NOTE]` / `[!TIP]` / `[!IMPORTANT]` / `[!CAUTION]` / `[!WARNING]` → `LdHint` |
| Footnotes | `[^label]` refs open the definition in an `LdContextMenu`; unused defs are omitted |

## LdMarkdownEditor — WYSIWYG Editor

The line under the cursor is shown as raw Markdown source; all other lines render with inline styling. Blurs to a fully rendered `Text.rich` (allowing GFM tables to render correctly).

```dart
LdMarkdownEditor(
  controller: _controller,         // optional — owns one if omitted
  initialValue: '# Hello',         // used when controller is null
  onChanged: (value) { /* ... */ },
  onLinkTap: (url, title) { /* ... */ },
  imageBuilder: (src, alt) => MyImage(src),
  minLines: 5,
  maxLines: null,                  // null = unbounded
  hintText: 'Write something…',
  focusNode: _focusNode,
  toolbar: true,                   // opt-in, defaults to false
  undoController: _undoController, // optional Flutter UndoHistoryController
  toolbarLeading: const [],
  toolbarTrailing: const [],
  toolbarBuilder: (context, controller, defaultContent) => defaultContent,
)
```

### Opt-in formatting toolbar

`toolbar` defaults to `false`; when `false`, `LdMarkdownEditor` behavior is unchanged. With `toolbar: true`, the editor wraps its field in an adaptive `LdRawAppBar` whose content is an adaptive `LdHorizontalScroll` `LdMarkdownToolbar`:

- **Desktop**: top-pinned toolbar that wraps into rows when space is limited.
- **Mobile**: bottom-pinned toolbar that scrolls horizontally and sits above the soft keyboard while focused.
- **Availability**: visible whenever the editor is enabled; a disabled editor renders disabled controls.
- **Focus/selection**: tapping an action while unfocused focuses the editor first and applies at the current or last valid selection. Toolbar taps preserve Focus, selection, and the mobile keyboard.
- **Styling**: compact single-line row of Liquid ghost icon buttons with Lucide icons, group dividers, active highlighting, semantic labels, and `LdTooltip` tooltips showing the action label and platform shortcut hint.

All 15 controls appear inline in fixed grouped order:

| Group | Controls |
|---|---|
| Inline | Bold, Italic, Strikethrough, Inline code, Link |
| Blocks | Heading menu, Bullet list, Ordered list, Task list, Blockquote, Code block |
| Insert | Table, Image, Horizontal rule, Footnote |

The heading control opens an anchored popover listing **Paragraph** and **H1–H6** with the current common level checked/highlighted (or no level checked when mixed/indeterminate). The popover behaves identically on desktop and mobile; dismissing it keeps editor focus and selection.

### Keyboard shortcuts

Built-in shortcuts use **Command** / **Option** on Apple platforms (macOS, iOS, web macOS/iOS) and **Ctrl** / **Alt** elsewhere. Tooltips show the platform-appropriate hint (`⌘`/`⇧`/`⌥` on Apple platforms, `Ctrl`/`Shift`/`Alt` elsewhere). Shortcuts fire on the editor focus path only while the editor is focused and not disabled.

| Action | Apple platforms | Other platforms |
|---|---|---|
| Toggle bold | `⌘B` | `Ctrl+B` |
| Toggle italic | `⌘I` | `Ctrl+I` |
| Toggle strikethrough | `⇧⌘X` | `Ctrl+Shift+X` |
| Toggle inline code | `⌘E` | `Ctrl+E` |
| Insert link (opens link dialog) | `⌘K` | `Ctrl+K` |
| Ordered list | `⇧⌘7` | `Ctrl+Shift+7` |
| Bullet list | `⇧⌘8` | `Ctrl+Shift+8` |
| Task list | `⇧⌘9` | `Ctrl+Shift+9` |
| Heading H1–H6 | `⌥⌘1`–`⌥⌘6` | `Ctrl+Alt+1`–`Ctrl+Alt+6` |
| Blockquote | `⇧⌘.` | `Ctrl+Shift+.` |
| Indent / unindent | `Tab` / `Shift+Tab` | `Tab` / `Shift+Tab` |

Existing editor behaviors remain: `Enter` performs smart list/blockquote continuation, and swiping right/left on mobile indents/unindents (disable with `enableSwipeToIndent: false`).

**No keyboard shortcuts are assigned to code block, table, image, horizontal rule, or footnote.** Use the toolbar or public controller commands for those actions. Tooltips omit shortcut hints for these controls. Declarative shortcut registration for custom tools is not provided in v1; custom tools call public controller commands and app-level shortcuts remain the consumer's responsibility.

## LdMarkdownEditingController

Subclass of `TextEditingController`. Use when you need programmatic access to the text, shared formatting commands, or Format State, or when sharing a controller between multiple widgets.

```dart
final _controller = LdMarkdownEditingController(text: '# Initial');

// Later:
_controller.text = newMarkdown;
final current = _controller.text;

// Customize link/image handling on the controller:
_controller.onLinkTap = (url, title) { /* ... */ };
_controller.imageBuilder = (src, alt) => MyImage(src);

// Dispose when done:
@override
void dispose() {
  _controller.dispose();
  super.dispose();
}
```

`isEditing` is managed by `LdMarkdownEditor` automatically — do not set it manually. The controller notifies listeners for text and selection changes, so wrap custom UI in `ListenableBuilder(listenable: _controller, ...)` when it should refresh with Format State.

### Public command layer

Toolbar buttons, keyboard shortcuts, mobile swipe-to-indent, and custom tools all call the same public methods on `LdMarkdownEditingController`:

| Category | Command | Behavior |
|---|---|---|
| Inline | `toggleBold()` | Toggle `**bold**` on the selection or caret. |
| Inline | `toggleItalic()` | Toggle `*italic*`. |
| Inline | `toggleStrikethrough()` | Toggle `~~strikethrough~~`. |
| Inline | `toggleInlineCode()` | Toggle `` `code` ``. |
| Block | `setHeading(level)` | Set ATX heading level `1`–`6` on every touched line; `null` or `0` clears to paragraph; replaces existing heading markers. |
| Block | `toggleBulletList()` | Toggle `- ` on every touched line. |
| Block | `toggleOrderedList()` | Toggle normalized `1. `, `2. `, … numbering on every touched line. |
| Block | `toggleTaskList()` | Toggle `- [ ] ` on every touched line. |
| Block | `toggleBlockquote()` | Toggle `> ` on every touched line. |
| Block | `toggleCodeBlock()` | Wrap/unwrap touched lines in triple-backtick fences. |
| Insert | `insertLink(url, label)` | Insert/replace with `[label](url)`; no-op when URL is blank. |
| Insert | `insertImage(src, alt)` | Insert/replace with `![alt](src)`; no-op when src is blank. |
| Insert | `insertTable(rows, cols)` | Insert a GFM table as its own block; `rows` includes the header row (one header row, separator row, and empty body rows); no-op when rows or cols < 1. |
| Insert | `insertHorizontalRule()` | Insert `---` as its own standalone block with blank-line separation. |
| Insert | `insertFootnote(label)` | Insert `[^label]` reference at the caret and append `[^label]: ` definition at end of document with blank-line separation; no-op for empty labels or labels containing whitespace/`]`. |
| Indent | `indent()` / `unindent()` | Indent/unindent every touched line by two spaces; shared by `Tab`/`Shift+Tab`, swipe-to-indent, and custom tools. |

Inline toggle-off is token-aware: if the selection partially overlaps or is nested inside an existing formatted span, it expands to the whole intersecting span, removes markers innermost-first for nested markers, and preserves the remaining selection without splitting markers. A collapsed caret inside an existing span unwraps the enclosing span; in plain text it inserts empty delimiters with the caret inside. Block commands apply line-based semantics to every line touched by the selection, with ordered lists normalized. Fenced code content is treated as source for Format State (only `codeBlock` is active there), while commands still act on selected text normally.

Every command: performs one controller mutation, preserves selection and focus, clears active composing ranges safely, no-ops without throwing on invalid selections/active composition, fires `LdMarkdownEditor.onChanged` exactly once per invocation, and records as one undo step in the editor's undo history.

### Format State query

`controller.formatState` returns an immutable `LdMarkdownFormatState` for the current selection or caret:

```dart
final state = controller.formatState;

state.bold;
state.italic;
state.strikethrough;
state.inlineCode;
state.bulletList;
state.orderedList;
state.taskList;
state.blockquote;
state.codeBlock;
state.heading;                // LdMarkdownHeadingState
state.headingLevel;           // int? (1–6, or null for none/indeterminate)
state.hasHeading;
state.headingIndeterminate;

state.isInlineActive(LdMarkdownInlineFormat.bold);
state.isBlockActive(LdMarkdownBlockFormat.bulletList);
state.activeInlineFormats;    // Set<LdMarkdownInlineFormat>
state.activeBlockFormats;     // Set<LdMarkdownBlockFormat>
```

Exported query types:

- `LdMarkdownFormatState` — active inline/block flags plus heading state.
- `LdMarkdownInlineFormat` — `bold`, `italic`, `strikethrough`, `inlineCode`.
- `LdMarkdownBlockFormat` — `bulletList`, `orderedList`, `taskList`, `blockquote`, `codeBlock`.
- `LdMarkdownHeadingState` — `none`, `indeterminate`, `h1`–`h6`, with `level`, `isHeading`, and `fromLevel(level)`.

Inline formats are active when the selection or enclosing span is formatted. Block formats are active only when all touched lines carry that prefix. Heading state reports the common heading level, `none` for non-heading lines, and `indeterminate` when touched lines mix heading levels or mix headings and paragraphs. Fenced code content does not count as formatted Markdown for active inline or non-code block state; a caret or selection fully inside a fence reports `codeBlock` only.

## Custom toolbar, slots, and builder

Place `LdMarkdownToolbar` in your own bar, sheet, or panel with a controller. It renders the fixed full action set in grouped scroll/wrap content and accepts `leading`, `trailing`, `builder(context, controller, defaultContent)`, `disabled`, and `size`.

```dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

LdMarkdownToolbar(
  controller: _controller,
  leading: [
    LdMarkdownToolbarButton(
      icon: LucideIcons.heading,
      label: 'Clear heading',
      onPressed: () => _controller.setHeading(null),
    ),
  ],
  trailing: [
    LdMarkdownToolbarButton(
      icon: LucideIcons.star,
      label: 'Custom tool',
      shortcut: 'Ctrl+Shift+Y', // optional explicit hint string
      onPressed: _controller.toggleBold,
    ),
  ],
  builder: (context, controller, defaultContent) {
    // May wrap or replace `defaultContent`.
    return defaultContent;
  },
)
```

`leading` and `trailing` render as their own divider-separated groups around the built-in Inline/Blocks/Insert groups. Raw widgets are accepted in the slots. `builder` receives the context, controller, and generated default content and may wrap or replace it. In `LdMarkdownEditor`, use `toolbarLeading`, `toolbarTrailing`, and `toolbarBuilder` when `toolbar: true`; the builder typedef is exported as `LdMarkdownToolbarBuilder`.

### LdMarkdownToolbarButton

Exported helper for custom tools so they match built-in toolbar controls: ghost `LdButton` styling, Lucide icon sizing, tooltip with label and optional shortcut hint, active/disabled states, semantic label, and focus-preserving tap behavior (`noFocusOnTap` + `TextFieldTapRegion`).

```dart
LdMarkdownToolbarButton(
  icon: LucideIcons.star,
  label: 'Custom tool',
  shortcut: 'Ctrl+Shift+Y',          // optional hint appended to the label
  active: controller.formatState.bold,
  disabled: false,
  semanticLabel: 'Custom tool',      // optional override
  size: LdSize.m,
  onPressed: controller.toggleBold,
)
```

Pass `tooltip: '...'` to override the tooltip message entirely; pass `onPressed: null` or `disabled: true` to disable the button. Custom tools invoke public controller commands; app-level shortcut bindings for custom tools remain the app's responsibility.

## Insert dialogs

Toolbar Link, Image, Table, and Footnote actions open Liquid `LdModalRoute` dialogs built from Liquid form controls:

- **Link** (also `⌘K` / `Ctrl+K`): URL is required; the label is prefilled from the selection and falls back to the URL when empty.
- **Image**: URL is required; alt text is optional (may be empty).
- **Table**: rows × columns picker defaulting to 2×2; inserts a GFM header row, separator row, and empty body rows.
- **Footnote**: prefills the next unused numeric `[^n]` label, editable; inserts the reference at the caret, appends the `[^n]: ` definition at the end of the document with appropriate blank-line separation, and places the caret after the appended definition prefix.
- **Horizontal rule**: no dialog; inserts `---` immediately as its own block.

Dialogs validate required fields and leave the document unchanged on cancel or barrier dismiss, restoring selection and focus consistently after cancel or confirm. Each confirmed insert goes through the shared command layer, fires `onChanged` once, and is one undo step; canceling creates no change and no undo entry. Custom tools can call `insertLink`, `insertImage`, `insertTable`, `insertHorizontalRule`, and `insertFootnote` directly on the controller.

## Undo integration

Pass an optional Flutter `UndoHistoryController` to `LdMarkdownEditor.undoController`; it is forwarded to the underlying text field. Hosts can wire undo/redo UI and tests can assert one undo step per command:

```dart
final undoController = UndoHistoryController();

LdMarkdownEditor(
  controller: _controller,
  toolbar: true,
  undoController: undoController,
);

// undoController.undo(); undoController.redo();
// undoController.value.canUndo / canRedo
```

## Common patterns

### Editable note with toolbar and save button

```dart
class NoteEditor extends StatefulWidget {
  final String initialContent;
  const NoteEditor({required this.initialContent, super.key});

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final LdMarkdownEditingController _controller;
  final _undoController = UndoHistoryController();

  @override
  void initState() {
    super.initState();
    _controller = LdMarkdownEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _controller.dispose();
    _undoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LdAutoSpace(
      children: [
        LdMarkdownEditor(
          controller: _controller,
          toolbar: true,
          undoController: _undoController,
        ),
        LdButton(
          child: const Text('Save'),
          onPressed: () => save(_controller.text),
        ),
      ],
    );
  }
}
```

### Read-only with link handling

```dart
LdMarkdown(
  data: article.body,
  onLinkTap: (url, title) => launchUrl(Uri.parse(url)),
)
```

## Notes

- The markdown parser (`lib/src/markdown/`) is an **inlined fork** of `package:markdown` v7.3.1 (BSD-3-Clause). Do not add `package:markdown` as a separate dependency — it is already bundled.
- GitHub Flavored Markdown + GitHub Web extensions are enabled by default.
