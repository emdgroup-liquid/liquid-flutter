# liquid_flutter_log

Flutter integration for [Liquid Log](https://github.com/emdgroup-liquid/liquid-flutter).
Install a `LiquidLogScope` once at the app root to capture semantic Liquid
interactions as structured log entries, and use the re-exported
[`liquid_log`](https://pub.dev/packages/liquid_log) core for custom logging.

## Installation

```bash
flutter pub add liquid_flutter_log
```

## Quick start

```dart
import 'package:liquid_flutter_log/liquid_flutter_log.dart';

void main() {
  runApp(
    // Install the scope above your MaterialApp/Navigator.
    LiquidLogScope(
      child: MyApp(),
    ),
  );
}
```

Keyed Liquid buttons and app-bar actions then emit Interaction Events
automatically. Read them from a `LiquidLogController`:

```dart
final controller = LiquidLogScope.of(context);
for (final entry in controller.entries) {
  print(entry.message);
}
```

Custom widgets can obtain a logger through the scope, or use
`LiquidLogStateMixin` for level and interaction helpers:

```dart
class CheckoutState extends State<Checkout> with LiquidLogStateMixin {
  void pay() {
    logInfo('Checkout started', category: 'checkout');
  }
}
```

The package re-exports the complete `liquid_log` API for convenience.

## Optional file persistence

Persistence is opt-in and never enabled by `LiquidLogScope`. Create a
`LiquidLogFileStore` and pass it as a sink when durable logs are needed:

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
`<directory>/liquid_log.jsonl`. Rotation and retention keep the store bounded
by bytes, entries, and age. Writes are queued; call `controller.flush()` or
`controller.dispose()` before the process exits to make queued entries
durable. A failing store never breaks application interactions.

On platforms without native file APIs (the web) `LiquidLogFileStore` is a no-op
sink and `LiquidLogFileStore.isSupported` is `false`. The in-memory history and
export paths keep working.

