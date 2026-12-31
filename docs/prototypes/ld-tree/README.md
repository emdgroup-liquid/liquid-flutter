# LdTree visual prototype (ticket #287)

Throwaway review artifact for **LdTree row, indentation, states, and drag/drop affordances**.
Branch: `prototype/ld-tree-rows`. Nothing here is production code yet.

Rendered by `packages/liquid_flutter/test/prototype/ld_tree_prototype_test.dart` using Liquid's real
theme tokens, status color functions (`neutralGhostColor` / `ghostColor`, the same functions behind
`LdTouchableSurface`), `LdText`, `LdAvatar`, `LdLoader`, `LdButton`, `LdTheme`, Lucide icons and the
light/dark palettes. Row state is injected explicitly so every state can be inspected side by side.

Open `index.html` for a contact sheet, or browse the PNGs:

| Image | What it shows |
| --- | --- |
| `01-foundations-light.png` | Row anatomy, indent guides, depth cap (+N chip), loading / error / empty branches, spec cards |
| `02-states-light.png` | Row states (hover, pressed, selected, focus, disabled, dragging, drop-into) + branch / root states |
| `03-states-dark.png` | Same state sheet in the dark theme |
| `04-use-cases-light.png` | File browser, navigation tree, org hierarchy, category picker, inspector/layers (light) |
| `05-use-cases-dark.png` | Same use cases in the dark theme |
| `06-drag-drop-light.png` | Drop-between line, drop-into + auto-expand progress, ghost feedback, drag rules |
| `07-touch-picker-light.png` | Comfortable / touch density (`LdThemeSize.m`) in a mobile picker |

## Proposed direction (v0.1)

### Row anatomy — compact / pointer (`LdThemeSize.s`, desktop default)

| Part | Proposal |
| --- | --- |
| Row height | 32px minimum; 44px when it has a subtitle; no row dividers |
| Row surface | Rounded rectangle, `theme.radius(LdSize.s)` = 8px, inset 4px left/right; transparent at rest |
| Content padding | 8px inside the row surface, left/right |
| Indent step | 20px per depth (`theme.themeSize == s`), 24px in comfortable density |
| Slot layout | Chevron slot 20px → 2px gap → leading 16px → 8px gap → label (trailing is right-aligned) |
| Chevron | `LucideIcons.chevronRight` 16px, `textMuted`; rotates 90° when expanded; error branch shows `triangleAlert` in `errorColor` (click retries); loading branch shows `LdLoader` 16px |
| Leading | 16px Lucide icon or `LdAvatar` (24px, `size: LdSize.s` compact); builder-owned, optional |
| Label / subtitle | `LdText.l` label `LdSize.m`; subtitle `LdText.ps` with `textMuted`; single line + ellipsis |
| Trailing | 6px gaps; 16px icon actions, `gripVertical` handle in a 24px hit area, subtle neutral pill for counts, `LdText.ls` metadata, check icon for pickers |
| Guides | 1px `theme.border` at ancestor slot centres (`edgeInset + k*step + step/2`), full row height |
| Depth cap | Visual depth capped at 6: max 6 guide lines + chevron slot = 140px indent; deeper rows stay at slot 6 and show a small `+N` pill before the leading icon |
| Density switch | Derived from `LdTheme.themeSize`: `s` = compact (desktop default, 32px rows / 20px indent / 8px inset), `m`/`l` = comfortable (mobile default, 44px rows no subtitle, 56px with subtitle / 24px indent / 12px inset) |

### States

- **Default**: transparent row; `theme.text` label, `theme.textMuted` icon + chevron.
- **Hover**: `neutralGhostColor` hovering surface (`neutralShade(2)` on surface); label/icons strengthen; handle + trailing actions reveal.
- **Pressed**: `neutralGhostColor` pressed surface (`neutralShade(3)`).
- **Selected**: `ghostColor(theme.primary, active)` — primary-tinted surface, 1px primary border, primary label/icon. Picker adds a trailing check.
- **Focus visible**: `neutralShade(3)` surface + 2px `theme.primaryColor` ring; label stays `theme.text`.
- **Selected + focus**: selected fill/border + 2px primary ring.
- **Disabled**: row widget owns `ExcludeFocus` / `canRequestFocus: false`; no surface, no chevron action, text/icons at ~60–67% muted alpha, not a drop target.
- **Dragging source**: row at 38% opacity with its surface outline.
- **Drop between**: 2px `primaryColor` line + 6px dot at the target seam, inset 12px.
- **Drop into**: 2px `primaryColor` border + primary tint fill; leaves never accept "inside".
- **Auto-expand hint**: 2px expected progress bar along the bottom of the drop-into row; fills over a 600ms hold on a collapsed expandable branch, then expands and keeps the target active. Leaving resets it.
- **Loading branch**: spinner replaces the chevron on the branch row; one skeleton placeholder row at depth + 1.
- **Error branch**: `triangleAlert` replaces the chevron; one inline error row at depth + 1 with error tint/border, message and `LdButton.vague` Retry.
- **Empty branch**: expanded row + one muted `No items` status row at depth + 1.
- **Root empty**: `LdListEmpty` / retry language centered in the viewport.
- **No load-more row**: #286 resolved full ordered children per parent (no child paging).

### Drag & drop affordances

- **Handle**: trailing `LucideIcons.gripVertical` 16px in a 24px hit area; revealed on row hover, focus or selected (and while dragging) on pointer platforms. Touch: long-press the row; an always-visible handle can be enabled in an explicit reorder mode.
- **Ghost**: row snapshot (label + leading, no guides), max 240px wide, opacity 95%, `theme.surface`, `floatingBorder`, `ldShadowHover`, radius s; ignores pointer + semantics.
- **Drop zones**: between siblings → before/after line on the target seam; over an expandable branch → inside (fill + border + auto-expand bar). Self, descendants and disabled rows show no indicator.
- **Auto-expand**: 600ms hold; progress bar shows the remaining time; completion expands the branch (chevron rotates) and keeps the inside highlight.

### Motion / accessibility hooks

- Chevron rotation 150ms `easeOutCubic`; instant when `ldDisableAnimations` / `MediaQuery.disableAnimations` is set.
- Rows insert/remove instantly in v1 (no height collapse animation).
- Handle/chevron hit targets grow with comfortable density; focus ring is the keyboard indicator; semantics labels/roles follow #289 (builder owns node labels, tree wrapper adds state semantics).
- Prototype uses the touchable status color functions directly; production rows should be built on `LdTouchableSurface` + Flutter focus primitives (#284/#285/#289).

## Open points for the review round

1. **Depth cap**: cap at 6 levels with a `+N` pill (shown) vs uncapped indent vs a smaller step past N?
2. **Selection style**: primary-tinted `ghostColor(active)` (shown) vs neutral gray selection?
3. **Density switch**: derive from existing `LdThemeSize` (`s` compact, `m/l` comfortable) vs separate `LdTree.density` knob?
4. **Handle**: reveal on hover/focus/selected (shown) vs always visible vs desktop always / touch long-press?
5. **Drop-into + auto-expand**: 2px border + tint fill + bottom progress bar, 600ms hold (shown) — good?
6. **Status rows**: spinner + skeleton placeholder, inline error row with retry button, muted `No items` row (shown) — good?

## Re-rendering

From `packages/liquid_flutter`:

```sh
flutter test test/prototype/ld_tree_prototype_test.dart
```

The test writes the PNGs in this folder at 2× pixel ratio.
