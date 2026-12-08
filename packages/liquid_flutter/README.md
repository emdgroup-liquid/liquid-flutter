Please refer to the readme at the root of the repository or at

https://github.com/emdgroup-liquid/liquid-flutter?tab=readme-ov-file

## Command palette

`LdCommandPalette` is a keyboard-first command surface with three
presentations: Spotlight, Command dock and Console. Commands are contributed
by nested scopes, so a page can add its own actions without prop drilling. The
palette owns the modal route, search field, filtering, keyboard navigation,
tiers, scope cards, submit state and the final selection result.

### Quick start

Create one controller for the part of the app that shares commands, host it
above the scopes, and open the palette with `LdCommandPalette.show`:

```dart
final controller = LdCommandPaletteController();

LdCommandScopeHost(
  controller: controller,
  child: LdCommandScopeProvider(
    scope: LdCommandScope(
      id: 'workspace',
      title: 'Workspace',
      searchHint: 'commands',
      groups: [
        LdCommandGroup(
          id: 'actions',
          title: 'Actions',
          items: [
            LdCommand(
              id: 'new-document',
              title: const Text('New document'),
              leading: const Icon(LucideIcons.filePlus),
              invoke: (invocation) async {
                // Use invocation.context to open routes or modals on the app
                // navigator, not inside the palette route.
                return LdCommandDisposition.dismiss;
              },
            ),
          ],
        ),
      ],
    ),
    child: const MyScreen(),
  ),
);

final selection = await LdCommandPalette.show(
  context,
  controller,
  LdCommandPalettePresentation.spotlight,
);
```

`LdCommandPalette.show` returns an `LdCommandSelection?`: the selected command,
its tier path, the active scopes and the value supplied by the command. It is
`null` when the palette is dismissed. A command with a null `invoke` is pure
data; activating it returns its `id` as the value.

For a configurable shortcut, mount `LdCommandPalette` (or
`LdCommandPaletteShortcut`) near the top of a screen. It defaults to ⌘K on
macOS and Ctrl+K elsewhere and works regardless of the focused control:

```dart
LdCommandPalette(
  controller: controller,
  presentation: LdCommandPalettePresentation.console,
  child: const MyScreen(),
);
```

### Scopes and groups

A `LdCommandScope` is a labelled contribution with an id, an optional search
hint, an optional leading widget and a list of `LdCommandGroup`s. Providers
register their scope when mounted and remove it when unmounted. They nest, so
the contribution tree mirrors the widget tree.

- `LdScopeMode.inherit` (the default) appends to everything inherited from
  ancestors. Global and page-specific commands therefore appear together.
- `LdScopeMode.replace` discards everything accumulated so far and starts from
  that scope. Use it for a focused editor that should own the whole command
  set.

Scopes are composed root-to-leaf and deduplicated by command id; deeper
commands win. Sibling scopes keep tree order. Mounted scopes appear as cards
spanning the palette width above the search field, each showing the mounted
scope count. Tap the stack to fan it out vertically; the palette moves down so
the full stack stays visible. Tapping a card makes that scope active and
collapses the deck while deeper and sibling scopes stay mounted but dimmed.
The deck drops downward as it closes; Return also closes an open deck before
it runs a command. A collapsed deck only expands, so tapping a peeking card
cannot activate it. While the deck is open, tapping the backdrop collapses it
before another tap dismisses the palette. Backspace on an empty query climbs
one scope at a time and stops at the root.

```dart
LdCommandScopeProvider(
  scope: LdCommandScope(
    id: 'document',
    title: 'Design system notes',
    mode: LdScopeMode.inherit,
    groups: documentGroups,
  ),
  child: const DocumentEditor(),
);
```

### Tiers

Any command with `children` opens a tier instead of running. A tier is a
nested command list with its own title and keyboard navigation. Enter or
clicking opens it; Esc or Backspace on an empty query returns to the previous
tier. Tiers can be opened programmatically with
`LdCommandInvocation.pushTier`.

### Commands and dispositions

`LdCommand` runs immediately. `LdCommandDisposition` controls what happens
next:

- `dismiss` closes the palette and returns the selection (the default).
- `stayOpen` keeps the palette open, for example to show an inline result.

`LdSubmitCommand<Result>` is the async form. It accepts exactly one of:

- `config`: an `LdSubmitConfig<Result, LdCommandInvocation>`. The palette
  creates, initializes and disposes one controller per command id.
- `controller`: an existing `LdSubmitController` to observe and trigger. The
  palette never sets its argument or disposes it.

Submit commands render the loading subtitle, spinner, cancellation,
`LdExceptionView` with retry and automatic-retry countdown, and an optional
`resultBuilder` for inline results. `resultDisposition` defaults to `dismiss`;
use `stayOpen` together with `resultBuilder` to show a result. Errors always
keep the palette open. Configs with `autoTrigger` are rejected because the
palette is the trigger.

```dart
LdSubmitCommand<String>(
  id: 'sync',
  title: const Text('Sync workspace'),
  config: LdSubmitConfig<String, LdCommandInvocation>(
    loadingText: 'Syncing…',
    action: (_) async => 'Synced 12 documents',
  ),
  resultDisposition: LdCommandDisposition.stayOpen,
  resultBuilder: (context, result, controller) => Text(result),
);
```

### Presentations

`LdCommandPalettePresentation` has three values:

- `spotlight`: a compact panel near the top of the window.
- `dock` (also available as `commandDock`): the same panel docked to the
  trailing edge and inset from the window edges.
- `console`: a two-pane console with a group rail and detail strip. On phone
  widths the rail becomes a horizontal tab strip.

All three share the controller, item schema, keyboard model and row renderer.
`LdPalettePresentation` is a short alias.

### Monkey bridge

`LdMonkeyActionPaletteScope<T, IdType>` maps the currently visible `LdMonkey`
actions into a palette scope. Place it below the monkey action, selection,
layout and `LdMonkeyActionScope` providers, next to the page it describes:

```dart
LdMonkeyActionPaletteScope<Task, int>(
  id: 'task-master',
  title: 'Tasks',
  icon: LucideIcons.listChecks,
  locations: const [
    LdMonkeyActionLocation.masterAppBar,
    LdMonkeyActionLocation.masterSecondary,
  ],
  child: const TaskMasterPage(),
);
```

The bridge evaluates `LdMonkeyAction.isVisible` with
`LdMonkeyActionLocation.palette`, so an action must declare a visibility entry
for that location to appear. It reuses the action's label, icon, shortcuts and
trigger; submit actions reuse the `LdSubmitController` registered by
`LdMonkeyActionScope`, so app-bar buttons and palette rows share loading and
error state. Rows are grouped as Actions, Selection and Item. Actions without
a usable label are omitted rather than rendered as dead rows.

Add an app-bar action that calls `LdCommandPalette.show` for users who do not
want to use the keyboard.

### Controller and testing

`LdCommandPaletteController` owns scope registration, composition, filtering,
tier state, selection, submit controllers, activation and the final result. It
is a `ChangeNotifier` and can be unit tested without pumping widgets:

```dart
final controller = LdCommandPaletteController()
  ..registerScope(scope, depth: 1);

controller.open();
controller.setQuery('export');
await controller.activate();
expect(controller.selection?.command.id, 'export-pdf');
```

Use `LdCommandScopeProvider` when the scope belongs to a widget subtree, or
`registerScope`/`updateScope` when driving the controller directly.
