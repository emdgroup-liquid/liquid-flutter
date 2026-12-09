# liquid_flutter_log

Flutter integration for [Liquid Log](https://github.com/emdgroup-liquid/liquid-flutter).
Install a `LiquidLogScope` once at the app root to capture semantic Liquid
interactions as structured Log Entries, add a router observer for complete route
coverage, capture uncaught errors, and inspect everything in the Liquid Log
Console.

The package re-exports the complete
[`liquid_log`](https://pub.dev/packages/liquid_log) core, so a Flutter
application needs only this logging dependency and import. The core is also
usable without Flutter—see the [`liquid_log` README](../liquid_log/README.md).

## Installation

```bash
flutter pub add liquid_flutter_log
```

## Flutter activation

Create one controller at the app root, install one scope above the app
`Navigator`, and share the same controller with the router observer. Installing
the scope changes the tree only by inherited widgets: there is no visual change,
no automatic file store, and no automatic overlay.

```dart
import 'dart:async';

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';

void main() {
  final logController = LiquidLogController();

  runApp(
    LiquidLogScope(
      controller: logController,
      captureErrors: true,
      child: MyApp(logController: logController),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.logController});

  final LiquidLogController logController;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final _router = GoRouter(
    // Router observers are built before the widget scope exists, so pass the
    // controller (or a logger created from its log) explicitly.
    observers: [
      LiquidLogNavigatorObserver(controller: widget.logController),
    ],
    routes: [/* ... */],
  );

  @override
  void dispose() {
    unawaited(widget.logController.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      localizationsDelegates: liquidLocalizationsDelegates,
      routerConfig: _router,
    );
  }
}
```

When the scope owns the controller, omit `controller`:

```dart
LiquidLogScope(
  capacity: 1000,
  minLevel: LiquidLogLevel.debug,
  captureErrors: true,
  child: MyApp(),
);
```

Resolve the controller anywhere below the scope:

```dart
final controller = LiquidLogScope.of(context);       // throws when absent
final optional = LiquidLogScope.maybeOf(context);    // null when absent
```

Nested scopes are allowed and isolated. Components below a scope do nothing when
no scope is installed, so adopting Liquid logging never imposes overhead on
applications that do not enable it.

## Automatic component logging

Keyed Liquid components emit Interaction Events through the scope with no
per-component logging code:

| Component | Action | Level |
| --- | --- | --- |
| `LdButton` | `pressed` | info |
| `LdAppBarAction` | `pressed` | info |
| `LdSelect` | `changed` | info |
| `LdChoose` | `changed` | info |
| `LdInput` | `committed` (default) or `changed` | debug / trace |
| `LdCheckbox`, `LdRadio`, `LdSwitch`, `LdToggle` | `changed` | info |
| `LdNavigationTab`, `LdNavigationRail` | `selected` | info |
| `LdModalRoute` | `opened` / `closed` | info |
| Master-detail (`LdMonkey*`) | `selected` / `opened` / `closed` | info |
| `LdSubmit` | `started` / `succeeded` / `failed` / `cancelled` | debug / info / error |
| Keyed `LdListItem` | `pressed` | info |
| Context-menu item | `selected` | info |
| Navigator / GoRouter | `pushed` / `popped` / `replaced` / `removed` | debug |
| Uncaught errors | `uncaught` | error |

Events are semantic, not gesture-based: pointer and keyboard activation produce
the same event, and disabled components emit nothing. Generated messages are
stable English, for example `Select "sort" changed "ascending"`; structured
fields carry the meaning.

## Component Identity

A component is logged only when it has a stable **Component Identity**. Identity
is resolved in this order:

1. The explicit `eventKey` constructor argument.
2. A public `ValueKey<String>` on the widget.
3. The nearest `LdEventIdentityScope`.
4. Otherwise the event is skipped.

```dart
LdButton(
  eventKey: 'save',
  onPressed: save,
  child: const Text('Save'), // logs: Button "save" pressed
);

LdEventIdentityScope(
  id: 'checkout-form',
  child: LdButton(onPressed: submit, child: const Text('Submit')),
);
```

Tree paths, labels, item keys, and private implementation keys are never used as
identity. Empty strings count as absent. App-bar actions keep the same identity
in the bar and in the overflow menu.

## Custom logging

Use a named logger for ordinary logs:

```dart
final logger = LiquidLogScope.of(context).logger('checkout');
logger.info('Checkout started', category: 'checkout', attributes: {'items': 3});
```

`LiquidLogStateMixin` adds level helpers to a Flutter `State`:

```dart
class CheckoutState extends State<Checkout> with LiquidLogStateMixin {
  void pay() {
    logInfo('Checkout started', category: 'checkout');
  }

  void failed(Object error, StackTrace stackTrace) {
    logError('Payment failed', error: error, stackTrace: stackTrace);
  }
}
```

`logSource` defaults to the runtime type name. The mixin exposes `logger`,
`logTrace`, `logDebug`, `logInfo`, `logWarning`, `logError`, `logFatal`, and
`logInteraction`.

Custom components can record the same schema as Liquid components:

```dart
LiquidLogScope.of(context).recordInteraction(
  LdInteractionEvent(
    action: 'pressed',
    componentType: 'custom',
    componentId: 'export',
    category: 'interaction',
  ),
);
```

Events without a Component Identity are skipped. The structured message is
generated by the core `LiquidLogInteraction` helper.

## Redaction and value capture

Redaction happens before entries are stored or reach any sink:

```dart
LiquidLogScope(
  redactor: const MyMaskingRedactor(),
  config: const LdLogConfig(captureValues: true),
  child: MyApp(),
);
```

- The log-level `LiquidLogRedactor` rewrites `value` and string attributes.
- `LdLogConfig.captureValues: false` stops value capture globally.
- A per-component `captureValue: false` suppresses values for that component.
- `LdRedactionScope(child: ...)` redacts values for an entire subtree.
- Obscured (`obscureText: true`) and password-like autofill inputs are treated
  as sensitive automatically.
- The sentinel is `LiquidLogEntry.redactedValue` (`[REDACTED]`) and is never
  redacted twice.

Put state and identity scopes above the app `Navigator` when they must also
apply to overlay routes such as app-bar overflow menus.

## Text input policy

Text inputs log committed values by default—on submit or blur, and only when the
text changed since the last committed event:

```dart
LdTextInputCapture.committed // default
LdTextInputCapture.onChange  // every change (trace level)
LdTextInputCapture.off       // never
```

Set the policy globally through `LdLogConfig.textInputCapture` or per input via
`LdInput(textInputCapture: ...)`. Raw form payloads and route arguments are never
captured.

## Error capture

With `captureErrors: true` (the default), the scope chains
`FlutterError.onError` and `PlatformDispatcher.onError`:

- uncaught errors become Log Entries with source `liquid.errors`, category
  `error`, level `error`, and the error and stack trace;
- previously installed handlers keep running and keep their return values;
- handlers are restored on dispose only when the installed wrapper is still
  current, so a handler installed later by the application is never clobbered.

## Log Console

The console is a Liquid surface you can embed in a debug or support screen:

```dart
SizedBox(
  height: 480,
  child: const LiquidLogConsole(),
);
```

Or open it modally:

```dart
LdButton(
  onPressed: () => showLiquidLogConsole(context),
  child: const Text('Open logs'),
);
```

The console provides:

- level, text, source, route, and component filters;
- structured details for action, identity, route, value, attributes, error, and
  stack trace;
- live updates that do not force scrolling;
- localized empty and filtered-empty states;
- confirmation before clearing;
- export of the currently filtered entries;
- localization through `LiquidLocalizations`—no separate delegate is needed.

## Export

The console exports currently visible entries as JSON or plain text. Native
platforms share a file through the platform share sheet; the web downloads one.
Provide a custom `LiquidLogExporter` to route exports elsewhere or to fake
delivery in tests:

```dart
LiquidLogConsole(
  exporter: MyExporter(),
);
```

`LiquidLogExportSerializer` can also produce JSON or text directly from entries.

## Persistence

Persistence is opt-in and never enabled by `LiquidLogScope`. Add a
`LiquidLogFileStore` as a sink when durable logs are needed:

```dart
final store = await LiquidLogFileStore.open(
  directory: Directory('logs'),
  maxBytes: 2 * 1024 * 1024,
  maxEntries: 5000,
  maxAge: const Duration(days: 7),
);

runApp(
  LiquidLogScope(
    sinks: [store],
    child: MyApp(),
  ),
);
```

Entries are appended as JSON Lines (`schemaVersion: 1`) to
`<directory>/liquid_log.jsonl`, with numeric rotations. Retention keeps the store
bounded by bytes, entries, and age. Writes are queued; call
`controller.flush()` or `controller.dispose()` before the process exits to make
queued entries durable. A failing store never breaks application interactions.

On platforms without native file APIs (the web), `LiquidLogFileStore` is a no-op
sink and `LiquidLogFileStore.isSupported` is `false`. The in-memory history and
export paths keep working.

## See also

- [`liquid_log`](../liquid_log/README.md) — the pure-Dart core, for non-Flutter
  Dart programs.
- [Migration plan](../../docs/plans/liquid-log-migration.md) — staged delivery
  and package map.
- [Package boundaries](../../docs/adr/0001-liquid-log-package-boundaries.md) and
  [Component Identity](../../docs/adr/0002-liquid-log-component-identity.md)
  decision records.
- [Glossary](../../GLOSSARY.md) — domain vocabulary.

## License

Apache-2.0. See [LICENSE](LICENSE).
