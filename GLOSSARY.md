# Glossary

Domain vocabulary for the Liquid Flutter repository. Keep terms here stable:
they appear in public APIs, tests, and user-facing documentation.

## Liquid Log

The first-party logging and diagnostics family introduced by
[issue #188](https://github.com/emdgroup-liquid/liquid-flutter/issues/188). It
consists of the pure-Dart `liquid_log` core and the Flutter `liquid_flutter_log`
integration. Decision records:
[package boundaries](docs/adr/0001-liquid-log-package-boundaries.md),
[Component Identity](docs/adr/0002-liquid-log-component-identity.md).

## Log Entry

An immutable `LiquidLogEntry`: timestamp, level, source, message, optional
category, action, component type, Component Identity, route, value, attributes,
error, and stack trace. Entries serialize to JSON with `schemaVersion: 1`.
“Log Entry” is the general record; “Interaction Event” is the semantic input
that produces one.

## Interaction Event

A semantic description of something a user or component did, represented in
`liquid_flutter` by `LdInteractionEvent` and in `liquid_log` by
`LiquidLogInteraction`. It carries an action (`pressed`, `changed`, `selected`,
`pushed`, `started`, `failed`, …), an optional component type and identity, an
optional route and value, structured attributes, and an optional error.

## Semantic instrumentation

Automatic logging attached to a component's meaning-bearing callback (button
press, select change, submit result) rather than to raw gestures, scrolls, or
tap coordinates. One user action produces at most one event.

## Component Identity

The stable string that answers “which component produced this event?”. Resolved
in order: explicit `eventKey` → public `ValueKey<String>` → nearest
`LdEventIdentityScope` → skip. Tree paths, labels, item keys, and private keys
are never identities. See
[ADR 0002](docs/adr/0002-liquid-log-component-identity.md).

## Event Key

The optional `eventKey` constructor argument that gives a component an explicit
Component Identity independent of its widget key and position.

## Identity Scope

`LdEventIdentityScope`, an inherited widget that supplies a Component Identity
to instrumented descendants that have no `eventKey` or string value key.

## Event Scope

`LdEventScope`, the lightweight inherited emitter in `liquid_flutter` that
receives Interaction Events from instrumented components. Components no-op when
no scope is installed. `LiquidLogScope` installs exactly one event scope over a
controller; nested scopes are isolated and the nearest one wins.

## Liquid Log Controller

`LiquidLogController`, the Flutter-facing owner of a `LiquidLog`. It exposes the
log, entries, stream, config, loggers, interaction recording, error-handler
installation, flush, clear, and dispose.

## Liquid Log Scope

`LiquidLogScope`, the single app-root installation point. It adapts a
controller to the event scope, provides the controller to descendants, and can
install uncaught error handlers. It adds inherited widgets only: no visual
change, no automatic file store, and no automatic overlay.

## Redaction

Replacing sensitive values before an entry is stored or reaches a sink.
`LiquidLogRedactor` transforms strings; the sentinel is
`LiquidLogEntry.redactedValue` (`[REDACTED]`). Redaction may come from the log
redactor, `LdRedactionScope`, per-component controls, or automatic credential
input detection. Already-redacted values are not redacted again.

## Value capture

Whether a component's value is recorded at all. `LdLogConfig.captureValues`,
per-component `captureValue`, and the redaction scope can disable or suppress
values. Values are converted with `toString()`; raw objects are never retained.

## Text input capture policy

`LdTextInputCapture`: `committed` (default), `onChange`, or `off`. Committed
means submit or blur, and only when the text changed since the last committed
event. Obscured and password-like inputs are treated as sensitive automatically.

## Source

The named subsystem attached to a Log Entry, such as an application-defined
logger source or the automatic sources `liquid` (interaction events),
`liquid.navigation` (router transitions), and `liquid.errors` (captured
uncaught errors). Used by the console source filter.

## Category

A coarse classification of an entry: `interaction`, `navigation`, `error`, or
an application-defined value. Distinct from the more specific action and
component type fields.

## Level

Severity of a Log Entry: `trace`, `debug`, `info`, `warning`, `error`, `fatal`,
ordered by severity. `minLevel` drops lower entries before memory, streams, or
sinks see them.

## Sink

A `LiquidLogSink` destination for accepted entries. Every entry fans out to
every sink; a failing sink is isolated and never breaks other sinks or the
application. Built-ins include the developer console sink and the file store.

## File store

`LiquidLogFileStore`, an opt-in bounded JSON Lines sink (`<baseName>.jsonl`
plus rotations) with byte, entry, and age retention. Native platforms only; on
the web it is a no-op sink while memory and export keep working.

## Export

Serializing the currently filtered Log Entries as JSON or plain text and
delivering them through a `LiquidLogExporter` (share sheet on native platforms,
download on the web). Export is user-triggered from the console.

## Log Console

`LiquidLogConsole`, the embeddable Liquid diagnostics surface, plus
`showLiquidLogConsole`, its modal helper. It provides level, text, source,
route, and component filters, structured details, live updates, localized empty
states, clear confirmation, and filtered export.

## Navigator Observer

`LiquidLogNavigatorObserver`, a Navigator/GoRouter observer that records route
pushes, pops, replacements, and removals with route and previous-route context.
Route arguments are excluded unless explicitly enabled. Router transitions are
separate from, and correlatable with, semantic Liquid navigation events.

## Error capture

Chaining `FlutterError.onError` and `PlatformDispatcher.onError` so uncaught
Flutter and Dart errors become Log Entries without replacing or swallowing
existing handlers. Handlers are restored on dispose only when the installed
wrapper is still current.

## AI Conversation

**Piece**: One `LdConversationItem` in a conversation transcript: a user
message, agent reply, tool call, reasoning, system prompt, error, approval, or
inline surface. Pieces are owned and ordered oldest → newest by the host.
_Avoid_: Item, message, row (when referring to a transcript entry).

**Turn**: One host-owned agent run in a conversation. A turn starts with
`LdConversationController.beginTurn()` and finishes when the host calls
`finishTurn()`; the UI layer does not infer turn boundaries.
_Avoid_: Round, response (for the whole agent run).

**Approval**: A conversation **Piece** requesting permission to run a tool.
Pending approvals stay visible and actionable outside activity groups. An
approval is *added* when a pending approval piece is appended to the
transcript.
_Avoid_: Confirmation, permission prompt.

**Activity group**: A collapsible cluster of consecutive agent activity
**Pieces** — tool calls, reasoning, and completed approvals — shown as one
transcript row. Pending approvals and **Pinned tool-call rows** stay outside
activity groups. By default, tool calls participate in the normal activity
group.
_Avoid_: Tool group, tool cluster.

**Pinned tool-call row**: A tool-call **Piece** rendered as its own row
outside **Activity groups** instead of collapsing with surrounding activity.
_Avoid_: Standalone tool call, singleton tool call.

**Tool-call override**: A custom row that replaces the default tool-call card.
It declares whether its tool call stays a **Pinned tool-call row** or
participates in the normal **Activity group**.
_Avoid_: Custom tool row.

## Feedback

**Feedback cues**: Generic semantic events emitted by Liquid components through
`LdFeedback.emit`: `tap`, `thump`, `cancel`, `success`, `error`, and
`attention`, plus UI-specific haptic events such as `buttonTap`, `selection`,
and slider drag events. Cues carry no audio or domain vocabulary; backends map
them to output. AI conversation transitions map to generic cues: task
added/completed → `tap`, pending approval appended and turn finished → `thump`,
compose stop → `cancel`; send and send-now stay silent.
_Avoid_: Conversation sounds (for the core vocabulary), tap sound (for the
event).

**Feedback provider**: `LdFeedbackProvider` from the opt-in `liquid_feedback`
package, paired with a host-owned `LdFeedbackController`. It installs a
composite `LdFeedbackBackend` for its subtree that maps generic cues through
`LdFeedbackMapper` to sound and haptic cues and delegates UI haptic events to
the ancestor core backend. `soundsEnabled`, `hapticsEnabled`, and `volume` are
read live; output is foreground-only. Core's default is the
`HapticFeedbackBackend` installed by `LdThemeProvider`.
_Avoid_: Feedback scope, sound manager.

## Typeahead

**Typeahead**: A text input that suggests completions while the user types. A
Typeahead may complete **Free text**, structured **Tokens**, or inline
mentions and commands opened by a **Trigger**.
_Avoid_: Type head, type-ahead, autocomplete field.

**Trigger**: A character or **Qualifier** context in a **Query** that opens a
**Suggestion Menu** at the caret, such as `@` for a mention or `key:` for a
**Qualifier**.
_Avoid_: Shortcut, command key, activation character.

**Query**: The full text of a Typeahead, including **Free text** and
**Tokens**. Its plain text is the canonical, shareable form.
_Avoid_: Search string, filter string.

**Token**: One whitespace-separated unit of a **Query** — either **Free text**
or a **Qualifier** with an optional **Value**. Tokens are combined with an
implicit AND; negated Tokens are prefixed with `-`.
_Avoid_: Segment, chip, keyword.

**Qualifier**: A named filter key in a **Query** (such as `is`, `state`, or
`label`) that the Typeahead knows how to complete and present.
_Avoid_: Filter key, field, facet, attribute.

**Value**: The part of a **Token** after a **Qualifier** (such as `open` in
`state:open`). Values are opaque to the Query and may be quoted when they
contain spaces.
_Avoid_: Option, operand.

**Free text**: A **Token** without a recognized **Qualifier**; it stays plain
text for the host to interpret. Unknown `key:value` text is Free text.
_Avoid_: Search term, plain term.

**Suggestion**: One completable item in a **Suggestion Menu** — for example a
**Qualifier**, a **Value**, a mention, or a command. A Suggestion may present
rich content such as an icon, title, and subtitle.
_Avoid_: Option, result, item.

**Suggestion Group**: A titled cluster of **Suggestions** in a **Suggestion
Menu**, optionally with a hint header.
_Avoid_: Section, category.

**Suggestion Menu**: The list of **Suggestion Groups** relevant to the
cursor's current **Token** or **Trigger** context, presented anchored to the
field, to the caret, or above the keyboard.
_Avoid_: Dropdown, popup, autocomplete list.
