import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/fake_sound_backend.dart';
import 'support/lifecycle.dart';
import 'support/recording_feedback_backend.dart';

class _Harness {
  _Harness({
    this.mapper,
    this.hapticBackend,
    LdFeedbackBackend? coreBackend,
    this.config,
    this.soundsEnabled = true,
    this.hapticsEnabled = true,
    this.burstSpacing = const Duration(milliseconds: 45),
  }) : coreBackend = coreBackend ?? RecordingFeedbackBackend();

  final LdFeedbackMapper? mapper;
  final LdFeedbackBackend? hapticBackend;
  final LdFeedbackBackend coreBackend;
  final LdFeedbackConfig? config;
  final bool soundsEnabled;
  final bool hapticsEnabled;
  final Duration burstSpacing;

  final FakeSoundBackend sound = FakeSoundBackend();
  final FakeAssetLoader assets = FakeAssetLoader();
  late final LdFeedbackController controller = LdFeedbackController(
    soundBackend: sound,
    assetLoader: assets.call,
    soundsEnabled: soundsEnabled,
    hapticsEnabled: hapticsEnabled,
    burstSpacing: burstSpacing,
  );
  late BuildContext context;
  late LdFeedbackBackend providedBackend;

  RecordingFeedbackBackend get core => coreBackend as RecordingFeedbackBackend;

  Future<void> pump(WidgetTester tester, {bool withTheme = true}) async {
    Widget child = LdFeedbackProvider(
      controller: controller,
      mapper: mapper,
      hapticBackend: hapticBackend,
      child: Builder(
        builder: (ctx) {
          context = ctx;
          providedBackend = Provider.of<LdFeedbackBackend>(ctx, listen: false);
          return const SizedBox.shrink();
        },
      ),
    );
    if (withTheme) {
      child = LdThemeProvider(
        feedbackBackend: coreBackend,
        feedbackConfig: config,
        child: child,
      );
    }
    await tester.pumpWidget(child);
    await tester.pump();
    await tester.pump();
  }
}

class _NestedHarness {
  _NestedHarness({
    this.outerMapper,
    this.innerMapper,
    this.outerHapticBackend,
    this.innerHapticBackend,
  });

  final LdFeedbackMapper? outerMapper;
  final LdFeedbackMapper? innerMapper;
  final LdFeedbackBackend? outerHapticBackend;
  final LdFeedbackBackend? innerHapticBackend;

  final RecordingFeedbackBackend core = RecordingFeedbackBackend();
  final FakeSoundBackend outerSound = FakeSoundBackend();
  final FakeSoundBackend innerSound = FakeSoundBackend();
  final FakeAssetLoader outerAssets = FakeAssetLoader();
  final FakeAssetLoader innerAssets = FakeAssetLoader();

  late final LdFeedbackController outerController = LdFeedbackController(
    soundBackend: outerSound,
    assetLoader: outerAssets.call,
    burstSpacing: Duration.zero,
  );
  late final LdFeedbackController innerController = LdFeedbackController(
    soundBackend: innerSound,
    assetLoader: innerAssets.call,
    burstSpacing: Duration.zero,
  );
  late BuildContext outerContext;
  late BuildContext innerContext;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        feedbackBackend: core,
        child: LdFeedbackProvider(
          controller: outerController,
          mapper: outerMapper,
          hapticBackend: outerHapticBackend,
          child: Builder(
            builder: (outerCtx) {
              outerContext = outerCtx;
              return LdFeedbackProvider(
                controller: innerController,
                mapper: innerMapper,
                hapticBackend: innerHapticBackend,
                child: Builder(
                  builder: (innerCtx) {
                    innerContext = innerCtx;
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  void dispose() {
    outerController.dispose();
    innerController.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setAppLifecycleState(AppLifecycleState.resumed);
  });

  tearDown(() {
    setAppLifecycleState(AppLifecycleState.resumed);
  });

  Future<LdNotificationsController> pumpNotificationTree(
    WidgetTester tester,
    _Harness h,
  ) async {
    late LdNotificationsController notifications;
    await tester.pumpWidget(
      // Documented root order: notifications above theme, feedback provider
      // and portal below theme.
      LdNotificationProvider(
        child: LdThemeProvider(
          feedbackBackend: h.coreBackend,
          feedbackConfig: h.config,
          child: LdFeedbackProvider(
            controller: h.controller,
            child: LdNotificationPortal(
              child: Builder(
                builder: (context) {
                  h.context = context;
                  h.providedBackend = Provider.of<LdFeedbackBackend>(
                    context,
                    listen: false,
                  );
                  notifications = LdNotificationsController.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return notifications;
  }

  Future<void> pumpNoPortalTree(
    WidgetTester tester,
    _Harness h, {
    required LdNotificationsController notifications,
    bool withProvider = true,
  }) async {
    Widget child = const SizedBox.shrink();
    if (withProvider) {
      child = LdFeedbackProvider(controller: h.controller, child: child);
    }
    await tester.pumpWidget(
      LdNotificationProvider(
        notifier: notifications,
        child: LdThemeProvider(
          feedbackBackend: h.coreBackend,
          feedbackConfig: h.config,
          child: child,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  group('LdFeedbackProvider default mapper', () {
    testWidgets(
      'generic cue plays sound + paired haptic only, no duplicate UI event',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();

        expect(h.sound.playedKeys, hasLength(1));
        expect(h.sound.playedKeys.single, startsWith('tap_'));
        expect(h.core.haptics, [HapticsType.light]);
        expect(h.core.events, isEmpty);
      },
    );

    testWidgets('UI haptic events delegate to the core backend', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.buttonTap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.selection);
      await LdFeedback.emit(h.context, LdFeedbackEvent.sliderComplete);
      await tester.pump();

      expect(h.sound.playedKeys, isEmpty);
      expect(h.core.haptics, isEmpty);
      expect(h.core.events, [
        LdFeedbackEvent.buttonTap,
        LdFeedbackEvent.selection,
        LdFeedbackEvent.sliderComplete,
      ]);
    });

    testWidgets(
      'buttonError plays error sound and delegates the double-heavy event',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.buttonError);
        await tester.pump();

        expect(h.sound.playedKeys, hasLength(1));
        expect(h.sound.playedKeys.single, startsWith('error_'));
        expect(h.core.events, [LdFeedbackEvent.buttonError]);
        expect(h.core.haptics, isEmpty);
      },
    );
  });

  group('LdFeedbackProvider custom mapper', () {
    testWidgets(
      'receives handles and can play direct cues and delegate UI events',
      (tester) async {
        final calls = <LdFeedbackEvent>[];
        final h = _Harness(
          mapper: (event, handles) {
            calls.add(event);
            handles.playSound(LdSoundCue.success);
            handles.playHaptic(LdHapticCue.rigid);
            handles.playUiEvent(LdFeedbackEvent.selection);
          },
        );
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();

        expect(calls, [LdFeedbackEvent.tap]);
        expect(h.sound.playedKeys, hasLength(1));
        expect(h.sound.playedKeys.single, startsWith('success_'));
        expect(h.core.haptics, [HapticsType.rigid]);
        expect(h.core.events, [LdFeedbackEvent.selection]);
      },
    );

    testWidgets('maps every LdHapticCue 1:1 to HapticsType', (tester) async {
      final expected = <LdHapticCue, HapticsType>{
        LdHapticCue.light: HapticsType.light,
        LdHapticCue.medium: HapticsType.medium,
        LdHapticCue.heavy: HapticsType.heavy,
        LdHapticCue.soft: HapticsType.soft,
        LdHapticCue.rigid: HapticsType.rigid,
        LdHapticCue.selection: HapticsType.selection,
        LdHapticCue.success: HapticsType.success,
        LdHapticCue.warning: HapticsType.warning,
        LdHapticCue.error: HapticsType.error,
      };
      final h = _Harness(
        burstSpacing: Duration.zero,
        mapper: (event, handles) => handles.playHaptic(
          LdHapticCue.values[event.index % LdHapticCue.values.length],
        ),
      );
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      for (final cue in LdHapticCue.values) {
        await LdFeedback.emit(
          h.context,
          LdFeedbackEvent.values[LdHapticCue.values.indexOf(cue)],
        );
      }
      await tester.pump();

      expect(h.core.haptics, [
        for (final cue in LdHapticCue.values) expected[cue],
      ]);
    });

    testWidgets(
      'is skipped when both sound and haptics are effectively disabled',
      (tester) async {
        var calls = 0;
        final h = _Harness(
          soundsEnabled: false,
          hapticsEnabled: false,
          mapper: (event, handles) {
            calls++;
            handles.playSound(LdSoundCue.tap);
            handles.playHaptic(LdHapticCue.light);
          },
        );
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(calls, 0);

        h.controller.hapticsEnabled = true;
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(calls, 1);
        expect(h.sound.playedKeys, isEmpty);
        expect(h.core.haptics, [HapticsType.light]);

        setAppLifecycleState(AppLifecycleState.paused);
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(calls, 1);
        expect(h.core.haptics, hasLength(1));
      },
    );

    testWidgets('is skipped when sounds and global haptics are both disabled', (
      tester,
    ) async {
      var calls = 0;
      final h = _Harness(
        soundsEnabled: false,
        config: const LdFeedbackConfig(hapticsEnabled: false),
        mapper: (event, handles) {
          calls++;
          handles.playSound(LdSoundCue.tap);
          handles.playHaptic(LdHapticCue.light);
        },
      );
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await tester.pump();
      expect(calls, 0);
      expect(h.core.haptics, isEmpty);
      expect(h.sound.playedKeys, isEmpty);
    });
  });

  group('LdFeedbackProvider haptic backend resolution', () {
    testWidgets('explicit hapticBackend overrides the ancestor core backend', (
      tester,
    ) async {
      final ancestor = RecordingFeedbackBackend();
      final override = RecordingFeedbackBackend();
      final h = _Harness(coreBackend: ancestor, hapticBackend: override);
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.selection);
      await tester.pump();

      expect(h.sound.playedKeys, hasLength(1));
      expect(override.haptics, [HapticsType.light]);
      expect(override.events, [LdFeedbackEvent.selection]);
      expect(ancestor.haptics, isEmpty);
      expect(ancestor.events, isEmpty);
    });

    testWidgets(
      'composite backend delegates direct playHaptic primitives without double haptics',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        expect(h.providedBackend, isNot(same(h.core)));
        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(h.core.events, isEmpty);
        expect(h.core.haptics, [HapticsType.light]);

        await h.providedBackend.playHaptic(
          HapticsType.warning,
          const LdFeedbackConfig(),
        );
        await tester.pump();
        expect(h.core.haptics, [HapticsType.light, HapticsType.warning]);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, hasLength(1));
      },
    );

    testWidgets(
      'notification direct haptic primitive reaches core backend once in documented root order',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = await pumpNotificationTree(tester, h);

        notifications.addNotification(
          LdNotification(
            message: 'warning',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();

        expect(h.core.haptics, [HapticsType.warning]);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'notification direct haptic honors liquid_feedback toggles and foreground',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = await pumpNotificationTree(tester, h);

        h.controller.hapticsEnabled = false;
        notifications.addNotification(
          LdNotification(
            message: 'muted',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.controller.hapticsEnabled = true;
        setAppLifecycleState(AppLifecycleState.paused);
        notifications.addNotification(
          LdNotification(
            message: 'background',
            type: LdNotificationType.info,
            duration: null,
            haptics: HapticsType.rigid,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);

        setAppLifecycleState(AppLifecycleState.resumed);
        notifications.addNotification(
          LdNotification(
            message: 'resumed',
            type: LdNotificationType.success,
            duration: null,
            haptics: HapticsType.success,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.success]);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'notification direct haptic is silenced by global feedbackConfig opt-out',
      (tester) async {
        final h = _Harness(
          config: const LdFeedbackConfig(hapticsEnabled: false),
        );
        addTearDown(h.controller.dispose);
        final notifications = await pumpNotificationTree(tester, h);

        notifications.addNotification(
          LdNotification(
            message: 'warning',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();

        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'notification direct haptic without portal routes through composite once and honors controller toggle',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = LdNotificationsController(
          debugLabel: 'provider-no-portal',
        );
        addTearDown(notifications.dispose);
        await pumpNoPortalTree(tester, h, notifications: notifications);

        h.controller.hapticsEnabled = false;
        notifications.addNotification(
          LdNotification(
            message: 'muted',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.controller.hapticsEnabled = true;
        notifications.addNotification(
          LdNotification(
            message: 'rigid',
            type: LdNotificationType.info,
            duration: null,
            haptics: HapticsType.rigid,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);
        expect(h.core.hapticConfigs.single.hapticsEnabled, isTrue);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'notification direct haptic without portal is silenced by global feedbackConfig opt-out',
      (tester) async {
        final h = _Harness(
          config: const LdFeedbackConfig(hapticsEnabled: false),
        );
        addTearDown(h.controller.dispose);
        final notifications = LdNotificationsController(
          debugLabel: 'provider-no-portal-opt-out',
        );
        addTearDown(notifications.dispose);
        await pumpNoPortalTree(tester, h, notifications: notifications);

        notifications.addNotification(
          LdNotification(
            message: 'warning',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'notification direct haptic without portal is suppressed while backgrounded',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = LdNotificationsController(
          debugLabel: 'provider-no-portal-background',
        );
        addTearDown(notifications.dispose);
        await pumpNoPortalTree(tester, h, notifications: notifications);

        setAppLifecycleState(AppLifecycleState.paused);
        notifications.addNotification(
          LdNotification(
            message: 'background',
            type: LdNotificationType.info,
            duration: null,
            haptics: HapticsType.rigid,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        setAppLifecycleState(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(h.core.haptics, isEmpty);

        notifications.addNotification(
          LdNotification(
            message: 'resumed',
            type: LdNotificationType.success,
            duration: null,
            haptics: HapticsType.success,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.success]);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'unmounting LdFeedbackProvider reverts notifications to the theme dispatcher',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = LdNotificationsController(
          debugLabel: 'provider-unmount',
        );
        addTearDown(notifications.dispose);
        await pumpNoPortalTree(tester, h, notifications: notifications);

        notifications.addNotification(
          LdNotification(
            message: 'mounted',
            type: LdNotificationType.info,
            duration: null,
            haptics: HapticsType.rigid,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);
        expect(h.sound.playedKeys, isEmpty);

        h.controller.hapticsEnabled = false;
        notifications.addNotification(
          LdNotification(
            message: 'controller muted',
            type: LdNotificationType.warning,
            duration: null,
            haptics: HapticsType.warning,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);

        await pumpNoPortalTree(
          tester,
          h,
          notifications: notifications,
          withProvider: false,
        );
        notifications.addNotification(
          LdNotification(
            message: 'theme fallback',
            type: LdNotificationType.success,
            duration: null,
            haptics: HapticsType.success,
          ),
        );
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid, HapticsType.success]);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'pre-mount notification flushes through the provider composite once without replay',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final notifications = LdNotificationsController(
          debugLabel: 'provider-pre-mount',
        );
        addTearDown(notifications.dispose);

        notifications.addNotification(
          LdNotification(
            message: 'pre-mount',
            type: LdNotificationType.info,
            duration: null,
            haptics: HapticsType.rigid,
          ),
        );
        expect(h.core.haptics, isEmpty);

        await pumpNoPortalTree(tester, h, notifications: notifications);
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);
        expect(h.core.hapticConfigs.single.hapticsEnabled, isTrue);
        expect(h.core.events, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        await pumpNoPortalTree(tester, h, notifications: notifications);
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpNoPortalTree(tester, h, notifications: notifications);
        await tester.pumpAndSettle();
        expect(h.core.haptics, [HapticsType.rigid]);
      },
    );

    testWidgets(
      'falls back to default HapticFeedbackBackend when no ancestor exists',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await h.pump(tester, withTheme: false);

        expect(h.providedBackend, isNot(same(h.core)));
        await expectLater(
          LdFeedback.emit(h.context, LdFeedbackEvent.tap),
          completes,
        );
        await tester.pump();
        expect(h.sound.playedKeys, hasLength(1));
      },
    );
  });

  group('LdFeedbackProvider nested providers', () {
    testWidgets(
      'inner buttonError plays one sound, delegates once, and skips outer mapper',
      (tester) async {
        var outerCalls = 0;
        var innerCalls = 0;
        final h = _NestedHarness(
          outerMapper: (event, handles) {
            outerCalls++;
            defaultLdFeedbackMapper(event, handles);
          },
          innerMapper: (event, handles) {
            innerCalls++;
            defaultLdFeedbackMapper(event, handles);
          },
        );
        addTearDown(h.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.innerContext, LdFeedbackEvent.buttonError);
        await tester.pump();

        expect(innerCalls, 1);
        expect(outerCalls, 0);
        expect(h.innerSound.playedKeys, hasLength(1));
        expect(h.innerSound.playedKeys.single, startsWith('error_'));
        expect(h.outerSound.playedKeys, isEmpty);
        expect(h.core.events, [LdFeedbackEvent.buttonError]);
        expect(h.core.haptics, isEmpty);
      },
    );

    testWidgets('inner haptics ignore outer controller gating and disposal', (
      tester,
    ) async {
      final h = _NestedHarness();
      addTearDown(h.dispose);
      await h.pump(tester);

      h.outerController.hapticsEnabled = false;
      h.outerController.soundsEnabled = false;
      await LdFeedback.emit(h.innerContext, LdFeedbackEvent.tap);
      await tester.pump();

      expect(h.innerSound.playedKeys, hasLength(1));
      expect(h.innerSound.playedKeys.single, startsWith('tap_'));
      expect(h.outerSound.playedKeys, isEmpty);
      expect(h.core.haptics, [HapticsType.light]);
      expect(h.core.events, isEmpty);

      h.core.clear();
      h.outerController.dispose();
      await LdFeedback.emit(h.innerContext, LdFeedbackEvent.selection);
      await tester.pump();

      expect(h.core.events, [LdFeedbackEvent.selection]);
      expect(h.core.haptics, isEmpty);
    });

    testWidgets('outer explicit hapticBackend propagates to nested providers', (
      tester,
    ) async {
      final override = RecordingFeedbackBackend();
      final h = _NestedHarness(outerHapticBackend: override);
      addTearDown(h.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.innerContext, LdFeedbackEvent.tap);
      await LdFeedback.emit(h.innerContext, LdFeedbackEvent.selection);
      await tester.pump();

      expect(override.haptics, [HapticsType.light]);
      expect(override.events, [LdFeedbackEvent.selection]);
      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);
      expect(h.innerSound.playedKeys, hasLength(1));
    });

    testWidgets('inner explicit hapticBackend overrides the outer override', (
      tester,
    ) async {
      final outerOverride = RecordingFeedbackBackend();
      final innerOverride = RecordingFeedbackBackend();
      final h = _NestedHarness(
        outerHapticBackend: outerOverride,
        innerHapticBackend: innerOverride,
      );
      addTearDown(h.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.innerContext, LdFeedbackEvent.selection);
      await LdFeedback.emit(h.outerContext, LdFeedbackEvent.buttonTap);
      await tester.pump();

      expect(innerOverride.events, [LdFeedbackEvent.selection]);
      expect(outerOverride.events, [LdFeedbackEvent.buttonTap]);
      expect(h.core.events, isEmpty);
      expect(h.core.haptics, isEmpty);
    });
  });

  group('LdFeedbackProvider config and per-emit gates', () {
    testWidgets('global feedbackConfig off silences haptics but keeps sounds', (
      tester,
    ) async {
      final h = _Harness(config: const LdFeedbackConfig(hapticsEnabled: false));
      addTearDown(h.controller.dispose);
      await h.pump(tester);

      await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
      await LdFeedback.emit(h.context, LdFeedbackEvent.buttonTap);
      await tester.pump();

      expect(h.sound.playedKeys, hasLength(1));
      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);

      await h.providedBackend.playHaptic(
        HapticsType.warning,
        const LdFeedbackConfig(hapticsEnabled: false),
      );
      await tester.pump();
      expect(h.core.haptics, isEmpty);

      h.controller.hapticsEnabled = false;
      await LdFeedback.emit(h.context, LdFeedbackEvent.buttonError);
      await tester.pump();
      expect(h.sound.playedKeys, hasLength(2));
      expect(h.core.events, isEmpty);
    });

    testWidgets(
      'per-emit haptics flag false suppresses haptic but keeps sound',
      (tester) async {
        final h = _Harness(burstSpacing: Duration.zero);
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(
          h.context,
          LdFeedbackEvent.tap,
          hapticsEnabled: false,
        );
        await LdFeedback.emit(
          h.context,
          LdFeedbackEvent.buttonTap,
          hapticsEnabled: false,
        );
        await tester.pump();

        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await tester.pump();
        expect(h.sound.playedKeys, hasLength(2));
        expect(h.core.haptics, [HapticsType.light]);
      },
    );

    testWidgets(
      'controller hapticsEnabled false suppresses haptics and direct primitives',
      (tester) async {
        final h = _Harness(hapticsEnabled: false);
        addTearDown(h.controller.dispose);
        await h.pump(tester);

        await LdFeedback.emit(h.context, LdFeedbackEvent.tap);
        await LdFeedback.emit(h.context, LdFeedbackEvent.selection);
        await h.providedBackend.playHaptic(
          HapticsType.warning,
          const LdFeedbackConfig(),
        );
        await tester.pump();

        expect(h.sound.playedKeys, hasLength(1));
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
      },
    );
  });

  group('LdConfirmationSlider direct haptics under LdFeedbackProvider', () {
    Future<void> pumpSlider(
      WidgetTester tester,
      _Harness h, {
      required VoidCallback onComplete,
    }) async {
      await tester.pumpWidget(
        LdThemeProvider(
          feedbackBackend: h.coreBackend,
          feedbackConfig: h.config,
          child: LdFeedbackProvider(
            controller: h.controller,
            child: MaterialApp(
              localizationsDelegates: const [LiquidLocalizations.delegate],
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 300,
                    child: LdConfirmationSlider(
                      label: 'Slide to confirm',
                      onSlideComplete: onComplete,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    Future<void> dragAcross(WidgetTester tester) async {
      final rect = tester.getRect(find.byType(LdConfirmationSlider));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'honors controller toggle and foreground for soft/rigid primitives',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await pumpSlider(tester, h, onComplete: () {});

        await dragAcross(tester);
        expect(h.core.haptics, contains(HapticsType.soft));
        expect(h.core.haptics, contains(HapticsType.rigid));
        expect(h.core.haptics, isNot(contains(HapticsType.selection)));
        expect(h.core.events, [
          LdFeedbackEvent.sliderStart,
          LdFeedbackEvent.sliderComplete,
        ]);

        h.core.clear();
        h.controller.hapticsEnabled = false;
        await dragAcross(tester);
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);

        h.core.clear();
        h.controller.hapticsEnabled = true;
        setAppLifecycleState(AppLifecycleState.paused);
        await dragAcross(tester);
        expect(h.core.haptics, isEmpty);
        expect(h.core.events, isEmpty);
      },
    );

    testWidgets('global feedbackConfig opt-out silences slider haptics', (
      tester,
    ) async {
      final h = _Harness(config: const LdFeedbackConfig(hapticsEnabled: false));
      addTearDown(h.controller.dispose);
      await pumpSlider(tester, h, onComplete: () {});

      await dragAcross(tester);

      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);
    });
  });

  group('Direct UI haptic call sites under LdFeedbackProvider', () {
    Future<void> pumpChild(
      WidgetTester tester,
      _Harness h,
      Widget child, {
      LdPlatform? platform,
    }) async {
      await tester.pumpWidget(
        LdThemeProvider(
          theme: platform == null ? null : (LdTheme()..platform = platform),
          feedbackBackend: h.coreBackend,
          feedbackConfig: h.config,
          child: LdFeedbackProvider(
            controller: h.controller,
            child: MaterialApp(
              localizationsDelegates: const [
                DefaultMaterialLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
                LiquidLocalizations.delegate,
              ],
              home: Scaffold(body: child),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'slidable commit emits sliderComplete UI event without sound and honors toggles/foreground',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        await pumpChild(
          tester,
          h,
          SizedBox(
            width: 400,
            child: LdSlidableListItem(
              initialPeek: false,
              endActionPane: LdSlideActionPane(
                threshold: 1.0,
                actions: [LdSlideAction(label: 'Archive', onTriggered: (_) {})],
              ),
              child: const LdListItem(title: Text('Item')),
            ),
          ),
        );

        Future<void> drag() async {
          await tester.drag(find.text('Item'), const Offset(-80, 0));
          await tester.pumpAndSettle();
        }

        await drag();
        expect(h.core.events, [LdFeedbackEvent.sliderComplete]);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.core.clear();
        h.controller.hapticsEnabled = false;
        await drag();
        expect(h.core.events, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.core.clear();
        h.controller.hapticsEnabled = true;
        setAppLifecycleState(AppLifecycleState.paused);
        await drag();
        expect(h.core.events, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets(
      'reorder drag start emits sliderStart UI event without sound and honors toggles/foreground',
      (tester) async {
        final h = _Harness();
        addTearDown(h.controller.dispose);
        final items = [_ReorderItem(1, 'Alpha'), _ReorderItem(2, 'Beta')];
        final paginator = LdPaginator<_ReorderItem, int>.fromList(items);
        addTearDown(paginator.dispose);
        await pumpChild(
          tester,
          h,
          SizedBox(
            height: 300,
            child: LdListConfigProvider<_ReorderItem, int>(
              config: LdListConfig<_ReorderItem, int>(
                paginator: paginator,
                itemBuilder: (context, item, index) =>
                    LdListItem(title: Text(item.value.label)),
              ),
              child: LdListReorderScope<_ReorderItem, int>(
                onReorder: (_, _, _) async {},
                child: LdList<_ReorderItem, int>(),
              ),
            ),
          ),
          platform: LdPlatform.macos,
        );

        Future<void> drag() async {
          final gripFinder = find.byKey(const Key('drag-handle')).first;
          final gesture = await tester.startGesture(
            tester.getCenter(gripFinder),
          );
          await tester.pump();
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
        }

        await drag();
        expect(h.core.events, [LdFeedbackEvent.sliderStart]);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.core.clear();
        h.controller.hapticsEnabled = false;
        await drag();
        expect(h.core.events, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);

        h.core.clear();
        h.controller.hapticsEnabled = true;
        setAppLifecycleState(AppLifecycleState.paused);
        await drag();
        expect(h.core.events, isEmpty);
        expect(h.core.haptics, isEmpty);
        expect(h.sound.playedKeys, isEmpty);
      },
    );

    testWidgets('global feedbackConfig opt-out silences direct UI haptics', (
      tester,
    ) async {
      final h = _Harness(config: const LdFeedbackConfig(hapticsEnabled: false));
      addTearDown(h.controller.dispose);
      await pumpChild(
        tester,
        h,
        SizedBox(
          width: 400,
          child: LdSlidableListItem(
            initialPeek: false,
            endActionPane: LdSlideActionPane(
              threshold: 1.0,
              actions: [LdSlideAction(label: 'Archive', onTriggered: (_) {})],
            ),
            child: const LdListItem(title: Text('Item')),
          ),
        ),
      );

      await tester.drag(find.text('Item'), const Offset(-80, 0));
      await tester.pumpAndSettle();

      expect(h.core.haptics, isEmpty);
      expect(h.core.events, isEmpty);
      expect(h.sound.playedKeys, isEmpty);
    });
  });
}

class _ReorderItem with Identifiable<int> {
  _ReorderItem(this.id, this.label);

  @override
  final int id;
  final String label;
}
