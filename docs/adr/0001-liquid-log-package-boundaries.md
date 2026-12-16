# 0001 — Liquid Log package boundaries

- Status: Accepted
- Date: 2026-12-07
- Context: issue [#188](https://github.com/emdgroup-liquid/liquid-flutter/issues/188)

## Context

Liquid applications need structured logging, automatic Liquid diagnostics, and
an in-app console. Non-Flutter Dart programs must be able to reuse the logging
core. Existing legacy logging packages live outside the Liquid family, use
legacy names, and mix core logging with Flutter UI concerns.

## Decision

Split the logging story into two new packages with a one-way dependency graph:

1. `liquid_log` is a pure-Dart package with no Flutter dependency. It owns the
   logging model: levels, entries, named loggers, bounded memory, streams, sinks,
   JSON serialization, redaction, interaction messages, and a plain-Dart mixin.
2. `liquid_flutter_log` is the Flutter integration and UI layer. It owns the
   controller, app-root scope, State mixin, navigator observer, error capture,
   file persistence, export, and the Log Console. It depends on `liquid_log` and
   `liquid_flutter` and re-exports `liquid_log`, so Flutter applications need a
   single logging import.

`packages/liquid_flutter` gains only the dependency on `liquid_log` and the
lightweight emission primitives used by instrumented components
(`LdEventScope`, `LdInteractionEvent`, `LdLog`, identity/redaction scopes). It
must not depend on `liquid_flutter_log` and must not re-export the UI layer.

Logging is instance-based. There is no global singleton or mutable event
transport; the scope adapts a controller through inherited widgets so tests and
embedded application instances stay isolated.

Legacy `BetterLog*` repositories, package identities, and published artifacts
remain untouched. No compatibility aliases are provided.

## Consequences

- Non-Flutter Dart programs depend on `liquid_log` alone.
- Flutter applications depend on `liquid_flutter_log`; the core comes through its
  re-export.
- `liquid_flutter` stays usable without the logging UI and without imposing
  logging on applications that do not install a scope.
- The Flutter layer can evolve (console, export, persistence) without expanding
  the pure-Dart core's dependency surface.
- Two packages must be versioned, documented, tested, and published together;
  `liquid_flutter_log` cannot be published before `liquid_log` is available.
