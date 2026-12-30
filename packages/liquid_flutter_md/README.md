# liquid_flutter_md

Markdown rendering and editing for
[Liquid Flutter](https://pub.dev/packages/liquid_flutter).

Part of the [liquid-flutter](https://github.com/emdgroup-liquid/liquid-flutter)
monorepo.

## Features

- **`LdMarkdown`** — render a Markdown string as themed Flutter widgets.
- **`LdMarkdownEditor`** — live WYSIWYG-style editor with preview as you type
  and an opt-in adaptive formatting toolbar (`toolbar: true`).
- **`LdMarkdownEditingController`** — text controller that drives the editor and
  exposes the shared formatting command layer and Format State query.
- **`LdMarkdownToolbar`** / **`LdMarkdownToolbarButton`** — reusable toolbar and
  matching custom-tool button for placing markdown formatting controls in your
  own surfaces.

## Installation

```bash
flutter pub add liquid_flutter_md
```

## Usage

```dart
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

// Render Markdown
LdMarkdown(data: '# Hello\nThis is **bold** text.');

// Edit Markdown with the opt-in formatting toolbar
final controller = LdMarkdownEditingController(text: '# Hello\n\nWorld');
final undoController = UndoHistoryController();

LdMarkdownEditor(
  controller: controller,
  toolbar: true,
  undoController: undoController,
  onChanged: (value) {
    // called once per edit, shortcut, toolbar action, or confirmed insert
  },
  onLinkTap: (url, title) {
    // open url
  },
);
```

Wrap with your app's `LdThemeProvider` (or an existing Liquid Flutter scaffold)
so colors, type, and spacing follow the active theme.

## Formatting toolbar

The formatting toolbar is **opt-in** through `LdMarkdownEditor.toolbar` and
defaults to `false`, so existing editor usages are unchanged.

When enabled, the editor pairs its field with an `LdMarkdownToolbar` built on
an `LdRawAppBar` and an adaptive `LdHorizontalScroll`:

- On desktop the toolbar is pinned to the top of the editor and wraps into rows
  when space is limited.
- On mobile the toolbar is rendered in a viewport overlay pinned to the bottom
  of the screen, scrolls horizontally, and stays above the soft keyboard while
  focused. It remains reachable even when the editor sits inside a scrolling
  page, without reserving space from the editor's height.
- The toolbar is visible whenever the editor is enabled; a disabled editor
  renders disabled controls.
- Tapping a toolbar action while the editor is unfocused focuses the editor
  first and applies the action at the current or last valid selection. Taps
  preserve focus, selection, and the mobile keyboard.
- Controls use Liquid ghost buttons with Lucide icons, active highlighting,
  group dividers, semantic labels, and tooltips that show the action label and
  platform-appropriate shortcut hint.

All 15 controls are shown inline in grouped order:

| Group | Controls |
|---|---|
| Inline | Bold, Italic, Strikethrough, Inline code, Link |
| Blocks | Heading, Bullet list, Ordered list, Task list, Blockquote, Code block |
| Insert | Table, Image, Horizontal rule, Footnote |

The heading control opens an anchored popover listing **Paragraph** and
**Headline 1–6**, each previewed at its editor text size, with a check/highlight on
the common heading level for the touched lines. The popover behaves the same
on desktop and mobile and does not alter the editor selection or focus when
dismissed.

### Keyboard shortcuts

Built-in shortcuts use **Command** / **Option** on Apple platforms (macOS, iOS,
web iOS/macOS) and **Ctrl** / **Alt** elsewhere. Tooltips show the matching
platform hint (`⌘`/`⇧`/`⌥` on Apple platforms, `Ctrl`/`Shift`/`Alt` elsewhere).

| Action | Apple platforms | Other platforms |
|---|---|---|
| Bold | `⌘B` | `Ctrl+B` |
| Italic | `⌘I` | `Ctrl+I` |
| Strikethrough | `⇧⌘X` | `Ctrl+Shift+X` |
| Inline code | `⌘E` | `Ctrl+E` |
| Link (opens link dialog) | `⌘K` | `Ctrl+K` |
| Ordered list | `⇧⌘7` | `Ctrl+Shift+7` |
| Bullet list | `⇧⌘8` | `Ctrl+Shift+8` |
| Task list | `⇧⌘9` | `Ctrl+Shift+9` |
| Heading H1–H6 | `⌥⌘1`–`⌥⌘6` | `Ctrl+Alt+1`–`Ctrl+Alt+6` |
| Blockquote | `⇧⌘.` | `Ctrl+Shift+.` |
| Indent / unindent | `Tab` / `Shift+Tab` | `Tab` / `Shift+Tab` |

`Enter` continues lists and blockquotes, and swiping right/left on mobile
indents/unindents (disable with `enableSwipeToIndent: false`). Shortcuts only
fire while the editor is focused and enabled.

**No keyboard shortcuts are assigned to code block, table, image, horizontal
rule, or footnote** — use the toolbar or the controller commands for those
actions. Declarative shortcut registration for custom tools is not provided;
custom tools call public controller commands and app-level shortcuts remain
the consumer's responsibility.

## Controller commands

`LdMarkdownEditingController` exposes the same command layer used by toolbar
buttons, keyboard shortcuts, and gestures, so custom tools perform identical
token-aware, selection-preserving, undoable edits.

| Category | Command | Behavior |
|---|---|---|
| Inline | `toggleBold()` | Toggle `**bold**` on the selection or caret. |
| Inline | `toggleItalic()` | Toggle `*italic*`. |
| Inline | `toggleStrikethrough()` | Toggle `~~strikethrough~~`. |
| Inline | `toggleInlineCode()` | Toggle `` `code` ``. |
| Block | `setHeading(level)` | Set ATX heading levels `1`–`6` on every touched line; `null` or `0` clears to paragraph. Replaces existing heading markers. |
| Block | `toggleBulletList()` | Toggle `- ` on every touched line. |
| Block | `toggleOrderedList()` | Toggle normalized `1. `, `2. `, … numbering on every touched line; continues from a preceding ordered item when converting the next line. |
| Block | `toggleTaskList()` | Toggle `- [ ] ` on every touched line. |
| Block | `toggleBlockquote()` | Toggle `> ` on every touched line. |
| Block | `toggleCodeBlock()` | Wrap/unwrap the touched lines in triple-backtick fences. |
| Insert | `insertLink(url, label)` | Insert/replace with `[label](url)`. |
| Insert | `insertImage(src, alt)` | Insert/replace with `![alt](src)`. |
| Insert | `insertTable(rows, cols)` | Insert a GFM table as its own block and place the caret in the first header cell; `rows` includes the header row (one header row, a separator row, and empty body rows). |
| Insert | `insertHorizontalRule()` | Insert `---` as its own standalone block. |
| Insert | `insertFootnote(label)` | Insert `[^label]` at the caret and append a `[^label]: ` definition at the end of the document with blank-line separation. No-ops for an invalid or already-used label. |
| Indent | `indent()` / `unindent()` | Indent/unindent every touched line by two spaces. Shared by `Tab`/`Shift+Tab`, mobile swipe-to-indent, and custom tools. |

Inline toggles are token-aware: toggling off expands to the whole intersecting
formatted span, removes markers innermost-first for nested formatting, and
preserves the remaining selection. A collapsed caret inside an existing span
unwraps the enclosing span; in plain text it inserts empty delimiters with the
caret inside. Block commands apply line-based semantics to every line touched
by the selection, with ordered list numbering normalized. Commands no-op on
invalid selections or active IME composition, preserve selection and focus,
notify the editor's `onChanged` once per invocation, and each invocation is a
single undo step in the editor's undo history. Fenced code content is treated
as source for Format State (commands still act on selected text normally).

### Format State

`controller.formatState` returns an `LdMarkdownFormatState` derived from the
Markdown surrounding the current selection or caret and the touched lines.
The controller is a `ChangeNotifier`/listenable, so rebuild custom UI with
`ListenableBuilder(listenable: controller, ...)` or use the built-in
`LdMarkdownToolbar`, which subscribes automatically.

```dart
final state = controller.formatState;

state.bold;                              // bool
state.italic;                            // bool
state.strikethrough;                     // bool
state.inlineCode;                        // bool
state.bulletList;                        // bool
state.orderedList;                       // bool
state.taskList;                          // bool
state.blockquote;                        // bool
state.codeBlock;                         // bool
state.heading;                           // LdMarkdownHeadingState
state.headingLevel;                      // int? (1–6, or null for none/indeterminate)
state.hasHeading;                        // bool
state.headingIndeterminate;              // bool

state.isInlineActive(LdMarkdownInlineFormat.bold);
state.isBlockActive(LdMarkdownBlockFormat.bulletList);
state.activeInlineFormats;               // Set<LdMarkdownInlineFormat>
state.activeBlockFormats;                // Set<LdMarkdownBlockFormat>
```

- `LdMarkdownInlineFormat`: `bold`, `italic`, `strikethrough`, `inlineCode`.
- `LdMarkdownBlockFormat`: `bulletList`, `orderedList`, `taskList`,
  `blockquote`, `codeBlock`.
- `LdMarkdownHeadingState`: `none`, `indeterminate`, `h1`–`h6` (with `level`,
  `isHeading`, and `fromLevel(level)`).

Inline formats are active when the selection or enclosing span is formatted.
Block formats are active only when every touched line carries that structure.
The heading state reports the common heading level, `none` for no headings, or
`indeterminate` when touched lines mix heading levels or mix headings with
paragraphs. Content inside fenced code blocks does not count as active inline
or non-code block formatting; a caret or selection fully inside a fence reports
`codeBlock` only.

## Custom toolbar, slots, and builder

`LdMarkdownToolbar` can be placed in your own bar, sheet, or panel with any
`LdMarkdownEditingController`. It accepts `leading` and `trailing` widget lists
as their own divider-separated groups around the built-in groups, plus a
`builder(context, controller, defaultContent)` that can wrap or replace the
generated content, and `disabled` / `size` options.

```dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

LdMarkdownToolbar(
  controller: controller,
  leading: [
    LdMarkdownToolbarButton(
      icon: LucideIcons.heading,
      label: 'Clear heading',
      onPressed: () => controller.setHeading(null),
    ),
  ],
  trailing: [
    LdMarkdownToolbarButton(
      icon: LucideIcons.star,
      label: 'Custom tool',
      shortcut: 'Ctrl+Shift+Y', // explicit hint string for custom tools
      onPressed: controller.toggleBold,
    ),
  ],
  builder: (context, controller, defaultContent) {
    // Return `defaultContent` to keep the generated toolbar, or wrap/replace it.
    return defaultContent;
  },
)
```

`LdMarkdownEditor` exposes the same customisation through `toolbar: true`,
`toolbarLeading`, `toolbarTrailing`, and `toolbarBuilder` (with the
`LdMarkdownToolbarBuilder` signature). Raw widgets are accepted in the slots;
use `LdMarkdownToolbarButton` for controls that match the built-in styling and
behavior.

```dart
LdMarkdownEditor(
  controller: controller,
  toolbar: true,
  toolbarLeading: [
    LdMarkdownToolbarButton(
      icon: LucideIcons.heading,
      label: 'Clear heading',
      onPressed: () => controller.setHeading(null),
    ),
  ],
  toolbarTrailing: const [],
  toolbarBuilder: (context, controller, defaultContent) => defaultContent,
)
```

`LdMarkdownToolbarButton` provides ghost styling, Lucide icon sizing, tooltip
and shortcut hint, active/disabled states, a semantic label, and
focus-preserving taps:

| Parameter | Description |
|---|---|
| `icon` | Lucide `IconData` rendered in the button (required). |
| `label` | Action label used for the tooltip and default semantic label. |
| `tooltip` | Optional explicit tooltip text overriding `label`/`shortcut`; otherwise defaults to `label` with `shortcut` appended when present. |
| `shortcut` | Optional platform-formatted shortcut hint string shown in the tooltip. |
| `onPressed` | Callback invoked on tap; pass `null` or set `disabled: true` to disable. |
| `active` | Highlights the control as active. |
| `disabled` | Prevents interaction. |
| `semanticLabel` | Optional semantic label overriding `label`. |
| `size` | `LdSize` forwarded to the underlying `LdButton` (defaults to `LdSize.m`). |

### Insert dialogs

Toolbar insert controls and the link shortcut open Liquid `LdModalRoute`
dialogs built with Liquid form controls:

- **Link** (toolbar Link or `⌘K` / `Ctrl+K`): URL is required; the label is
  prefilled from the selection and falls back to the URL when left empty.
- **Image** (toolbar Image): URL is required; alt text is optional and may be
  empty.
- **Table** (toolbar Table): picks rows and columns, defaulting to 2×2, and
  inserts a GFM header row, separator row, and empty body rows with the
  caret placed in the first header cell.
- **Footnote** (toolbar Footnote): explains the insert behavior in the dialog,
  prefills the next unused numeric `[^n]` label (editable; starts above the
  current rendered footnote count so it does not match a visible footnote
  number), and rejects labels already used in the document (case-insensitive).
  It inserts the `[^n]` reference at the caret, appends the `[^n]: `
  definition at the end of the document with appropriate blank-line
  separation, and places the caret after the appended definition prefix.
- **Horizontal rule** (toolbar Horizontal rule): inserts `---` immediately as
  its own block without a dialog.

Dialogs validate required fields and leave the document unchanged on cancel or
dismiss, restoring selection and focus consistently after cancel or confirm.
Each confirmed insert goes through the shared controller commands, fires
`onChanged` once, and is a single undo step; canceling produces no change and
no undo entry. Custom tools can call `insertLink`, `insertImage`,
`insertTable`, `insertHorizontalRule`, and `insertFootnote` directly on the
controller when they do not need a dialog.

## Undo integration

`LdMarkdownEditor` accepts an optional Flutter `UndoHistoryController` via
`undoController` and forwards it to its text field. Host apps can wire
undo/redo UI and tests can observe the undo stack; every toolbar action,
shortcut, and confirmed dialog insert records as one undo step.

```dart
final undoController = UndoHistoryController();

LdMarkdownEditor(
  controller: controller,
  toolbar: true,
  undoController: undoController,
);

// Host controls can use undoController.undo(), redo(), and
// undoController.value.canUndo / canRedo.
```

## Third-party code

`lib/src/markdown/` contains a vendored, lightly modified copy of the
[`markdown`](https://pub.dev/packages/markdown) Dart package at **version 7.3.1**
(Copyright 2012, the Dart project authors, BSD-3-Clause).  
The full BSD license text is reproduced in the [LICENSE](LICENSE) file under
"Third-party notices".

## License

Apache-2.0. See [LICENSE](LICENSE).
