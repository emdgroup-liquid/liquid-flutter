import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

void main() {
  group('LdTooltipWarmthRegistry', () {
    testWidgets('is cold by default', (tester) async {
      final registry = LdTooltipWarmthRegistry();
      addTearDown(registry.dispose);

      expect(registry.isWarm(), isFalse);
    });

    testWidgets('markDismissed warms until dismissDelay + window', (
      tester,
    ) async {
      var now = DateTime(2026);
      final registry = LdTooltipWarmthRegistry(now: () => now);
      addTearDown(registry.dispose);

      registry.markDismissed(
        at: now,
        dismissDelay: const Duration(milliseconds: 100),
        window: const Duration(milliseconds: 200),
      );

      expect(
        registry.isWarm(now.add(const Duration(milliseconds: 99))),
        isTrue,
      );
      expect(
        registry.isWarm(now.add(const Duration(milliseconds: 299))),
        isTrue,
      );
      expect(
        registry.isWarm(now.add(const Duration(milliseconds: 300))),
        isFalse,
      );

      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('repeated markDismissed refreshes the window', (tester) async {
      var now = DateTime(2026);
      final registry = LdTooltipWarmthRegistry(now: () => now);
      addTearDown(registry.dispose);

      const dismissDelay = Duration(milliseconds: 100);
      const window = Duration(milliseconds: 200);

      registry.markDismissed(
        at: now,
        dismissDelay: dismissDelay,
        window: window,
      );
      now = now.add(const Duration(milliseconds: 250));
      expect(registry.isWarm(), isTrue);

      registry.markDismissed(
        at: now,
        dismissDelay: dismissDelay,
        window: window,
      );

      expect(
        registry.isWarm(now.add(const Duration(milliseconds: 299))),
        isTrue,
      );
      expect(
        registry.isWarm(now.add(const Duration(milliseconds: 300))),
        isFalse,
      );

      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('notifies once on cold->warm and once on expiry', (
      tester,
    ) async {
      var now = DateTime(2026);
      final registry = LdTooltipWarmthRegistry(now: () => now);
      addTearDown(registry.dispose);

      var notifications = 0;
      registry.addListener(() => notifications++);

      const dismissDelay = Duration(milliseconds: 100);
      const window = Duration(milliseconds: 200);

      registry.markDismissed(
        at: now,
        dismissDelay: dismissDelay,
        window: window,
      );
      expect(notifications, 1);

      now = now.add(const Duration(milliseconds: 150));
      registry.markDismissed(
        at: now,
        dismissDelay: dismissDelay,
        window: window,
      );
      expect(
        notifications,
        1,
        reason: 'staying warm must not notify again',
      );

      // Second dismissal at t0+150 keeps the app warm until t0+450.
      now = now.add(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(registry.isWarm(), isFalse);
      expect(notifications, 2);
    });

    testWidgets('expiry timer is cancelled by dispose', (tester) async {
      var now = DateTime(2026);
      final registry = LdTooltipWarmthRegistry(now: () => now);

      var notifications = 0;
      registry.addListener(() => notifications++);

      registry.markDismissed(
        at: now,
        dismissDelay: const Duration(milliseconds: 100),
        window: const Duration(milliseconds: 200),
      );
      expect(notifications, 1);

      registry.dispose();
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(notifications, 1);
    });

    testWidgets('reset clears the window and notifies only while warm', (
      tester,
    ) async {
      var now = DateTime(2026);
      final registry = LdTooltipWarmthRegistry(now: () => now);
      addTearDown(registry.dispose);

      var notifications = 0;
      registry.addListener(() => notifications++);

      registry.reset();
      expect(notifications, 0, reason: 'already cold');

      registry.markDismissed(
        at: now,
        dismissDelay: Duration.zero,
        window: const Duration(seconds: 1),
      );
      expect(notifications, 1);

      registry.reset();
      expect(registry.isWarm(), isFalse);
      expect(notifications, 2);
    });
  });

  group('LdTheme tooltip timings', () {
    test('defaults are 500ms / 0ms / 500ms', () {
      final theme = LdTheme();
      addTearDown(theme.dispose);

      expect(theme.tooltipInitialDelay, const Duration(milliseconds: 500));
      expect(theme.tooltipWarmDelay, Duration.zero);
      expect(theme.tooltipWarmWindow, const Duration(milliseconds: 500));
    });

    test('setters store values and notify listeners', () {
      final theme = LdTheme();
      addTearDown(theme.dispose);

      var notifications = 0;
      theme.addListener(() => notifications++);

      theme.tooltipInitialDelay = const Duration(seconds: 1);
      theme.tooltipWarmDelay = const Duration(milliseconds: 20);
      theme.tooltipWarmWindow = const Duration(seconds: 2);

      expect(theme.tooltipInitialDelay, const Duration(seconds: 1));
      expect(theme.tooltipWarmDelay, const Duration(milliseconds: 20));
      expect(theme.tooltipWarmWindow, const Duration(seconds: 2));
      expect(notifications, 3);
    });

    testWidgets('maybeOf returns null without a provider', (tester) async {
      LdTheme? resolved;
      var resolvedForNullCheck = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              resolved = LdTheme.maybeOf(context);
              resolvedForNullCheck = true;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolvedForNullCheck, isTrue);
      expect(resolved, isNull);
    });

    testWidgets('maybeOf finds the theme inside LdThemeProvider', (
      tester,
    ) async {
      final theme = LdTheme();
      addTearDown(theme.dispose);

      LdTheme? resolved;

      await tester.pumpWidget(
        LdThemeProvider(
          theme: theme,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                resolved = LdTheme.maybeOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(resolved, same(theme));
    });
  });

  group('LdThemeProvider tooltip warmth', () {
    testWidgets('provides a single LdTooltipWarmthRegistry', (tester) async {
      LdTooltipWarmthRegistry? first;
      LdTooltipWarmthRegistry? second;

      Widget build() {
        return LdThemeProvider(
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                final registry = LdTooltipWarmthRegistry.maybeOf(context);
                first ??= registry;
                second = registry;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      }

      await tester.pumpWidget(build());
      await tester.pumpWidget(build());

      expect(first, isNotNull);
      expect(second, same(first));
    });

    testWidgets('registry is disposed with the provider', (tester) async {
      LdTooltipWarmthRegistry? registry;

      await tester.pumpWidget(
        LdThemeProvider(
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                registry = LdTooltipWarmthRegistry.maybeOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(registry, isNotNull);

      await tester.pumpWidget(const SizedBox.shrink());

      expect(
        () => registry!.addListener(() {}),
        throwsA(isA<FlutterError>()),
        reason: 'a disposed ChangeNotifier rejects new listeners',
      );
    });
  });
}
