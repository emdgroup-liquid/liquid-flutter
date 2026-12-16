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
