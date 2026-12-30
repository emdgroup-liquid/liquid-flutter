import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingBackend implements LdFeedbackBackend {
  final List<LdFeedbackEvent> events = [];
  final List<HapticsType> haptics = [];
  final List<LdFeedbackConfig> hapticConfigs = [];
  final List<SchedulerPhase> hapticPhases = [];

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    events.add(event);
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    haptics.add(type);
    hapticConfigs.add(config);
    hapticPhases.add(SchedulerBinding.instance.schedulerPhase);
  }
}

class _ThrowingBackend implements LdFeedbackBackend {
  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    throw StateError('boom');
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    throw StateError('boom');
  }
}

Widget _app({
  required Widget Function(BuildContext context) builder,
  LdFeedbackBackend? backend,
  LdFeedbackConfig config = const LdFeedbackConfig(),
  LdTheme? theme,
  LdNotificationsController? notifier,
}) {
  // Documented root order: LdNotificationProvider sits above LdThemeProvider.
  return LdNotificationProvider(
    notifier: notifier,
    child: LdThemeProvider(
      theme: theme,
      feedbackBackend: backend,
      feedbackConfig: config,
      child: MaterialApp(
        localizationsDelegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
          LiquidLocalizations.delegate,
        ],
        home: Scaffold(
          body: LdNotificationPortal(
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );
}

Widget _appWithoutPortal({
  required Widget Function(BuildContext context) builder,
  LdFeedbackBackend? backend,
  LdFeedbackConfig config = const LdFeedbackConfig(),
  LdTheme? theme,
  LdNotificationsController? notifier,
}) {
  // Documented root order: LdNotificationProvider sits above LdThemeProvider.
  return LdNotificationProvider(
    notifier: notifier,
    child: LdThemeProvider(
      theme: theme,
      feedbackBackend: backend,
      feedbackConfig: config,
      child: MaterialApp(
        localizationsDelegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
          LiquidLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(builder: builder),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const hapticChannel = MethodChannel('haptic_feedback');
  late List<String> hapticCalls;

  setUp(() {
    hapticCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      hapticChannel,
      (call) async {
        hapticCalls.add(call.method);
        return true;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      hapticChannel,
      null,
    );
  });

  testWidgets(
      'notification dispatches chosen HapticsType primitive synchronously in documented root order without events or sound mapping',
      (tester) async {
    final backend = _RecordingBackend();
    late LdNotificationsController controller;

    await tester.pumpWidget(
      _app(
        backend: backend,
        builder: (context) {
          controller = LdNotificationsController.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Saved', duration: null);

    // Dispatch happens synchronously inside addNotification (no frame deferral).
    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.success]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isTrue);
    expect(backend.hapticPhases.single, isNot(SchedulerPhase.persistentCallbacks));
    expect(hapticCalls, isEmpty);

    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.success]);
  });

  testWidgets('mounted active backend dispatches immediately outside the build phase', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'immediate');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Immediate', duration: null);

    expect(backend.haptics, [HapticsType.success]);
    expect(backend.hapticPhases.single, isNot(SchedulerPhase.persistentCallbacks));
  });

  testWidgets('notification preserves explicit haptics override intensity', (tester) async {
    final backend = _RecordingBackend();
    late LdNotificationsController controller;

    await tester.pumpWidget(
      _app(
        backend: backend,
        builder: (context) {
          controller = LdNotificationsController.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    controller.addNotification(
      LdNotification(
        message: 'Custom',
        type: LdNotificationType.info,
        haptics: HapticsType.rigid,
        duration: null,
      ),
    );

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.rigid]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isTrue);
  });

  testWidgets('notification respects global haptics opt-out', (tester) async {
    final backend = _RecordingBackend();
    late LdNotificationsController controller;

    await tester.pumpWidget(
      _app(
        backend: backend,
        config: const LdFeedbackConfig(hapticsEnabled: false),
        builder: (context) {
          controller = LdNotificationsController.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    controller.error('Failed', duration: null);

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.error]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);
    expect(hapticCalls, isEmpty);

    await tester.pumpAndSettle();
    expect(hapticCalls, isEmpty);
  });

  testWidgets('notification default backend is silenced by global opt-out and backgrounded adds', (tester) async {
    final theme = LdTheme()..platform = LdPlatform.ios;
    late LdNotificationsController controller;

    await tester.pumpWidget(
      _app(
        theme: theme,
        config: const LdFeedbackConfig(hapticsEnabled: false),
        builder: (context) {
          controller = LdNotificationsController.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Saved', duration: null);
    await tester.pumpAndSettle();

    expect(hapticCalls, isEmpty);

    await tester.pumpWidget(
      _app(
        theme: theme,
        builder: (context) {
          controller = LdNotificationsController.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Saved', duration: null);
    await tester.pumpAndSettle();

    expect(hapticCalls, ['success']);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

    controller.warning('Background warning', duration: null);
    await tester.pumpAndSettle();

    expect(hapticCalls, ['success']);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(hapticCalls, ['success']);

    controller.success('Resumed', duration: null);
    await tester.pumpAndSettle();
    expect(hapticCalls, ['success', 'success']);
  });

  testWidgets('externally supplied notifications controller uses active feedback backend', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'external');

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Saved', duration: null);

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.success]);
  });

  testWidgets('notifications added before mount flush once through the active backend after mount without replay',
      (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'pre-mount');
    addTearDown(controller.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    controller.addNotification(
      LdNotification(
        message: 'Added before mount',
        type: LdNotificationType.info,
        haptics: HapticsType.rigid,
        duration: null,
      ),
    );
    // Pre-mount haptics stay queued until the post-frame flush, not the
    // default platform channel fallback.
    expect(hapticCalls, isEmpty);
    expect(backend.haptics, isEmpty);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.rigid]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isTrue);
    expect(hapticCalls, isEmpty);

    // Rebuilding the portal/theme/provider tree must not replay the pre-mount
    // notification haptic.
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.rigid]);
    expect(hapticCalls, isEmpty);

    // Unmounting and remounting the whole feedback stack must not replay it.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.rigid]);
    expect(hapticCalls, isEmpty);

    controller.warning('Added after mount', duration: null);

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.rigid, HapticsType.warning]);
    expect(hapticCalls, isEmpty);
  });

  group('theme provider dispatches notification haptics without a portal', () {
    testWidgets('active backend receives chosen intensity once without events or sound', (tester) async {
      final backend = _RecordingBackend();
      final controller = LdNotificationsController(debugLabel: 'theme-only');
      addTearDown(controller.dispose);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await tester.pumpWidget(
        _appWithoutPortal(
          backend: backend,
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      controller.addNotification(
        LdNotification(
          message: 'No portal',
          type: LdNotificationType.info,
          haptics: HapticsType.rigid,
          duration: null,
        ),
      );

      // Synchronous dispatch through the mounted theme scope.
      expect(backend.events, isEmpty);
      expect(backend.haptics, [HapticsType.rigid]);
      expect(backend.hapticConfigs.single.hapticsEnabled, isTrue);
      expect(hapticCalls, isEmpty);

      await tester.pumpAndSettle();
      expect(backend.haptics, [HapticsType.rigid]);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('global feedbackConfig opt-out silences the default backend without a portal', (tester) async {
      final theme = LdTheme()..platform = LdPlatform.ios;
      final controller = LdNotificationsController(debugLabel: 'theme-opt-out');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _appWithoutPortal(
          theme: theme,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      controller.success('Saved', duration: null);
      await tester.pumpAndSettle();

      expect(hapticCalls, isEmpty);
    });

    testWidgets('active backend receives disabled config for global opt-out without a portal', (tester) async {
      final backend = _RecordingBackend();
      final controller = LdNotificationsController(debugLabel: 'theme-opt-out-backend');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _appWithoutPortal(
          backend: backend,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      controller.warning('Opted out', duration: null);

      expect(backend.events, isEmpty);
      expect(backend.haptics, [HapticsType.warning]);
      expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('backgrounded adds use disabled config and produce no platform calls without a portal', (tester) async {
      final theme = LdTheme()..platform = LdPlatform.ios;
      final backend = _RecordingBackend();
      final controller = LdNotificationsController(debugLabel: 'theme-background');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _appWithoutPortal(
          theme: theme,
          backend: backend,
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

      controller.warning('Background warning', duration: null);
      await tester.pumpAndSettle();

      expect(backend.events, isEmpty);
      expect(backend.haptics, [HapticsType.warning]);
      expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);
      expect(hapticCalls, isEmpty);
    });

    testWidgets('backgrounded adds with the default backend produce no platform calls without a portal',
        (tester) async {
      final theme = LdTheme()..platform = LdPlatform.ios;
      final controller = LdNotificationsController(debugLabel: 'theme-background-default');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _appWithoutPortal(
          theme: theme,
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

      controller.warning('Background warning', duration: null);
      await tester.pumpAndSettle();

      expect(hapticCalls, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(hapticCalls, isEmpty);
    });

    testWidgets('notification changes do not rebuild the theme subtree without a portal', (tester) async {
      final backend = _RecordingBackend();
      final controller = LdNotificationsController(debugLabel: 'theme-no-rebuild');
      addTearDown(controller.dispose);
      var builds = 0;

      await tester.pumpWidget(
        _appWithoutPortal(
          backend: backend,
          notifier: controller,
          builder: (context) {
            builds++;
            return const SizedBox();
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(builds, 1);

      controller.success('No rebuild', duration: null);
      await tester.pumpAndSettle();
      expect(builds, 1);
      expect(backend.haptics, [HapticsType.success]);
    });

    testWidgets('pre-mount notification respects theme opt-out after mount', (tester) async {
      final theme = LdTheme()..platform = LdPlatform.ios;
      final controller = LdNotificationsController(debugLabel: 'pre-mount-opt-out');
      addTearDown(controller.dispose);

      controller.addNotification(
        LdNotification(
          message: 'Added before mount',
          type: LdNotificationType.warning,
          haptics: HapticsType.rigid,
          duration: null,
        ),
      );

      await tester.pumpWidget(
        _appWithoutPortal(
          theme: theme,
          config: const LdFeedbackConfig(hapticsEnabled: false),
          notifier: controller,
          builder: (context) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();

      expect(hapticCalls, isEmpty);
    });
  });

  testWidgets('portal rebuilds and remounts do not replay notification haptics', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'remount');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Saved', duration: null);
    expect(backend.haptics, [HapticsType.success]);
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.success]);

    // Rebuild the portal subtree with the same controller and notification.
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.success]);

    // Unmount and remount the portal with the same controller and notification.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.success]);
  });

  testWidgets('portal dispose detaches its dispatcher and standalone fallback resumes', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'detach');
    addTearDown(controller.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Mounted', duration: null);
    expect(backend.haptics, [HapticsType.success]);
    expect(hapticCalls, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    controller.warning('After dispose', duration: null);
    await tester.pump();

    // The disposed portal's backend is detached; the fallback primitive is used.
    expect(backend.haptics, [HapticsType.success]);
    expect(hapticCalls, ['warning']);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    // No replay of the notification added while no portal was mounted.
    expect(backend.haptics, [HapticsType.success]);
    expect(hapticCalls, ['warning']);

    controller.success('Remounted', duration: null);
    expect(backend.haptics, [HapticsType.success, HapticsType.success]);
    expect(hapticCalls, ['warning']);
  });

  testWidgets('changing the watched controller detaches the old and attaches the new', (tester) async {
    final backend = _RecordingBackend();
    final first = LdNotificationsController(debugLabel: 'first');
    final second = LdNotificationsController(debugLabel: 'second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: first,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    first.success('First', duration: null);
    expect(backend.haptics, [HapticsType.success]);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: second,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    first.warning('Old controller', duration: null);
    await tester.pump();
    expect(backend.haptics, [HapticsType.success]);
    expect(hapticCalls, ['warning']);

    second.error('New controller', duration: null);
    expect(backend.haptics, [HapticsType.success, HapticsType.error]);
    expect(hapticCalls, ['warning']);
  });

  testWidgets(
      'notifications added while backgrounded are dispatched once with disabled config without replay on resume',
      (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'background');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

    controller.warning('Background warning', duration: null);
    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.warning]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(backend.haptics, [HapticsType.warning]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);
    expect(hapticCalls, isEmpty);

    // Further portal rebuilds after resume must not replay the backgrounded notification.
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    expect(backend.haptics, [HapticsType.warning]);
  });

  testWidgets('dismiss and clear remove notifications without replaying haptics', (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'dismiss');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    final dismissed = controller.success('Dismiss me', duration: null);
    expect(backend.haptics, [HapticsType.success]);

    final dismissFuture = controller.onDismissNotification(dismissed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await dismissFuture;

    expect(controller.notifications, isEmpty);
    expect(backend.haptics, [HapticsType.success]);

    controller.warning('Clear me', duration: null);
    controller.clearNotifications();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(controller.notifications, isEmpty);
    expect(backend.haptics, [HapticsType.success, HapticsType.warning]);

    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.success, HapticsType.warning]);
  });

  testWidgets('standalone notifications controller queues haptics and dispatches once through the default primitive',
      (tester) async {
    final controller = LdNotificationsController(debugLabel: 'standalone');
    addTearDown(controller.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final notification = controller.addNotification(
      LdNotification(
        message: 'Careful',
        type: LdNotificationType.warning,
        haptics: HapticsType.rigid,
        duration: null,
      ),
    );
    expect(controller.notifications, [notification]);
    // No active scope exists, so dispatch is deferred to the post-frame flush.
    expect(hapticCalls, isEmpty);

    await tester.pump();
    expect(hapticCalls, ['rigid']);

    await tester.pumpAndSettle();
    expect(hapticCalls, ['rigid']);

    // No retained notification haptic state: dismissing and clearing are clean.
    expect(() => controller.clearNotifications(), returnsNormally);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(controller.notifications, isEmpty);
    expect(hapticCalls, ['rigid']);
  });

  testWidgets('standalone fallback swallows haptic failures', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      hapticChannel,
      (call) async {
        throw PlatformException(code: 'failed');
      },
    );
    final controller = LdNotificationsController(debugLabel: 'throwing-channel');
    addTearDown(controller.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    expect(() => controller.error('Still stored', duration: null), returnsNormally);
    await tester.pump();
    expect(controller.notifications, hasLength(1));
  });

  testWidgets('notification portal keeps the 600px width cap on wide screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = LdNotificationsController(debugLabel: 'wide');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        notifier: controller,
        builder: (context) => const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();

    controller.addNotification(
      LdNotification(
        message: 'A' * 400,
        type: LdNotificationType.info,
        duration: null,
      ),
    );
    await tester.pumpAndSettle();

    final width = tester.getSize(find.byType(LdNotificationWidget)).width;
    expect(width, closeTo(600, 1));
  });

  testWidgets('portal dispatcher swallows backend haptic failures', (tester) async {
    final controller = LdNotificationsController(debugLabel: 'throwing-backend');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: _ThrowingBackend(),
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    expect(() => controller.error('Still stored', duration: null), returnsNormally);
    expect(controller.notifications, hasLength(1));
    await tester.pumpAndSettle();
    expect(controller.notifications, hasLength(1));
  });
}
