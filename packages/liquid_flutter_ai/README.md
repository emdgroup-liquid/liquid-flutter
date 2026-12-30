# liquid_flutter_ai

Presentational AI conversation UI for
[Liquid Flutter](https://pub.dev/packages/liquid_flutter): message list, compose
bar, bubbles, tool/approval/reasoning cards, activity grouping, send-fly,
approval allow-rules, GenUI surfaces, and usage/cost UI.

Part of the [liquid-flutter](https://github.com/emdgroup-liquid/liquid-flutter)
monorepo.

Pure-Dart allow-rule and GenUI schema helpers live in
[liquid_flutter_ai_shared](https://pub.dev/packages/liquid_flutter_ai_shared)
(re-exported from this package).

## Features

- **`LdConversation`** — reversed conversation list with optional activity
  grouping and approval wiring.
- **`LdComposeBar`** — bottom compose bar (text, attachments, optional voice,
  and a compact options row above the input).
- **Bubbles** — user, agent Markdown, tool call, approval, reasoning, system
  prompt, and activity groups.
- **`LdSendFlyScope`** — animated send-from-compose-to-list transition.
- **Allow-rules** — picker/editor UI on top of `liquid_flutter_ai_shared`.
- **GenUI** — Liquid catalog helpers and surface widgets (`buildLdCatalog`,
  surface manager / strip).
- **Usage** — context usage indicator and cost modal helpers.
- **Compaction** — animated conversation compaction modal and inline
  compaction summary row.

## Installation

```bash
flutter pub add liquid_flutter_ai
```

Requires [liquid_flutter](https://pub.dev/packages/liquid_flutter) and
[liquid_flutter_md](https://pub.dev/packages/liquid_flutter_md).

## Usage

The host owns three required controllers and keeps them alive for the widget
tree: `LdConversationController` (`setItems`, `appendItem`, `beginTurn` /
`finishTurn`), `LdAgentTaskPanelController` (`setTasks`), and
`LdComposeBarController` (draft text controller and focus node, attachments,
`isBusy`, and optional `onSend` / `onStop` callbacks).

```dart
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';

// Host-owned state
final conversation = LdConversationController(items: items);
final tasks = LdAgentTaskPanelController(tasks: agentTasks);
final compose = LdComposeBarController(
  isBusy: agent.isRunning,
  onStop: agent.stop,
  onSend: (text) { /* steer / queue the message */ },
);

// Task panel wrapping the conversation list (newest near the compose bar)
LdAgentTaskPanel(
  controller: tasks,
  child: LdConversation(
    controller: conversation,
    approval: LdConversationApprovalActions(
      onApprove: (item) { /* ... */ },
      onDeny: (item) { /* ... */ },
    ),
  ),
);

// Compose bar wrapping page content
LdComposeBar(
  controller: compose,
  child: yourScaffoldBody,
);
```

Each widget auto-provides its controller to its subtree. Feedback from domain
transitions is emitted through core `LdFeedback.emit` while a widget is
mounted:

| Widget | Transition | Generic cue |
| --- | --- | --- |
| `LdConversation` | Pending `LdApprovalItem` appended to the transcript | `thump` |
| `LdConversation` | `LdConversationController.finishTurn()` after `beginTurn()` (normal completion; pass `cancelled: true` when stopped/interrupted) | `thump` |
| `LdAgentTaskPanel` | `TaskAdded` or `TaskCompleted` | `tap` (staggered by `liquid_feedback` burst spacing) |
| `LdComposeBar` | `StopRequested` (stop button or hold-to-stop menu) | `cancel` |

Seed history, prepended/reordered/swapped items, approval resolutions, normal
sends, and send-now are silent. The package depends only on core
`liquid_flutter` feedback; to deliver synthesized sounds and paired haptics,
wrap the subtree in `LdFeedbackProvider` from the opt-in
[`liquid_feedback`](https://pub.dev/packages/liquid_feedback) package. Without
it, events fall back to the core `LdThemeProvider` haptic backend (or
`NullFeedbackBackend`).

While `isBusy`, typing swaps the stop button for the send button. A normal send
steers the running turn (queue for the next turn); holding the send button
offers **Stop** and **Send now**. Hosts using `LdOutgoingScope` receive the
choice as `LdOutgoingMessage.intent` (`LdSendIntent.steer` or
`LdSendIntent.sendNow`); alternative hosts can observe
`LdComposeBarController.events` (`SendRequested` with text, attachments, and
intent) or use its `onSend` / `onStop` callbacks.

Compose-time options such as context usage, the agent task list, model and
effort pickers sit as compact chips in `LdComposeBar.options` above the input.
Use `LdComposeOption` for custom triggers and `LdChooseOptionTrigger` as the
`triggerBuilder` of an `LdChoose`:

```dart
LdComposeBar(
  controller: compose,
  options: [
    LdContextUsageIndicator(contextUsage: usage, onTap: showUsage),
    LdAgentTaskOption(tasks: agent.tasks),
    LdChoose.fromSelectItems<Model>(
      label: 'Model',
      value: {agent.model},
      items: models,
      onChanged: (ids) => agent.selectModel(ids.first),
      triggerBuilder: (context, config) => LdChooseOptionTrigger(
        config: config,
        leading: const Icon(LucideIcons.cpu),
      ),
    ),
    LdComposeMenuOption<Effort>(
      value: agent.effort,
      items: efforts,
      onChanged: agent.selectEffort,
    ),
  ],
  child: body,
);
```

`LdAgentTaskOption` shows the focused task with its progress count, sizes its
label to the focused task, scrolls the label to the active task as the plan
advances, and opens a popover listing the full plan with edge fades and
animated scrolling; it renders nothing while there are no tasks. The options
row wraps onto multiple lines and sits directly over an outside gradient scrim
that fades from transparent to `theme.surface` (the raw app bar pattern).
Options use the `LdButton.outline` style for a solid surface fill and border,
so pills stay readable over the transcript without a wrapper container.

Steered messages arrive as `LdMessageDelivery.queued`. `LdConversation` pins
queued messages below the streaming turn and `LdUserBubble` shows a muted
**Pending** caption with a force-send button. Promote queued messages when the
turn ends with `LdOutgoingScope.of(context).sendQueuedNow(id)`; pass
`sendNow` to `LdOutgoingScope` to distinguish forced delivery from the initial
steer, otherwise the original `send` callback is reused.

Entrance animations run only for pieces appended during a running turn. Seed
history, transcripts loaded after mount, prepended history, and rows rebuilt
while scrolling render immediately instead of animating in again. Custom
`itemBuilder`s can read `LdConversationEntrance.isNewOf(context)` to animate
their own rows on the same signal.

### Conversation compaction

`showLdCompaction` presents the hydraulic-press compaction animation over a
stream of conversation snapshots. Each emitted list carries an
`LdCompactionSummaryItem` whose `content` grows as the summary streams and
whose `complete` flag tells the modal when to finish and close itself. Pass the
items being compacted via `items` (or include them alongside the summary item
in the stream's first emission). `LdConversation` renders
`LdCompactionSummaryItem` rows automatically, showing progress while incomplete
and the compacted-history hint once complete.

```dart
await showLdCompaction(context, summaryStream, items: oldItems);
```

Wrap the tree with `LdThemeProvider` (and typically `LdScaffold` /
`LdAppBar`) so components pick up Liquid theme tokens.

Agent runtime, networking, and tool execution are **not** included — this
package is the UI layer. Wire your host to produce `LdConversationItem`s and
handle compose / approval callbacks.

## License

Apache-2.0. See [LICENSE](LICENSE).
