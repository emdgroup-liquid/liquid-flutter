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
      'notification dispatches chosen HapticsType primitive in documented root order without events or sound mapping',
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
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.success]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isTrue);
    expect(backend.hapticPhases.single, isNot(SchedulerPhase.persistentCallbacks));
    expect(hapticCalls, isEmpty);
  });

  testWidgets('notification haptics dispatch after the frame instead of synchronously in add or build', (
    tester,
  ) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'deferred');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    controller.success('Deferred', duration: null);
    expect(backend.haptics, isEmpty);

    await tester.pump();
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.error]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);
    expect(hapticCalls, isEmpty);
  });

  testWidgets('notification default backend is silenced by global haptics opt-out', (tester) async {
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
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.success]);
  });

  testWidgets(
      'notifications added before portal mount dispatch once at mount and do not replay on rebuild or remount',
      (tester) async {
    final backend = _RecordingBackend();
    final controller = LdNotificationsController(debugLabel: 'pre-mount');
    addTearDown(controller.dispose);

    controller.addNotification(
      LdNotification(
        message: 'Added before mount',
        type: LdNotificationType.info,
        haptics: HapticsType.rigid,
        duration: null,
      ),
    );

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

    // Rebuilding the portal must not replay the pre-mount notification haptic.
    await tester.pumpWidget(
      _app(
        backend: backend,
        notifier: controller,
        builder: (context) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.haptics, [HapticsType.rigid]);

    // Unmounting and remounting the portal must not replay it either.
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

    controller.warning('Added after mount', duration: null);
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.rigid, HapticsType.warning]);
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

  testWidgets('notifications added while backgrounded are handled once without replay on resume',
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
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(backend.events, isEmpty);
    expect(backend.haptics, [HapticsType.warning]);
    expect(backend.hapticConfigs.single.hapticsEnabled, isFalse);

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

  test('standalone notifications controller stores notifications without service references', () {
    final controller = LdNotificationsController(debugLabel: 'standalone');
    addTearDown(controller.dispose);

    final notification = controller.warning('Careful', duration: null);

    expect(controller.notifications, [notification]);
    expect(() => controller.clearNotifications(), returnsNormally);
  });
}
