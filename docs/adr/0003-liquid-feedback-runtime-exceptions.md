# 0003 — Liquid Feedback runtime exceptions

- Status: Accepted
- Date: 2026-12-28
- Context: issues [#139](https://github.com/emdgroup-liquid/liquid-flutter/issues/139) and [#265](https://github.com/emdgroup-liquid/liquid-flutter/issues/265)

## Context

The unified feedback design makes `liquid_feedback` an opt-in package that
adds synthesized sounds and higher-fidelity haptics on top of core
`liquid_flutter` feedback. It owns all audio/native dependencies and assets.

Three parts of that runtime intentionally do not fit the standard Liquid
architecture rules from `.cursor/rules/architecture.mdc`:

- Stateful services must live in the widget tree via Provider/ChangeNotifier.
- Services must never store references to other services.
- Only strictly stateless helpers may be global singletons.

## Decision

Record three narrow, deliberate exceptions for the `liquid_feedback` runtime.
No other service may take these exceptions.

1. **Plain host-owned `LdFeedbackController`.**
   The controller is a plain class, not a `ChangeNotifier` mounted via Provider
   (#265). Its `soundsEnabled`, `hapticsEnabled`, `volume`, and `burstSpacing`
   fields are read live by the backend so toggles and volume changes take effect
   immediately without widget rebuilds. Its imperative lifecycle—eager asset
   preload, loaded sources, burst timers, and idempotent `dispose()`—belongs to
   the host state that creates and disposes it, and its async audio callbacks
   have no `BuildContext` to resolve tree services from. The controller owns its
   private sound-engine seam and asset loader (supplied by the host or tests at
   construction); it does not resolve or cache other widget-tree services.

2. **Process-wide lazy `SoLoudEngine.instance`.**
   `flutter_soloud`'s native engine is process-wide, and calling `SoLoud.init()`
   again while initialized stops voices and unloads sources (#265). The
   singleton guards one-time initialization across every controller and stays
   initialized after a controller is disposed. Its only mutable field is the
   in-flight initialization future; it holds no application state.

3. **Provider-boundary immutable `_CompositeFeedbackBackend`.**
   `LdFeedbackProvider` installs a composite `LdFeedbackBackend` through
   `Provider<LdFeedbackBackend>.value` so its subtree uses sound + haptic cues.
   Because the `LdFeedbackBackend` contract (`play(event, config)` /
   `playHaptic(type, config)`) has no `BuildContext`, the composite is composed
   at the Provider boundary from the host-supplied controller, mapper, and the
   ancestor or override haptic backend resolved during `build`. It is an
   immutable DI adapter (rebuilt when the provider rebuilds), not a
   service-locator cache, and it delegates haptics to the resolved backend at
   call time.

All other state and services follow the standard rules. In particular,
notification haptic dispatch is owned by `LdNotificationsController` through
context-free callbacks registered by active feedback scopes:
`LdThemeProvider`, `LdFeedbackProvider`, and `LdNotificationPortal` each
register a dispatcher from widget lifecycle callbacks—never during build—and
detach it on dispose or controller change, with the most recently registered
scope winning. Theme and feedback-provider dispatchers use their live backend
and the current `LdTheme.feedbackConfig` composed with the add-time foreground
flag (preserving the direct `HapticsType` primitive and bypassing sound
mappers); the portal dispatcher resolves the active backend, theme
configuration, and any `liquid_feedback` composite from its live
`BuildContext` at invocation time. `addNotification` invokes the most recently
registered dispatcher synchronously when one exists. When no dispatcher is
registered at add time, the haptic and add-time foreground flag are queued
until a single post-frame flush: the flush dispatches through a dispatcher
attached in that frame, or falls back to the default core direct primitive only
when no active feedback plumbing exists. The pre-mount queue is cleared on
flush and dispose, and no dispatched-history tracking or other notification
dispatch state is retained; backgrounded notifications carry disabled config
and are never replayed on resume. The controller never accepts a
`BuildContext` and stores no service instance. No top-level mutable state is
involved.

## Consequences

- Changing feedback toggles never rebuilds the widget tree, and audio ownership
  stays explicit in host state.
- One-time `SoLoud.init()` is safe across multiple controllers and is never
  retriggered by later controllers.
- `LdFeedbackBackend` keeps its context-free contract without forcing callers
  to pass a `BuildContext` into every feedback call.
- A fresh reviewer must treat these three documented exceptions as accepted;
  any other mutable global or stored service reference remains a violation.
