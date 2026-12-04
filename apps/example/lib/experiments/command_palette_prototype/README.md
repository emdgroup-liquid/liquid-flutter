# Command palette prototype

**PROTOTYPE — throwaway code, not production.** It exists to answer one question:

> What should a command palette in Liquid Flutter look like, and does the
> group / tier interaction model feel right?

Run it from the repo root:

```sh
cd apps/example
flutter run -d macos
```

Open **Navigation → Command Palette (prototype)** in the drawer (the route is
`/experiments/command-palette`).

> The example app initializes `marionette_flutter` in debug builds, so this
> prototype can be inspected and driven by an agent (get the VM service URI from
> `flutter run` and point Marionette at it). Release builds do not start the
> binding.

## What to do

1. Press **⌘K** (or **Ctrl+K**) or the "Open …" button. The search field is focused.
2. Type to filter; use **↑ / ↓** to move, **Tab / Shift+Tab** to filter to the next group.
3. Press **↵** on a command with a chevron to enter its tier; **Esc** goes back one
   tier, then closes the palette (see Console below).
4. Press **⌫** while the search is empty to climb out of one context layer. The
   dismissible layer chips in front of the input show where you are.
5. Flip variants with the floating pill at the bottom (or **← / →** while the
   palette is closed) and repeat.

Every variant uses the **same command row**, so icon, label, subtitle and shortcut
always live in the same place. Commands and category headers (and the Console rail
categories) are all `LdListItem`s, with the category separator carried inside the
item title. Shortcuts are rendered with the design system's `LdShortcutIndicator`;
two-step chords such as `G D` fall back to plain keycaps because they are a
sequence, not one keystroke. Groups are present in all three; the difference is
where they live. Tier behaviour is the same across variants so the comparison is
about structure, not interaction.

- **A — Spotlight:** compact, centered near the top. One list, quiet inline group
  labels, tier content swaps in place with a breadcrumb.
- **B — Command dock:** the same Spotlight panel, docked to the right edge at
  420 px and stretched to the window height. Only geometry differs from A.
- **C — Console:** wide two-pane console. The left rail **filters** the command
  list; **All actions** is the default. Picking a group (click or **Tab** / arrows)
  narrows the list. **Esc** moves the keyboard selection into the group rail;
  **Esc** again closes. In the rail, **↑/↓** change the filter and **↵** returns
  to the list. So the shortcuts do not change with the layout, only the focus
  target does. A detail strip shows the selected command at the bottom. When
  **All actions** is selected, the list also shows the same quiet group separators
  (matching Spotlight and the dock) so the flattened list stays scannable.
  On phone-sized windows the rail collapses into a **horizontally scrollable tab
  strip at the top**; the filter behaviour, Esc focus and shortcuts stay the same.

The backdrop is lightly blurred (6–10 px) and dimmed; the page behind it is
populated so the blur reads as context rather than fog. Opening the palette runs a
quick 120 ms fade (owned by the route) plus a short upward lift of the panel.
Icons use `LdAvatar`, shortcuts use `LdShortcutIndicator`, keycaps and tags use
`LdTag`, and separators use `LdDivider`. All variants share the same quiet inline
group separator.

The palette is presented as an `LdModalRoute` in `LdModalTypeMode.palette`: a real
route, so it gets the barrier and barrier dismissal, a focus scope, system back
handling and route transitions, but no sheet or dialog chrome. On wide screens the
mode hands the page a bare full-screen canvas and a transparent barrier; each
variant draws its own blurred scrim and places its panel. Because the palette is
route content, `LdModalRoute` also provides `LdSurfaceInfo(isSurface: true)`, so
list items, tags and dividers resolve their on-surface colors.

Below 760 px the route presents the palette as a **sheet** instead: bottom
anchored, rounded top, standard barrier and drag-to-dismiss. The variants read
`context.isInSheet` and then render only their panel — no scrim, no positioning,
no shadow — because the sheet supplies all of that. The dock (B) becomes a
full-width sheet, Spotlight (A) keeps its search-and-list panel, and Console (C)
uses its compact tab-strip layout.

## Scoped layers

A subtree can contribute actions with `PaletteScopeProvider(layer: …)`. Providers
nest, so the contributions form a stack ordered by tree depth: the deepest mounted
scope is the most specific context and opens the palette first. The example page
simulates `Workspace → All files → Design system notes → Comment by Ana`; use the
“Scoped layers” card to choose how deep the page currently is.

Because the palette is a root route, it is not a descendant of those providers.
The page reads the stack from a `PaletteScopeController` and passes it to the
palette when opening. Inside the palette:

- The **active layers** (everything above the root) appear as dismissible `LdTag`
  chips **in front of the search input**. Dismissing a chip drops that layer and
  everything deeper, landing on the layer before it.
- The chip area is capped at **30 % of the input width** and uses
  `LdHorizontalScroll` with edge fades, so long layer names or deep stacks are
  visibly cut off and scrollable.
- **⌫** on an empty search leaves a tier first, then climbs one layer. **Esc**
  still closes the palette (or goes back one tier while inside a tier).
- The footer shows `⌫ Up` whenever climbing is possible.

Layers are data only: each has a label, subtitle, icon and groups. `searchGroups`
in `PaletteVariantState` resolves against the active layer, so all three variants
inherit the same scoping without per-layout work.

## Monkey actions as palette commands

The task demo doubles as a mapping experiment: it contributes its `LdMonkey`
actions instead of hand-written palette commands. `monkey_palette.dart` wraps the
task route in a `MonkeyPaletteHost` and maps the actions that are currently
visible into layers:

- `TaskMasterPage` contributes the **Tasks** layer from `masterAppBar` and
  `masterSecondary` actions.
- `TaskDetailPage` contributes the **Task detail** layer from `detailAppBar` and
  `detailSecondary` actions.
- With the detail panel open, ⌘K starts on **Task detail**; Backspace climbs to
  **Tasks**. Visibility predicates and selection counts are evaluated when the
  layer is built, so selection-dependent actions appear in the palette exactly
  when they appear in the app bar.

Each row keeps the action's own label (tooltip/button child), icon, shortcut and
destructive colour. Activating a row closes the palette first and then runs the
same action trigger the app bar uses — no action logic is duplicated. Submit
actions go through their registered `LdSubmit`, bare-child actions through the
trigger from their builder. `PaletteCommand.onRun` exists for this bridge;
hand-written commands leave it null.

The task route also adds an **Actions** button to both app bars, which opens the
same palette without relying on the keyboard.

> Note: the example app binds ⌘K globally to its search field, so opening the
> task palette with ⌘K also re-focuses that search. In a real app the palette
> would own the shortcut. The app-bar **Actions** button is the reliable path in
> this prototype.

All three variants share one footer: on wide windows the hints sit left and the
count sits right; when the footer reflows on narrow windows, the count moves to a
centered line under the wrapped hints. The dock (B) stays inset from the window
edges, and on narrow windows the panels switch to near edge-to-edge insets so they
do not overflow.

## Wiring

| File | Purpose |
| --- | --- |
| `palette_data.dart` | command/group/layer model + sample commands + filtering |
| `palette_kit.dart` | shared keyboard/state machine, scrim, keycaps, hints, layer chips |
| `palette_spotlight.dart` | shared Spotlight panel used by A and B |
| `palette_scope.dart` | `PaletteScopeProvider` / controller for app-scoped layers |
| `monkey_palette.dart` | maps visible `LdMonkey` actions into layers for the task demo |
| `variants/command_palette_variant_a.dart` | Spotlight geometry |
| `variants/command_palette_variant_b.dart` | Command dock geometry |
| `variants/command_palette_variant_c.dart` | Console |
| `command_palette_prototype_page.dart` | route page, trigger, scope demo, floating switcher, result log |

Entry points added to the example app (remove them when this prototype retires):
`apps/example/lib/router.dart` and `apps/example/lib/window/drawer.dart`.
