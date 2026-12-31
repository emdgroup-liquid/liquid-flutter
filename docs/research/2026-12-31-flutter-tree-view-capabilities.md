# Flutter tree-view capabilities, ecosystem, accessibility, and drag-and-drop — fact brief

Date: 2026-12-31
Ticket: [#283](https://github.com/emdgroup-liquid/liquid-flutter/issues/283) (child of map [#282](https://github.com/emdgroup-liquid/liquid-flutter/issues/282))

Scope: facts and constraints only, no Liquid Flutter design decisions. Flutter facts were
checked against the pinned SDK version in CI (`.github/workflows/pr_validation.yaml`:
`flutter-version: 3.50.0`, channel `stable`; `packages/liquid_flutter/pubspec.yaml` declares
`sdk: ">=3.5.0 <4.0.0"`, `flutter: ">=3.47.0"`). "3.50.0" below refers to that SDK
(`/Users/M277439/fvm/versions/3.50.0`, Flutter rev `ab2912035e`).

## 1. Virtualized hierarchical lists in Flutter

### Lazy slivers
- `SliverList` / `SliverList.builder` with `SliverChildBuilderDelegate` build children lazily
  (only those needed for the viewport + cache extent; "do not even have to be built until they
  are displayed": `packages/flutter/lib/src/widgets/scroll_delegate.dart`,
  `SliverChildBuilderDelegate` docs). `SliverList` uses `RenderSliverList`, which estimates
  off-screen extents by "dead reckoning" and corrects the scroll offset through
  `SliverGeometry.scrollOffsetCorrection` when an estimate is wrong
  (`packages/flutter/lib/src/rendering/sliver_list.dart`).
- Slivers with known per-row extents are cheaper and give exact scroll extents:
  `SliverFixedExtentList` (`itemExtent`), `SliverVariedExtentList` / `.builder`
  (`itemExtentBuilder`), `SliverPrototypeExtentList` (`prototypeItem`). "`RenderSliverFixedExtentBoxAdaptor`
  is more efficient than `RenderSliverList` because [it] does not need to perform layout on its
  children to obtain their extent in the main axis"
  (`rendering/sliver_fixed_extent_list.dart`). `ListView` asserts at most one of `itemExtent`,
  `prototypeItem`, `itemExtentBuilder`.
- `SliverEnsureSemantics` keeps a sliver's semantics children present while outside viewport and
  cache extent. Its docs explicitly warn that placing it after a lazy sliver (like `SliverList`)
  can expose an underestimated scroll extent and recommend fixed/varied/prototype-extent slivers
  instead; there is an open TODO for revealing off-screen items
  (`flutter/flutter#166703`) (`widgets/sliver.dart`, `SliverEnsureSemantics`).

### Flattened rows, keys, state, and keep-alive
- A flat list of visible node ids/tuples mapped to lazy rows is the standard shape; packages
  below do this (e.g. `flutter_fancy_tree_view`'s `SliverTree` flattens via
  `TreeController.depthFirstTraversal` and feeds `SliverList.builder`).
- `findChildIndexCallback` (`ChildIndexGetter`): "If null, a child widget may not map to its
  existing RenderObject when order of children changes. This may result in state-loss."
  (`widgets/scroll_delegate.dart`). Keyed children + this callback preserve element/render
  state when indices shift (needed for insertion/removal above the viewport, expansion, lazy
  inserts). `findItemIndexCallback` is the newer name in `ListView.separated`
  (`findChildIndexCallback` deprecated after v3.37.0-1.0.pre).
- `addAutomaticKeepAlives` (default `true`) wraps each child in `AutomaticKeepAlive`, which
  configures `KeepAlive` in response to `KeepAliveNotification` (or
  `AutomaticKeepAliveClientMixin`); docs note it can be "more efficient" to disable it when no
  child keeps alive, and children manually managing keep-alive must disable it
  (`widgets/sliver.dart`, `widgets/automatic_keep_alive.dart`). Kept-alive children remain in
  memory while off-screen (`rendering/sliver_multi_box_adaptor.dart`, `KeepAliveParentDataMixin`).
- `cacheExtent` / `scrollCacheExtent` (`ScrollCacheExtent.pixels` / `.viewport`) control how far
  beyond the viewport children are built and retained.
- `SliverChildBuilderDelegate` adds `IndexedSemantics` around children by default
  (`addSemanticIndexes: true`) because `CustomScrollView` requires indexed semantic children.
- Layout of `SliverList` does not know off-screen item heights; scroll extent is an estimate that
  improves as items are laid out and is corrected when estimates mismatch
  (`rendering/sliver_list.dart`).

### Scroll-to-index / reveal
- `ScrollPosition.ensureVisible(RenderObject object, {alignment = 0.0, duration,
  curve, alignmentPolicy = ScrollPositionAlignmentPolicy.explicit, targetRenderObject})`
  (`widgets/scroll_position.dart`); `Scrollable.ensureVisible(BuildContext context, ...)` applies
  it to every enclosing scrollable (`widgets/scrollable.dart`). `ScrollPositionAlignmentPolicy`
  has `explicit`, `keepVisibleAtEnd`, `keepVisibleAtStart`.
  `ScrollPosition.correctBy(double correction)` exists for layout-time offset corrections.
- `ScrollController` (`jumpTo`, `animateTo`, `initialScrollOffset`, `keepScrollOffset`,
  `onAttach`, `onDetach`) plus `Scrollable.maybeOf` are the standard hooks for index-driven
  scrolling; a flattened tree has to map node → current visible-index (or find its rendered
  object if on-screen) before scrolling, since lazy off-screen rows have no `RenderObject`.
- `Scrollable.ensureVisible` walks all enclosing scrollables; for an item inside an
  off-screen/lazy row, the row must first be built or the list scrolled by offset.

### Expansion above the viewport (anchoring)
- There is no built-in "maintain visual anchor while rows above the viewport are
  inserted/removed" mode on `SliverList`/`ScrollPosition` in 3.50.0. The available primitives
  are keyed children + `findChildIndexCallback` to preserve render objects and
  `ScrollPosition.correctBy` / scroll offset adjustment at layout time
  (`widgets/scroll_delegate.dart`, `widgets/scroll_position.dart`).
- `RenderSliverList` uses `SliverGeometry.scrollOffsetCorrection` only to correct its own
  extent estimation errors, not for arbitrary content insertion above the viewport.

## 2. Accessibility: semantics, roles, platform backing

### SemanticsRole in Flutter 3.50.0
- `SemanticsRole` enum (`engine/src/flutter/lib/ui/semantics.dart`, Dart 3.50.0):
  `none, tab, tabBar, tabPanel, dialog, alertDialog, table, cell, row, columnHeader,
  dragHandle, spinButton, comboBox, menuBar, menu, menuItem, menuItemCheckbox, menuItemRadio,
  list, listItem, form, tooltip, loadingSpinner, progressBar, hotKey, radioGroup, status, alert,
  complementary, contentInfo, main, navigation, region, slider, listBox, option` (plus text-input
  roles). **There is no `tree`, `treeItem`, or `group` role** in the pinned version.
- Flutter exposes tree-relevant *properties/actions* independent of role:
  `SemanticsProperties.expanded` (`bool?`), `selected` (`bool?`), `checked`, `mixed`, `toggled`,
  `button`, `header`, `headingLevel`, `focusable` (deprecated after v3.36), `focused`, `enabled`,
  `hidden`, `link`, `identifier`, `controlsNodes`, and actions `onExpand`, `onCollapse`, `onTap`,
  `onFocus`, `onDidGainAccessibilityFocus` (`packages/flutter/lib/src/semantics/semantics.dart`,
  `widgets/basic.dart` `Semantics` constructor).
- Debug role checks (`_DebugSemanticsRoleChecks`, `semantics/semantics.dart`) only validate roles
  with structural rules (tab→tabBar, listItem parent must have role `list`, table/cell/row,
  menu/menuBar/menuItem, radioGroup, etc.); `list` requires no check, `listItem` requires parent
  role `list` (`_semanticsListItem`: `"parent node ... doesn't have the role ... list"`).
- Semantics consistency errors exist for expand/collapse state: an expanded node cannot carry an
  expand action and a collapsed node cannot carry a collapse action
  (`semantics.dart`). `onExpand` is set when collapsed, `onCollapse` when expanded.

### Platform bridges (3.50.0)
- **Android** (`engine/.../shell/platform/android/io/flutter/view/AccessibilityBridge.java`,
  `BaseRoleConfigurator.java`, `RoleConfiguratorFactory.java`): expanded/collapsed state
  (`setExpandedState`, `ACTION_EXPAND` / `ACTION_COLLAPSE`) is only configured on **API 36+**
  (`configureExpanded`). `configureSelectable` sets `setSelected(IS_SELECTED)` on all versions.
  Collection/item configs derive from scroll actions; `list` role maps to
  `android.widget.ListView` className. There is no tree role.
- **iOS** (`engine/.../shell/platform/darwin/ios/framework/Source/SemanticsObject.mm`):
  `accessibilityTraits` maps `IS_SELECTED` → `UIAccessibilityTraitSelected`, plus button, header
  (`UIAccessibilityTraitHeader`, treated as heading by VoiceOver), link, image, updatesFrequently.
  No expand/collapse trait or action handling was found in the iOS bridge.
- **macOS** (`engine/.../platform/darwin/macos/.../AccessibilityBridgeMac.mm`): the generic AX
  bridge handles `ax::mojom::Role::kTree`/`kTreeItem` expanded/collapsed events
  (RowExpanded/RowCollapsed) and active-descendant changes, but Flutter's `SemanticsRole` does
  not produce a tree role; macOS maps flutter semantics through `ui::AXPlatformNode`.
- **Web** (`engine/.../lib/web_ui/lib/src/engine/semantics/`): `EngineSemanticsRole` implements
  a subset (tab, table, menu, list, listItem, landmarks, etc.) with a TODO for unimplemented
  roles (`flutter/flutter#159741`). `expandable.dart` maps `isExpanded` → `aria-expanded` (unset
  when no expandable state); `checkable.dart` sets `aria-selected` only for roles that support
  it; `list.dart` maps semantic list → `role=list`, list item → `role=listitem`. No tree mapping.
- **Flutter semantic tree is virtualized-aware**: `WidgetsBinding` / `RenderViewport` split
  semantics into inner scrollable nodes; off-screen children are not in the semantics tree unless
  `SliverEnsureSemantics` is used (`widgets/scrollable.dart`, `widgets/sliver.dart`).

### WAI-ARIA Authoring Practices (APG) tree view model
Sources: <https://www.w3.org/WAI/ARIA/apg/patterns/treeview/>,
<https://www.w3.org/WAI/ARIA/apg/patterns/treeview/examples/treeview-1a/> (keyboard section of
the pattern page), WAI-ARIA 1.2 <https://www.w3.org/TR/wai-aria-1.2/#tree>.

- **Roles/structure**: one `tree` (or `treegrid`) owns `treeitem` nodes; a parent `treeitem`
  owns a `group` containing its children. The tree must have an accessible name
  (`aria-labelledby` or `aria-label`). Vertical orientation is the default
  (`aria-orientation` only needed for horizontal).
- **States**: parent `treeitem`s expose `aria-expanded="true|false"`; end nodes must **not** have
  `aria-expanded`. Multi-select trees set `aria-multiselectable="true"` on the tree. Selection is
  exposed via `aria-selected` (single-select recommended) or `aria-checked` (multi-select
  recommended), consistently; selectable-but-unselected nodes set the attribute to `false`;
  non-selectable nodes omit both.
- **Virtualized/dynamic trees**: "if the complete set of nodes is not in the DOM" (e.g. dynamic
  loading or virtualization), every `treeitem` must have `aria-level`, `aria-setsize`, and
  `aria-posinset`. ARIA 1.2 also defines these attributes on `treeitem` (superclass `listitem`,
  supported attributes include `aria-expanded`, `aria-level`, `aria-posinset`, `aria-selected`,
  `aria-setsize`).
- **Focus/selection**: keyboard focus and selection are distinct concepts. Single-select: on
  entry, focus goes to the selected node if any, else the first node. Multi-select: focus goes to
  the first selected node if any, else the first node. "Selection follows focus" is an optional
  behavior with trade-offs ("selection follows focus" vs explicit selection). `aria-activedescendant`
  on the tree is an alternative to DOM focus on each item.
- **Keyboard model** (APG tree view pattern):
  - `Up` / `Down`: previous / next visible (focusable) node; does not open/close nodes.
  - `Left`: open node → close it (focus stays); child node that is closed or an end node → move
    focus to parent (focus stays); root that is closed/end → nothing.
  - `Right`: closed node → open it (focus stays); open node → move focus to first child; end
    node → nothing.
  - `Home` / `End`: first node / last visible node (without opening nodes).
  - `Enter`: perform the node's default action (for a parent, usually open/close; in
    single-select trees where selection does not follow focus, typically select the focused
    node).
  - `Space`: in the multi-select recommended model, toggles selection of the focused node;
    optional multi-select modifiers include `Shift+Down`/`Shift+Up`, `Shift+Space`,
    `Ctrl+Shift+Home`/`Ctrl+Shift+End`, `Ctrl+A`. The single-select pattern relies on `Enter`
    (or "selection follows focus").
  - **Type-ahead**: recommended for all trees, especially with >7 root nodes. Typing a character
    moves focus to the next node whose name starts with it; rapid multiple characters match a
    string prefix; optional `*` expands all siblings at the same level.
  - **Page Up / Page Down are not part of the APG tree view keyboard model** (they are not listed
    on the tree view pattern page).

### Focus in Flutter for flattened/virtualized trees
- `Focus` / `FocusNode` (`widgets/focus_scope.dart`, `widgets/focus_manager.dart`):
  `focusNode`, `onFocusChange`, `includeSemantics`, `canRequestFocus`, `skipTraversal`,
  `descendantsAreFocusable`, `onKeyEvent`. Nodes not attached to the widget tree cannot hold
  focus; `FocusNode.dispose` detaches it. A lazy row that is scrolled out of existence loses its
  `FocusNode` unless keep-alive or a container-level focus model is used.
- `FocusTraversalGroup`, `ReadingOrderTraversalPolicy`, `OrderedTraversalPolicy`,
  `FocusTraversalOrder` (`widgets/focus_traversal.dart`); `FocusableActionDetector` combines
  `Focus`, `MouseRegion`, `Actions`, `Shortcuts` and supports `onShowFocusHighlight`
  (`widgets/actions.dart`). `Semantics.focused` is separate from accessibility focus.
- Flutter `Semantics` has no direct API for `aria-level` / `posinset` / `setsize`; those are
  only available through the semantic label/value/identifier fields or platform-specific work.
- `SemanticsAction.expand` / `collapse` exist; platform support varies as noted above (Android
  API 36+; iOS bridge has no expand action handling; web maps `aria-expanded`).

## 3. Drag & drop in Flutter 3.50.0

Source: `packages/flutter/lib/src/widgets/drag_target.dart`,
`packages/flutter/lib/src/widgets/scrollable_helpers.dart`,
`packages/flutter/lib/src/material/reorderable_list.dart`,
`packages/flutter/lib/src/widgets/reorderable_list.dart`.

- **Draggable API**: `Draggable<T>` (`data`, `axis`, `affinity`, `feedback`, `childWhenDragging`,
  `dragAnchorStrategy` = `childDragAnchorStrategy` | `pointerDragAnchorStrategy`,
  `maxSimultaneousDrags`, `onDragStarted`, `onDragUpdate`, `onDragEnd`, `onDraggableCanceled`,
  `onDragCompleted`, `feedbackOffset`, `rootOverlay = false`, `hitTestBehavior = deferToChild`,
  `allowedButtonsFilter`, `ignoringFeedbackPointer = true`,
  `ignoringFeedbackSemantics = true`). Default recognizer is
  `ImmediateMultiDragGestureRecognizer` (horizontal/vertical affinity variants exist).
  `LongPressDraggable<T>` extends `Draggable` with `delay` and `hapticFeedbackOnStart`
  (uses `DelayedMultiDragGestureRecognizer`).
- **Feedback overlay**: `feedback` is inserted in the nearest `Overlay` (or root overlay with
  `rootOverlay: true`); position is driven by `_DragAvatar`. `ignoringFeedbackPointer` defaults
  to `true`; `ignoringFeedbackSemantics` defaults to `true` (drag feedback is normally excluded
  from semantics).
- **Hit testing / targets**: on update, `_DragAvatar.updateDrag` calls
  `WidgetsBinding.instance.hitTestInView(result, globalPosition + feedbackOffset, viewId)` and
  collects `_DragTargetState` instances from `MetaData` / `RenderMetaData`. `DragTarget<T>`
  defaults `hitTestBehavior` to `HitTestBehavior.translucent`; callbacks
  `onWillAcceptWithDetails`, `onAcceptWithDetails`, `onLeave`, `onMove`,
  `builder(context, candidateData, rejectedData)`; `DragTargetDetails<T>(data, offset)`.
  `onWillAccept` / `onAccept` are deprecated ("Use onWillAcceptWithDetails instead.").
- **Nested targets**: `_DragAvatar` keeps `_enteredTargets`; the innermost/first target that
  accepts becomes `_activeTarget`; drop goes to the active target. A `DragTarget` inside each
  row can implement before/after/inside zones by subdividing the row bounds from
  `DragTargetDetails.offset` (this is what `flutter_fancy_tree_view` does).
- **Auto-scroll during drag**: `EdgeDraggingAutoScroller` (`widgets/scrollable_helpers.dart`,
  exported by `widgets.dart`): constructed with a `ScrollableState`, `velocityScalar`, and
  optional `onScrollViewScrolled`; `startAutoScrollIfNecessary(Rect dragTarget)` /
  `stopAutoScroll()`. Velocity = over-drag distance × `velocityScalar`; over-drag per step is
  capped (20 px); it calls `scrollable.position.animateTo(newOffset, duration:
  1000 / velocityScalar ms, curve: linear)`. It refuses to scroll when the resolved physics says
  `shouldAcceptUserOffset(position) == false`, and asserts the drag target rect is not larger
  than the scrollable. Used by `SliverReorderableList` (default velocity scalar 50) and
  `ReorderableListView`.
- **Material reorder defaults** (`material/reorderable_list.dart`): `buildDefaultDragHandles`
  shows an explicit drag handle (`ReorderableDragStartListener`, immediate recognizer, grab
  cursor) on desktop (Linux/Windows/macOS), and wraps the whole item in
  `ReorderableDelayedDragStartListener` (delayed recognizer) on mobile (iOS/Android/Fuchsia).
  All items require keys; `proxyDecorator` animates Material elevation 0→6; moving items use an
  `OverlayEntry` in `Overlay.of(context)`. `SliverReorderableList` supports reordering within a
  list (not reparenting).
- **Taps vs drags**: immediate draggables in a scrollable conflict with scroll drags and taps;
  `LongPressDraggable` or a dedicated drag handle are the framework patterns to avoid stealing
  taps/scrolls. `Draggable.allowedButtonsFilter` limits which mouse buttons initiate a drag.
- Drag feedback/overlay and hit testing happen in global coordinates; lazy rows scrolled out of
  the viewport no longer exist, so drag targets only cover rendered rows (auto-scroll must
  bring others into existence).

## 4. Ecosystem packages / approaches

Versions and metadata from pub.dev API and source tarballs (fetched 2026-12-31).

| Package | Latest / published | Repo status | Virtualized | Lazy load | Keyboard / focus / semantics | DnD |
|---|---|---|---|---|---|---|
| `flutter_treeview` | 1.0.7+1, 2022-01-31 | Bitbucket, SDK constraint `>=2.15.1 <3.0.0` (not Dart 3 resolvable) | No: plain `ListView(children: ...)` over eagerly built recursive `TreeNode`s | No | None | None |
| `supertreeview` | **Not found on pub.dev** (404; GitHub repo search returns 0) | n/a | n/a | n/a | n/a | n/a |
| `flutter_fancy_tree_view` | 1.6.0, 2024-04-24 (repo `baumths/flutter_tree_view`, archived 2025-03-28; pub score tags `is:discontinued`) | Archived; `flutter_fancy_tree_view2` 2.0.0 (2026-11-10, community fork) exists | Yes: `SliverTree` wraps `SliverList.builder` over flattened `depthFirstTraversal`; `SliverAnimatedTree`/`AnimatedTreeView` animate expansion by rendering the animating subtree in one `Column` item with `maxNodesToShowWhenAnimating` default 50 (not lazy during animation) | Controller supports `roots`, `childrenProvider`, `parentProvider`, `defaultExpansionState`, expand/collapse/toggle/expandAncestors/expandAll/collapseAll, `checkNodeHasAncestor`, `search`, `rebuild` | None found in package source (no `Focus`/`Semantics`/`Shortcuts`/keyboard handling) | `TreeDraggable` (wraps `Draggable` or `LongPressDraggable` with `longPressDelay`, `collapseOnDragStart`, `autoScrollSensitivity` via `EdgeDraggingAutoScroller(velocityScalar: 20)`, keep-alive while dragging), `TreeDragTarget` (wraps `DragTarget`, expand-on-hover after 1 s `toggleExpansionDelay`, refuses collapsing a target that is an ancestor of the dragged node, rejects self-drop, `TreeDragAndDropDetails` exposes `dropPosition` + `targetBounds` for before/after/inside zones; ancestor check requires `parentProvider`); `TreeIndentation` guides, `FolderButton` with focusNode |
| `two_dimensional_scrollables` | 0.5.9, 2026-12-14 (official `flutter/packages`; SDK ^3.13.0, flutter >=3.47.0) | Active | 2D `TreeView` over `TwoDimensionalViewport`/`RenderTreeViewport`; `TreeRowBuilderDelegate` lazy rows with `rowCount`, `addAutomaticKeepAlives`; default row extent 40 px (`_kDefaultRowExtent` in `tree.dart`), variable extents via `TreeSpanExtent` / `FixedTreeRowExtent` | `TreeViewNode<T>` (content, children, expanded state, parent, depth) managed by `TreeViewController` (isExpanded, isActive, toggle/expand/collapse/expandAll/collapseAll, getNodeFor, getActiveIndexFor) | No keyboard/focus/semantics found in `tree_view` source; node toggling via a `GestureDetector` on tap | None |
| `flutter_list_view` | 1.1.29, 2024-12-17 (`robert-luoqing/flutter_list_view`, last push 2024-12-17) | Not archived; low activity | Yes (list, not tree): `FlutterListView` + delegate with `jumpToIndex`/`scrollToIndex`, `keepPosition` (uses `onItemKey`), sticky headers, pull-to-refresh, item reuse (`disableCacheItems`, `onIsPermanent`), `preferItemHeight`/`onItemHeight` | n/a (no tree model) | n/a | n/a |
| `super_sliver_list` | 0.4.1, 2024-03-26 (`superlistapp/super_sliver_list`, last push 2026-12-08) | Active | Drop-in `SliverList`/`ListView` for large variable-extent lists; estimates off-screen extents and corrects scroll position; `ListController.jumpToItem`/`animateToItem`, `estimateExtent`, `ExtentPrecalculationPolicy` | n/a | n/a | n/a |
| `scrollable_positioned_list` | 0.3.8, 2023-05-08 (`google/flutter.widgets`, archived 2024-08-08) | Archived | Yes (list), but requires its own scroll view; docs note limitations with `Scrollbar` and other slivers | n/a | n/a | n/a |

Notes:
- `two_dimensional_scrollables` README states: "After rolling to stable, these classes may be
  deprecated, or more likely made to be typedefs/subclasses of the framework core tree
  components" — i.e. a framework 1D sliver tree is anticipated but not present in 3.50.0.
  `TreeView` is a 2D scroll view (two nested scrollables, diagonal drag behavior), and expanding
  /collapsing animates rows via per-node `AnimationController`s (default 150 ms linear;
  `AnimationStyle.noAnimation` disables).
- `flutter_fancy_tree_view`'s lessons: flattening + `SliverList.builder` is simple and
  virtualized; its animated expansion falls back to a non-lazy `Column` (capped at 50 nodes);
  DnD helpers cover hover auto-expand, ancestor guard, drop-zone thirds from `targetBounds`, and
  `EdgeDraggingAutoScroller`; focus/keyboard/semantics are left to the app.
- `flutter_treeview` builds all nodes eagerly (recursive widget children in a `ListView`), has no
  lazy loading, and cannot resolve under Dart 3.
- `supertreeview` named in the ticket does not exist on pub.dev; similarly named packages exist
  (`super_tree`, `tree_view`, `flutter_simple_treeview`, `animated_tree_view`), none verified
  here as tree-specific with virtualization + DnD.

## 5. Testing and golden constraints for virtualized lists

### Widget tests (`flutter_test` 3.50.0)
- Default test surface: `_kDefaultTestViewportSize = Size(800.0, 600.0)` logical pixels
  (`packages/flutter_test/lib/src/binding.dart`); controllable via
  `tester.view.physicalSize`, `tester.view.devicePixelRatio`, or
  `tester.binding.setSurfaceSize(Size?)` (reset with `setSurfaceSize(null)`, `tester.view.reset()`;
  see `packages/liquid_flutter_test_utils/lib/multi_golden_test.dart` `resetTester`).
- Lazy slivers only build children within viewport + cache extent. Consequently:
  `find.text(...)` / `find.byKey(...)` find nothing for unbuilt off-screen rows; tests must
  scroll or resize the surface. `SliverEnsureSemantics` only affects semantics inclusion, not
  widget building.
- Scroll helpers on `WidgetTester`:
  `ensureVisible(Finder)` (calls `Scrollable.ensureVisible(element(finder))`);
  `scrollUntilVisible(Finder, double delta, {FinderBase<Scrollable>? scrollable,
  int maxScrolls = 50, Duration duration = 50ms, bool continuous = false})` and
  `dragUntilVisible(Finder, FinderBase<Scrollable>? view, Offset moveStep,
  {int maxIteration = 50, Duration duration = 50ms, bool continuous = false})` — both scroll
  until the finder matches and call `Scrollable.ensureVisible` at the end
  (`packages/flutter_test/lib/src/controller.dart`). Note these require the finder to eventually
  match as the list scrolls (index-based jump via controller is often needed for far-away rows).
- `pumpAndSettle([Duration duration = 100ms, EnginePhase phase = EnginePhase.sendSemanticsUpdate,
  Duration timeout = 10 minutes])` pumps until no scheduled frames; it throws
  `FlutterError('pumpAndSettle timed out')` when animations keep scheduling frames
  (`flutter_test/lib/src/widget_tester.dart`). Edge auto-scroll (`animateTo`), drag feedback,
  and animated expansion need bounded `pump(duration)` steps instead of relying on
  `pumpAndSettle` where an animation is continuously restarted, and repeated animations will
  make `pumpAndSettle` time out.
- Semantics testing: `SemanticsController` via `tester.semantics`
  (`getSemantics(finder)` / `find`), `matchesSemantics` / `containsSemantics` matchers, and
  `isSemantics` (`flutter_test/lib/src/controller.dart`, `matchers.dart`, `finders.dart`).
  Simulated semantics actions can be sent via the semantics controller (e.g. tap, dismiss) and
  keyboard via `tester.sendKeyEvent(LogicalKeyboardKey...)`.
- Because `SemanticsRole` has no tree roles, semantics tests can only assert available flags
  (`expanded`, `selected`, etc.), actions (`onExpand`/`onCollapse`), and labels/roles
  (`list`/`listItem`).

### Golden testing in this repo
- `packages/liquid_flutter_test_utils` provides `multiGolden` (see `lib/multi_golden_test.dart`),
  which for each theme size / brightness / orientation / frame option sets
  `tester.view.devicePixelRatio`, `tester.view.physicalSize`,
  `tester.binding.setSurfaceSize(...)`, loads app fonts (`loadAppFonts`), renders the scenario
  (calling `tester.pumpAndSettle()` after placement), and performs **widget-tree golden**
  comparison via `widgetTreeMatchesGolden` (XML under `test/golden_widget_trees`, default path
  in `lib/widget_tree_test.dart`; PNG screenshots are only generated to
  `test/failures/golden_widget_trees` for debugging on mismatch). Pixel goldens in this repo
  use `golden_toolkit`'s `screenMatchesGolden` / `matchesGoldenFile` in individual
  `*_golden_test.dart` files (e.g. `packages/liquid_flutter/test/accordion_golden_test.dart`).
- `defaultIgnoredWidgets` in `lib/widget_tree_test.dart` strips `Semantics`, `Focus`, `Actions`,
  `MouseRegion`, `AnimatedBuilder`, `MediaQuery`, etc. from widget-tree goldens — so
  semantics/focus/gesture wiring is not captured by the XML widget-tree golden and needs
  dedicated widget tests. `WidgetTreeOptions` allow `findWidget`, `IncludeWidgetBounds`,
  ignored-widget overrides.
- `golden_toolkit` 0.15.0 is used by `packages/liquid_flutter/test/*_golden_test.dart`;
  repo tests set surface size and call `resetTester` to avoid cross-test contamination
  (`multi_golden_test.dart`).
- Virtualized lists in goldens: only rows within viewport + cache extent paint, so a golden of a
  scrollable tree captures the visible rows only; off-screen rows need explicit scroll position
  or larger surface size. Pixel goldens depend on fonts (`loadAppFonts`), devicePixelRatio, and
  surface size.
- Repo pre-push checks are Melos scripts (`melos run analyze`, `melos run test`; see root
  `pubspec.yaml` and `AGENTS.md`). `packages/liquid_flutter/test/list_test.dart` shows the
  repo's widget-test pattern (`MaterialApp` + `Scaffold` + `LdThemeProvider` + `Directionality`).

## 6. Source index

- Flutter SDK 3.50.0 (local `/Users/M277439/fvm/versions/3.50.0`, matching CI pin):
  `engine/src/flutter/lib/ui/semantics.dart`;
  `packages/flutter/lib/src/semantics/semantics.dart`;
  `packages/flutter/lib/src/widgets/basic.dart`;
  `packages/flutter/lib/src/widgets/sliver.dart`;
  `packages/flutter/lib/src/widgets/scroll_delegate.dart`;
  `packages/flutter/lib/src/widgets/scroll_view.dart`;
  `packages/flutter/lib/src/widgets/scroll_position.dart`;
  `packages/flutter/lib/src/widgets/scrollable.dart`;
  `packages/flutter/lib/src/widgets/scrollable_helpers.dart`;
  `packages/flutter/lib/src/widgets/drag_target.dart`;
  `packages/flutter/lib/src/widgets/reorderable_list.dart`;
  `packages/flutter/lib/src/material/reorderable_list.dart`;
  `packages/flutter/lib/src/rendering/sliver_list.dart`;
  `packages/flutter/lib/src/rendering/sliver_fixed_extent_list.dart`;
  `packages/flutter/lib/src/rendering/sliver_multi_box_adaptor.dart`;
  `packages/flutter/lib/src/widgets/focus_scope.dart`;
  `packages/flutter/lib/src/widgets/focus_manager.dart`;
  `packages/flutter/lib/src/widgets/focus_traversal.dart`;
  `packages/flutter/lib/src/widgets/actions.dart`;
  `packages/flutter/lib/src/widgets/automatic_keep_alive.dart`;
  `engine/src/flutter/shell/platform/android/io/flutter/view/AccessibilityBridge.java`,
  `BaseRoleConfigurator.java`, `RoleConfiguratorFactory.java`;
  `engine/src/flutter/shell/platform/darwin/ios/framework/Source/SemanticsObject.mm`;
  `engine/src/flutter/shell/platform/darwin/macos/framework/Source/AccessibilityBridgeMac.mm`,
  `FlutterPlatformNodeDelegateMac.mm`;
  `engine/src/flutter/lib/web_ui/lib/src/engine/semantics/semantics.dart`, `list.dart`,
  `expandable.dart`, `checkable.dart`;
  `packages/flutter_test/lib/src/binding.dart`, `controller.dart`, `widget_tester.dart`,
  `matchers.dart`, `finders.dart`.
- W3C: <https://www.w3.org/WAI/ARIA/apg/patterns/treeview/>,
  <https://www.w3.org/TR/wai-aria-1.2/#tree>.
- pub.dev: <https://pub.dev/packages/flutter_treeview>,
  <https://pub.dev/packages/flutter_fancy_tree_view>,
  <https://pub.dev/packages/flutter_fancy_tree_view2>,
  <https://pub.dev/packages/two_dimensional_scrollables>,
  <https://pub.dev/packages/flutter_list_view>,
  <https://pub.dev/packages/super_sliver_list>,
  <https://pub.dev/packages/scrollable_positioned_list>.
- Repo files: `.github/workflows/pr_validation.yaml`,
  `packages/liquid_flutter/pubspec.yaml`,
  `packages/liquid_flutter_test_utils/lib/multi_golden_test.dart`,
  `packages/liquid_flutter_test_utils/lib/widget_tree_test.dart`,
  `packages/liquid_flutter_test_utils/lib/golden_utils.dart`,
  `packages/liquid_flutter/test/list_test.dart`.
