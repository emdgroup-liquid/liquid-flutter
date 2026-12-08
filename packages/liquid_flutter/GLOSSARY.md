# Glossary — Liquid Flutter

Domain vocabulary for the design system package. Terms are defined in the
context of the command palette unless noted otherwise.

| Term | Definition |
| --- | --- |
| **Command palette** | A keyboard-first surface that lists commands contributed by the current context, filters them by a query, and runs one. `LdCommandPalette` is the public entry point. |
| **Command** | A single actionable row. `LdCommand` runs immediately; `LdSubmitCommand` runs asynchronous work through an `LdSubmitController`. Both share the common `LdCommandItem` display and search fields. |
| **Command item** | The sealed `LdCommandItem` base type. It owns identity (`id`), title, subtitle, leading/trailing widgets, color, search text, keywords, shortcuts, disabled state and children. |
| **Group** | A labelled `LdCommandGroup` inside a scope. Groups organize rows and appear as sections in Spotlight/dock and as entries in the Console rail. |
| **Scope** | A context contribution mounted by a subtree (`LdCommandScope` / `LdCommandScopeProvider`). Scopes compose from root to leaf; the deepest mounted scope is the most specific context. Active scopes appear as chips. |
| **Scope mode** | `LdScopeMode`: `inherit` appends a scope to the accumulated commands; `replace` discards everything inherited so far. |
| **Tier** | A nested command list opened from a command with children. Tiers have a title, support their own filtering and keyboard navigation, and are entered instead of invoking the parent command. |
| **Presentation** | The visual geometry of the palette: `spotlight`, `dock` (alias `commandDock`) or `console`. All presentations share the same controller, item model, keyboard model and renderer. |
| **Disposition** | `LdCommandDisposition`: what happens after a command finishes. `dismiss` closes the palette and returns a selection; `stayOpen` keeps it open, for example to show a result. Errors always stay open. |
| **Invocation** | `LdCommandInvocation`, the context passed to a command's `invoke` callback. It exposes the app `BuildContext`, query, selected ids, command, tier path, active scopes, and `pushTier` / `popTier` / `close`. |
| **Selection** | `LdCommandSelection`, the typed result of activation: the command, its tier path, the active scopes and the command's value. A dismissed palette returns `null` instead. |
| **Monkey bridge** | `LdMonkeyActionPaletteScope`, which maps currently visible `LdMonkey` actions into a scope. It reuses action labels, icons, shortcuts, visibility predicates and existing submit controllers instead of duplicating action logic. |
