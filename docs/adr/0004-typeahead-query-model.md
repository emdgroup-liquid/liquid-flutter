# 0004 — Typeahead query text and rendering boundary

- Status: Accepted
- Date: 2026-12-30
- Context: Typeahead spec issue (token-aware query input with composable qualifiers)

## Context

The Typeahead needs structured, composable filters such as
`is:issue state:open label:"good first issue"` that stay easy to copy, share,
and edit as text. It must work inside existing plain `LdInput`-style fields and
adopt rich inline chips like the Markdown editor.

## Decision

1. **Query text is canonical.** The editable text is the shareable Query.
   Structured parsing is derived from it; there is no separate structured
   editing state that the text must be synchronized from.
2. **Tokens are rendered by a text-editing controller.** A
   `TextEditingController` subclass keeps the source text flat and overrides
   `buildTextSpan` to style tokens and optionally render chips through a
   builder hook. Chips are a presentation over the text, not the source of
   truth.
3. **Core does not evaluate Queries.** The library parses, edits, and
   suggests; hosts and adapters map tokens onto their own data and filter
   models.

## Considered Options

- **Discrete chip widgets as the editing model.** Richer visuals, but breaks
  natural text editing, copy/paste, and sharing, and cannot live in a plain
  `LdInput`.
- **Structured document state with text serialization.** Duplicates caret and
  editing semantics and creates a synchronization surface.

## Consequences

- Copy, paste, and share round-trip through plain text.
- Hosts need their own evaluation, but can reuse the parsed Query regardless
  of the Typeahead presentation.
