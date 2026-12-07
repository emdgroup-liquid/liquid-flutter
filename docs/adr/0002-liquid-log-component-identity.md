# 0002 — Liquid Log Component Identity

- Status: Accepted
- Date: 2026-12-07
- Context: issue [#188](https://github.com/emdgroup-liquid/liquid-flutter/issues/188)

## Context

Automatic interaction logging must answer “which component was used?” without
capturing gesture streams, widget tree paths, labels, or internal keys. Those
identities change on refactors, differ between layouts, and make logs unstable.

## Decision

Every instrumented component resolves a **Component Identity** with this
precedence:

1. An explicit `eventKey` constructor argument.
2. A public `ValueKey<String>` on the widget.
3. The nearest `LdEventIdentityScope`.
4. Otherwise the event is **skipped**.

Empty strings count as absent. Tree paths, visible labels, item keys, and
private implementation keys are never identities. Navigation and routing use the
route name (or a documented fallback such as `<unnamed>`); modal identity uses
`eventKey`, then the route name, then the nearest identity scope.

An explicit identity may also be a safe event **value** when the semantics call
for it (for example a context-menu item's `eventKey`), but arbitrary payloads
are never captured.

## Instrumentation rules

- Emit from semantic callbacks, not from `LdTouchableSurface` or raw pointer
  hooks, so pointer and keyboard activation produce the same event once.
- Disabled components emit nothing.
- App-bar actions keep the same identity in the bar and in the overflow menu;
  the overflow `LdListItem` opts out of list-item logging to avoid duplicates.
- Generated messages are stable English (`<Type> "<id>" <action> "<value>"`).
  Structured fields carry the meaning; console chrome is localized, messages
  are not.
- Values are converted with `toString()`; raw objects are not retained.
- Per-component `logEvents` and `captureValue` controls, the global
  `LdLogConfig`, `LdRedactionScope`, and automatic credential-input redaction
  can suppress or redact events before any sink sees them.

## Consequences

- Component identity is stable across layouts, refactors, and input modalities.
- Unkeyed components are intentionally invisible until the application assigns
  an identity; this keeps logs free of unstable noise.
- Instrumentation can be added incrementally per component without changing the
  identity contract.
- Applications control the identity surface through `eventKey`, string value
  keys, and identity scopes rather than through logging-specific wrappers.
