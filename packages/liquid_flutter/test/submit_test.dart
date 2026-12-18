import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/l10n/generated/liquid_localizations_en.dart';

class CounterProvider extends StatefulWidget {
  final Widget Function(BuildContext context, int counter) builder;
  const CounterProvider({super.key, required this.builder});
  @override
  State<CounterProvider> createState() => _CounterProviderState();
}

class _CounterProviderState extends State<CounterProvider> {
  int counter = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LdButton(onPressed: () => setState(() => counter++), child: const Text("Increment")),
        widget.builder(context, counter),
      ],
    );
  }
}

/// Auto-trigger submits render nothing until [Durations.medium1] has elapsed
/// after mount (unless `mountChildImmediately` is set), so drive the clock
/// past that first.
Future<void> pumpPastMountDelay(WidgetTester tester) async {
  await tester.pump(Durations.medium1);
  await tester.pumpAndSettle();
}

void main() {
  ldDisableAnimations = true;

  test('LdSubmitController', () async {
    var completer = Completer<int>();

    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        action: (arg) async {
          return await completer.future;
        },
      ),
    );

    expect(controller.state.type, LdSubmitStateType.idle);

    // Trigger the action

    controller.trigger();

    expect(controller.state.type, LdSubmitStateType.loading);

    // Complete the action

    completer.complete(42);

    await Future.delayed(Duration.zero);

    expect(controller.state.type, LdSubmitStateType.result);

    expect(controller.state.result, 42);

    // Reset the controller

    controller.reset();
    completer = Completer<int>();

    expect(controller.state.type, LdSubmitStateType.idle);

    // Trigger the action again
    controller.trigger().onError((error, stackTrace) {});

    expect(controller.state.type, LdSubmitStateType.loading);

    // Complete the action with an error

    completer.completeError(Exception('Error'));

    await Future.delayed(Duration.zero);

    expect(controller.state.type, LdSubmitStateType.error);

    expect(controller.state.error, isA<LdException>());
  });

  test('LdSubmitController ignores stale success after cancel and retry', () async {
    Completer<int>? currentCompleter;
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        allowCancel: true,
        action: (arg) async {
          currentCompleter = Completer<int>();
          return currentCompleter!.future;
        },
      ),
    );

    final firstTrigger = controller.trigger();
    expect(controller.state.type, LdSubmitStateType.loading);
    final firstCompleter = currentCompleter!;

    await controller.cancel();
    expect(controller.state.type, LdSubmitStateType.idle);

    final secondTrigger = controller.trigger();
    expect(controller.state.type, LdSubmitStateType.loading);
    final secondCompleter = currentCompleter!;

    firstCompleter.complete(1);
    await firstTrigger;
    expect(controller.state.type, LdSubmitStateType.loading);
    expect(controller.state.result, isNull);

    secondCompleter.complete(2);
    await secondTrigger;
    expect(controller.state.type, LdSubmitStateType.result);
    expect(controller.state.result, 2);
  });

  test('LdSubmitController ignores stale error after cancel and retry', () async {
    Completer<int>? currentCompleter;
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        allowCancel: true,
        action: (arg) async {
          currentCompleter = Completer<int>();
          return currentCompleter!.future;
        },
      ),
    );

    final firstTrigger = controller.trigger();
    expect(controller.state.type, LdSubmitStateType.loading);
    final firstCompleter = currentCompleter!;

    await controller.cancel();
    expect(controller.state.type, LdSubmitStateType.idle);

    final secondTrigger = controller.trigger();
    expect(controller.state.type, LdSubmitStateType.loading);
    final secondCompleter = currentCompleter!;

    firstCompleter.completeError(Exception('stale'));
    await firstTrigger;
    expect(controller.state.type, LdSubmitStateType.loading);
    expect(controller.state.error, isNull);
    expect(controller.retryController.state.attempt, 0);

    secondCompleter.complete(42);
    await secondTrigger;
    expect(controller.state.type, LdSubmitStateType.result);
    expect(controller.state.result, 42);
  });

  test('LdSubmitController stays idle when cancelled attempt completes', () async {
    final completer = Completer<int>();
    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        allowCancel: true,
        action: (arg) async {
          return completer.future;
        },
      ),
    );

    final pending = controller.trigger();
    expect(controller.state.type, LdSubmitStateType.loading);

    await controller.cancel();
    expect(controller.state.type, LdSubmitStateType.idle);

    completer.complete(99);
    await pending;
    expect(controller.state.type, LdSubmitStateType.idle);
    expect(controller.state.result, isNull);
  });

  testWidgets("LdSubmit Inline", (WidgetTester tester) async {
    Completer<int> completer = Completer<int>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: LdSubmit<int, void>(
            config: LdSubmitConfig(action: (_) async {
              return await completer.future;
            }),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    expect(find.byType(LdSubmit<int, void>), findsOneWidget);

    expect(find.text("Submit"), findsOneWidget);

    // Trigger the action

    await tester.tap(find.text("Submit"));

    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    expect(find.text("Loading..."), findsOneWidget);

    // Complete the action
    completer.complete(12);

    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Submit"), findsOneWidget);
  });

  testWidgets("LdSubmit non-auto-trigger mounts immediately", (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: LdSubmit<int, void>(
            config: LdSubmitConfig(action: (_) async => 1),
          ),
        ),
      ),
    );

    // No mount delay for a plain submit button.
    expect(find.text("Submit"), findsOneWidget);
  });

  testWidgets("LdSubmit auto-trigger waits for mount delay", (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: LdSubmit<int, void>(
            config: LdSubmitConfig(
              autoTrigger: true,
              action: (_) async => 1,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(LdSubmit<int, void>), findsOneWidget);
    expect(find.text("Submit"), findsNothing);

    await pumpPastMountDelay(tester);

    expect(find.byType(LdSubmit<int, void>), findsOneWidget);
  });

  testWidgets("LdSubmit Dialog", (WidgetTester tester) async {
    Completer<int> completer = Completer<int>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: Scaffold(
            body: LdSubmit<int, void>(
              config: LdSubmitConfig(action: (arg) async {
                return await completer.future;
              }),
              child: const LdSubmitDialogBuilder<int, void>(),
            ),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    expect(find.byType(LdSubmit<int, void>), findsOneWidget);
    expect(find.byType(LdButton), findsOneWidget);
    expect(find.text("Submit"), findsOneWidget);

    // Trigger the action

    await tester.tap(find.text("Submit"));

    await tester.pump();

    expect(find.byType(LdLoader), findsOneWidget);

    expect(find.text("Loading..."), findsNWidgets(2));

    // Complete the action
    completer.complete(12);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();

    expect(find.byType(LdLoader), findsNothing);
    expect(find.text("Submit"), findsOneWidget);
  });

  testWidgets("LdSubmit with custom exception mapper", (WidgetTester tester) async {
    LdLocalizedException customMapper(context, e) {
      return LdLocalizedException(
        message: "Custom exception",
        type: LdHintType.error,
      );
    }

    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: Scaffold(
            body: LdExceptionLocalizer(
              onException: customMapper,
              child: LdSubmit<int, void>(
                config: LdSubmitConfig(action: (arg) async {
                  await completer.future;
                  throw TimeoutException('Timeout');
                }),
              ),
            ),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    // Verify initial state
    expect(find.byType(LdSubmit<int, void>), findsOneWidget);
    expect(find.text("Submit"), findsOneWidget);

    // Trigger action that will fail
    await tester.tap(find.text("Submit"));
    await tester.pump();

    // Verify loading state
    expect(find.text("Loading..."), findsOneWidget);

    completer.complete();

    await tester.pumpAndSettle();

    // Verify error state
    expect(find.text("Custom exception"), findsOneWidget);
    expect(
      find.byType(LdButton),
      findsNWidgets(2),
    ); // Retry + More Info buttons
  });

  testWidgets("LdSubmit with onException passed directly", (WidgetTester tester) async {
    LdLocalizedException customMapper(context, e) {
      return LdLocalizedException(
        message: "Custom exception",
        type: LdHintType.error,
      );
    }

    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: Scaffold(
            body: LdSubmit<int, void>(
              onException: customMapper,
              config: LdSubmitConfig(action: (arg) async {
                await completer.future;
                throw TimeoutException('Timeout');
              }),
            ),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    // Trigger action that will fail
    await tester.tap(find.text("Submit"));
    await tester.pump();

    completer.complete();

    await tester.pumpAndSettle();

    // Verify error state uses the locally-provided mapper, without needing
    // to mount a separate LdExceptionLocalizer ancestor widget.
    expect(find.text("Custom exception"), findsOneWidget);
  });

  testWidgets(
    "LdSubmit onException does not leak to sibling widgets",
    (WidgetTester tester) async {
      LdLocalizedException customMapper(context, e) {
        return LdLocalizedException(
          message: "Custom exception",
          type: LdHintType.error,
        );
      }

      final mappedCompleter = Completer<void>();
      final unmappedCompleter = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: LdThemeProvider(
            child: Scaffold(
              body: Column(
                children: [
                  LdSubmit<int, void>(
                    onException: customMapper,
                    config: LdSubmitConfig(
                      debugLabel: 'mapped',
                      action: (arg) async {
                        await mappedCompleter.future;
                        throw TimeoutException('Timeout');
                      },
                    ),
                  ),
                  // A sibling LdSubmit that is not configured with a custom
                  // mapper. It must fall back to the built-in default
                  // mapping and never see the sibling's `onException`.
                  LdSubmit<int, void>(
                    config: LdSubmitConfig(
                      debugLabel: 'unmapped',
                      action: (arg) async {
                        await unmappedCompleter.future;
                        throw TimeoutException('Timeout');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await pumpPastMountDelay(tester);

      // Trigger both actions.
      final submitButtons = find.text("Submit");
      expect(submitButtons, findsNWidgets(2));
      await tester.tap(submitButtons.first);
      await tester.tap(submitButtons.last);
      await tester.pump();

      mappedCompleter.complete();
      unmappedCompleter.complete();

      await tester.pumpAndSettle();

      // Only the LdSubmit that was given `onException` shows the custom
      // message; the sibling shows the default timeout error text.
      expect(find.text("Custom exception"), findsOneWidget);
      final localizations = LiquidLocalizationsEn();
      expect(find.text(localizations.timeoutError), findsOneWidget);
    },
  );

  testWidgets("LdSubmit with retry config", (WidgetTester tester) async {
    int calls = 0;

    var completer = Completer<void>();

    final controller = LdSubmitController<int, void>(
      config: LdSubmitConfig(
        action: (arg) async {
          calls++;

          await completer.future;

          throw Exception('Intentional error');
        },
        retryConfig: LdRetryConfig(
          enableAutomaticRetries: true,
          maxAttempts: 2,
          baseDelay: const Duration(milliseconds: 100),
          hideManualRetryButton: true,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: Scaffold(
            body: LdSubmit<int, void>(
              controller: controller,
            ),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    // Verify initial state
    expect(find.byType(LdSubmit<int, void>), findsOneWidget);
    expect(find.text("Submit"), findsOneWidget);

    // Trigger action that will fail
    await tester.tap(find.text("Submit"));

    expect(calls, 1);

    await tester.pump();

    // Verify loading state
    expect(find.text("Loading..."), findsOneWidget);

    completer.complete();

    await tester.pump();

    // Complete with error

    await tester.pump();

    final retryButton = find.byKey(const Key('retry-button'));

    // Because we pass [disableRetryButton] to true, the retry button
    // should not be shown
    expect(retryButton, findsNothing);
    expect(find.byType(LdExceptionRetryIndicator), findsOneWidget);

    completer = Completer<void>();

    await tester.pump(controller.retryController.state.totalRetryDelay);
    await tester.pump(const Duration(milliseconds: 100));

    expect(calls, 2);

    // Verify automatic retry is triggered
    expect(find.text("Loading..."), findsOneWidget);

    completer.complete();

    await tester.pumpAndSettle();

    // Verify retry button is disabled again
    expect(retryButton, findsNothing);

    // There should now be no retry indicator, because we exceeded the max attempts
    expect(find.byType(LdExceptionRetryIndicator), findsNothing);
  });

  testWidgets("LdSubmit with arg", (WidgetTester tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: LdThemedAppBuilder(
          appBuilder: (context, theme) => MaterialApp(
            theme: theme,
            localizationsDelegates: const [LiquidLocalizations.delegate],
            home: CounterProvider(builder: (context, counter) {
              return LdSubmit<int, int>(
                arg: counter,
                config: LdSubmitConfig(action: (arg) async {
                  return arg! + 2;
                }),
                child: LdSubmitInlineBuilder<int, int>(
                  resultBuilder: (context, result, controller) {
                    return Text("The result is $result");
                  },
                ),
              );
            }),
          ),
        ),
      ),
    );
    await pumpPastMountDelay(tester);
    await tester.tap(find.text("Submit"));

    await tester.pumpAndSettle();

    expect(find.text("The result is 2"), findsOneWidget);

    await tester.tap(find.text("Increment"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Submit"));

    await tester.pumpAndSettle();

    expect(find.text("The result is 3"), findsOneWidget);
  });

  testWidgets("LdSubmit with arg and auto submit re-submits when arg changes", (WidgetTester tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: LdThemedAppBuilder(
          appBuilder: (context, theme) => MaterialApp(
            theme: theme,
            localizationsDelegates: const [LiquidLocalizations.delegate],
            home: CounterProvider(builder: (context, counter) {
              return LdSubmit<int, int>(
                arg: counter,
                config: LdSubmitConfig(
                    autoTrigger: true,
                    action: (arg) async {
                      return arg! + 2;
                    }),
                child: LdSubmitInlineBuilder<int, int>(
                  resultBuilder: (context, result, controller) {
                    return Text("The result is $result");
                  },
                ),
              );
            }),
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);

    expect(find.text("The result is 2"), findsOneWidget);

    await tester.tap(find.text("Increment"));

    await tester.pumpAndSettle();

    expect(find.text("The result is 3"), findsOneWidget);
  });

  for (final fails in [false, true]) {
    test('controller disposed while its action is in flight (fails: $fails)', () async {
      final completer = Completer<int>();

      final controller = LdSubmitController<int, void>(
        config: LdSubmitConfig(action: (arg) async => completer.future),
      );

      controller.trigger();
      expect(controller.state.type, LdSubmitStateType.loading);

      // The widget owning the controller goes away before the action settles.
      controller.dispose();

      if (fails) {
        completer.completeError(Exception('boom'));
      } else {
        completer.complete(42);
      }

      await Future.delayed(Duration.zero);

      // The stale completion must not write to the disposed controller.
      expect(controller.disposed, isTrue);
      expect(controller.state.result, isNull);
      expect(controller.state.error, isNull);
    });
  }

  testWidgets('submit action outliving its subtree', (WidgetTester tester) async {
    final completer = Completer<bool>();
    final swap = ValueNotifier(false);
    addTearDown(swap.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LiquidLocalizations.delegate],
        home: LdThemeProvider(
          child: ValueListenableBuilder<bool>(
            valueListenable: swap,
            builder: (context, swapped, _) {
              if (swapped) return const SizedBox(key: Key('after'));
              return LdSubmit<bool, void>(
                config: LdSubmitConfig(action: (_) async {
                  // The action itself is what removes the subtree, which is the
                  // shape the mtrust URP connect button has: it navigates away
                  // before the future it returns settles.
                  swap.value = true;
                  return completer.future;
                }),
              );
            },
          ),
        ),
      ),
    );

    await pumpPastMountDelay(tester);
    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(find.byKey(const Key('after')), findsOneWidget);

    completer.complete(true);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('after')), findsOneWidget);
  });
}
