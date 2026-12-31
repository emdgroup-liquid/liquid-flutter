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
| `01-foundations-light.png` | Row anatomy, indent guides with half-step compression past depth 4, loading / error / empty branches, spec cards |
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
| Guides | 1px `theme.border` at each ancestor slot centre (`edgeInset + indentOffset(k) + slot/2`), full row height |
| Indent compression | No depth cap. Full step for depths 0-4, then half step (compact: 20px then 10px; comfortable: 24px then 12px). `indentOffset(d) = d*step` for `d <= 4`, else `4*step + (d-4)*step/2`. The chevron slot stays 20px/24px so icon and hit-target size never shrink; depth 8 is 120px compact instead of 160px |
| Density switch | Derived from `LdTheme.themeSize`: `s` = compact (desktop default, 32px rows / 20px full step / 8px inset), `m`/`l` = comfortable (mobile default, 44px rows no subtitle, 56px with subtitle / 24px full step / 12px inset) |

### States

Row surfaces follow `neutralGhostColor` exactly like `LdListItem` / `LdTouchableSurface`; label and leading/trailing icons stay `theme.text` (subtitle/meta stay `theme.textMuted`), only the state surface changes.

- **Default**: transparent row (idle `neutralGhostColor` surface equals the panel `theme.surface`); `theme.text` label/icons, `theme.textMuted` chevron.
- **Hover**: `neutralGhostColor` hovering surface (`neutralShade(2)` on surface); label/icons stay `theme.text`, chevron strengthens; handle + trailing actions reveal.
- **Pressed**: `neutralGhostColor` pressed surface (`neutralShade(3)`).
- **Selected**: `neutralGhostColor` active, identical to `LdListItem.active` — `neutralShade(3)` surface on a light surface (`neutralShade(-1)` in dark on surface), transparent 1px border, `theme.text` label/icons. Picker adds a primary trailing `check`.
- **Focus visible**: `neutralGhostColor` focus surface (`neutralShade(3)`) + 2px `theme.primaryColor` keyboard ring (the ring is the accessible keyboard affordance from #289); label stays `theme.text`.
- **Selected + focus**: `neutralGhostColor` gives focus precedence (same `neutralShade(3)` surface) plus the 2px primary ring; selection stays in the controller and reads on blur.
- **Disabled**: row widget owns `ExcludeFocus` / `canRequestFocus: false`; `neutralGhostColor` disabled surface (`neutralShade(1)` at 23 alpha), `neutralShade(5)` text/icons, no chevron action, not a drop target; focus/drag/drop blocked by the row widget.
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

- **Handle**: trailing `LucideIcons.gripVertical` 16px in a 24px hit area, after all trailing actions; revealed on row hover, focus or selected and while dragging on pointer platforms. Touch: long-press the row (an explicit reorder mode may keep the handle visible). Trailing layout: 6px gaps, neutral pill badges, `LdText.ls` muted metadata, 16px icon actions.
- **Ghost**: row snapshot (label + leading, no guides), max 240px wide, opacity 95%, `theme.surface`, `floatingBorder`, `ldShadowHover`, radius s; ignores pointer + semantics.
- **Drop zones**: between siblings -> 2px primary line + 6px dot at the target seam; over an expandable branch -> inside (primary ~10-15% fill + 2px primary border + auto-expand bar). Self, descendants and disabled rows show no indicator.
- **Auto-expand**: 600ms hold; 2px primary progress bar along the row bottom shows the remaining time; completion expands the branch (chevron rotates) and keeps the inside highlight.

### Motion / accessibility hooks

- Chevron rotation 150ms `easeOutCubic`; instant when `ldDisableAnimations` / `MediaQuery.disableAnimations` is set.
- Rows insert/remove instantly in v1 (no height collapse animation).
- Handle/chevron hit targets grow with comfortable density; focus ring is the keyboard indicator; semantics labels/roles follow #289 (builder owns node labels, tree wrapper adds state semantics).
- Prototype uses the touchable status color functions directly; production rows should be built on `LdTouchableSurface` + Flutter focus primitives (#284/#285/#289).

## Review round outcome (agreed direction v1)

The review round settled every open point; #288 encodes these tokens/behaviors:

1. **Indentation**: no depth cap. Full step for depths 0-4, half step beyond (compact 20px -> 10px; comfortable 24px -> 12px); guides stay on each ancestor slot centre; chevron slot keeps its full 20px/24px size.
2. **Row states**: copy `LdListItem` via `neutralGhostColor` — neutral gray active surface, theme.text label/icons, transparent border; focus adds the 2px primary ring from #289.
3. **Density**: derived from `LdTheme.themeSize` (`s` compact, `m`/`l` comfortable). No separate density knob.
4. **Handle & trailing**: trailing handle, revealed on hover/focus/selected (touch long-press); trailing layout and gap values as prototyped.
5. **Drag/drop visuals**: ghost snapshot, insertion line + dot, tinted drop-into with 2px border and 600ms bottom progress bar.
6. **Branch status rows**: spinner + skeleton placeholder, inline error row with Retry, muted `No items` row, root empty/error reuse `LdListEmpty`/retry language; no load-more row in v1.

## Re-rendering

From `packages/liquid_flutter`:

```sh
flutter test test/prototype/ld_tree_prototype_test.dart
```

The test writes the PNGs in this folder at 2× pixel ratio.
