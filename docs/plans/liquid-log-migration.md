# Liquid Log migration and delivery plan

Status: delivered on `integration/issue-188-liquid-log`. This document records the
staged plan used to build Liquid Log and the package map the implementation
settled on. The public API is the source of truth; package READMEs document
day-to-day usage.

Parent spec: [issue #188](https://github.com/emdgroup-liquid/liquid-flutter/issues/188)

## Package map

| Package | Layer | Depends on | Responsibility |
| --- | --- | --- | --- |
| `packages/liquid_log` | Pure Dart, no Flutter | `meta` | `LiquidLog`, `LiquidLogger`, `LiquidLogEntry`, levels, sinks, JSON, redaction, interaction messages, plain-Dart mixin, console sink |
| `packages/liquid_flutter_log` | Flutter | `flutter`, `liquid_flutter`, `liquid_log` | `LiquidLogController`, `LiquidLogScope`, `LiquidLogStateMixin`, `LiquidLogNavigatorObserver`, error capture, file persistence, export, Log Console; re-exports `liquid_log` |
| `packages/liquid_flutter` | Flutter UI library | `liquid_log` | Emission primitives (`LdEventScope`, `LdInteractionEvent`, `LdLog`, identity/redaction scopes) and automatic component instrumentation. Does **not** depend on `liquid_flutter_log` and does not re-export the logging UI |

Dependency direction is one-way: `liquid_flutter` → `liquid_log` and
`liquid_flutter_log` → (`liquid_flutter`, `liquid_log`). Applications depend on
`liquid_flutter_log`, which re-exports the core, so they need one logging import.

The decision record is [ADR 0001](../adr/0001-liquid-log-package-boundaries.md).
Component identity is recorded in
[ADR 0002](../adr/0002-liquid-log-component-identity.md). Domain vocabulary lives
in [GLOSSARY.md](../../GLOSSARY.md).

## Staged delivery

### 1. Scaffold and contracts

- Create both packages at `0.1.0`, Apache-2.0, no legacy names or shims.
- Establish the shared public contract (entry schema, sinks, redaction,
  controller, scope, observer, console keys).
- Add workspace membership; leave `liquid_flutter` free of UI-layer coupling.

### 2. Pure-Dart core (#189)

- `LiquidLog`, `LiquidLogger`, six levels, bounded memory, broadcast stream,
  sink fan-out with failure isolation, JSON round-tripping, redaction,
  `LiquidLogInteraction` message formatting, `LiquidLogMixin`, and
  `LiquidLogConsoleSink`.
- No Flutter dependency, no `package:logger`, no singleton.

### 3. Emission primitives and activation (#190)

- `LdInteractionEvent`, `LdEventEmitter`, `LdEventScope`, `LdLogConfig`,
  `LdEventIdentityScope`, `LdRedactionScope`, and `LdLog` in `liquid_flutter`.
- `LiquidLogController`, `LiquidLogScope`, and `LiquidLogStateMixin` in
  `liquid_flutter_log`.
- A scope adapts the controller to `LdEventScope`; no global mutable transport.
  Components no-op when no scope is installed.

### 4. Component instrumentation

- #192 selects and chooses; #193 inputs and toggles; #194 tabs and navigation
  rails; #195 modals and master-detail navigation; #196 submit lifecycles;
  #197 keyed list items and context-menu selections.
- Semantic callbacks, not raw gestures. Identity always comes from an explicit
  event key, a public `ValueKey<String>`, or an identity scope; otherwise the
  event is skipped. Disabled components emit nothing.

### 5. Activation depth (#198)

- Chain `FlutterError.onError` and `PlatformDispatcher.onError`, preserve prior
  handlers and return values, and restore them on dispose only when the wrapper
  is still installed.
- Captured errors use source `liquid.errors`, category `error`, level `error`.

### 6. Console and export (#191, #199, #200)

- Embeddable `LiquidLogConsole` and `showLiquidLogConsole` modal helper, using
  `LiquidLocalizations` and `LdModalRoute`.
- Level, text, source, route, and component filters; structured details; live
  updates; localized empty states; clear confirmation; filtered export.
- JSON and plain-text export through the `LiquidLogExporter` seam. Native
  platforms share a file; the web downloads one.

### 7. Persistence (#201)

- Opt-in `LiquidLogFileStore` JSONL sink with byte, entry, and age retention.
  Native only; the web fallback is a no-op sink while memory and export keep
  working.
- Writes are queued and failures are isolated from interactions.

### 8. Example and release validation (#202)

- The example app installs one scope/controller, adds a GoRouter navigator
  observer, and demonstrates automatic events, custom logs, errors, navigation,
  and the embedded/modal console on the `/log` demo route.
- Smoke test covers scope activation, a keyed interaction, and the modal console.
- Both packages are in the workspace and Melos `testable` category, have
  generated API snapshots, and pass `dart pub publish --dry-run` (subject only to
  the unpublished `liquid_log` dependency while it is not yet on pub.dev).

## Testing seams

- `liquid_log`: public `LiquidLog`/`LiquidLogger` APIs for filtering, eviction,
  streams, sinks, JSON, redaction, and mixins.
- `liquid_flutter`: real Liquid widgets pumped under a test `LdEventScope`
  emitter; assert emitted interaction events.
- `liquid_flutter_log`: `LiquidLogScope`/controller, navigator observer, error
  handlers, persistence, exporters, and the public console widget.
- Example app: a smoke test at the app-root activation seam (scope + keyed
  button + modal console).

## Out of scope

- Changing legacy `BetterLog*` repositories, package identities, or published
  artifacts.
- Raw pointer/gesture analytics, automatic arbitrary-widget instrumentation, a
  DevTools extension, or an automatic floating overlay.
- Durable web file persistence and migrating legacy on-disk data (none exists).
