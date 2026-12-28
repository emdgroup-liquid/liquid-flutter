part of 'feedback_controller.dart';

/// Installs an `liquid_feedback` sound + haptic backend for its subtree.
///
/// Replaces the nearest core [LdFeedbackBackend] provider (normally installed
/// by `LdThemeProvider`) with a composite backend that maps events through
/// [mapper] (defaults to [defaultLdFeedbackMapper]) and delegates UI haptics
/// and haptic cues to the ancestor core backend, or to [hapticBackend] when
/// supplied. Falls back to a default [HapticFeedbackBackend] when no ancestor
/// backend exists.
class LdFeedbackProvider extends StatelessWidget {
  const LdFeedbackProvider({
    super.key,
    required this.controller,
    this.mapper,
    this.hapticBackend,
    required this.child,
  });

  /// Host-owned controller. The host is responsible for disposing it.
  final LdFeedbackController controller;

  /// Maps emitted [LdFeedbackEvent]s to sound and haptic actions. Defaults to
  /// [defaultLdFeedbackMapper].
  final LdFeedbackMapper? mapper;

  /// Optional haptic backend overriding the ancestor core backend.
  final LdFeedbackBackend? hapticBackend;

  /// Subtree receiving the composite backend.
  final Widget child;

  LdFeedbackBackend _resolveHapticBackend(BuildContext context) {
    final override = hapticBackend;
    if (override != null) {
      return override;
    }
    final LdFeedbackBackend nearest;
    try {
      nearest = Provider.of<LdFeedbackBackend>(context, listen: true);
    } on ProviderNotFoundException {
      return const HapticFeedbackBackend();
    }
    // Skip enclosing liquid_feedback composites so nested providers delegate
    // UI haptics and haptic cues directly to the underlying core backend
    // instead of re-entering an outer mapper/controller.
    var resolved = nearest;
    while (resolved is _CompositeFeedbackBackend) {
      resolved = resolved.hapticBackend;
    }
    return resolved;
  }

  @override
  Widget build(BuildContext context) {
    final backend = _CompositeFeedbackBackend(
      controller: controller,
      mapper: mapper ?? defaultLdFeedbackMapper,
      hapticBackend: _resolveHapticBackend(context),
    );
    return Provider<LdFeedbackBackend>.value(
      value: backend,
      child: _LdFeedbackNotificationBinding(backend: backend, child: child),
    );
  }
}

/// Registers a context-free notification haptic dispatcher for [LdFeedbackProvider]
/// while mounted, so notifications without a portal still route through the
/// provider's composite backend and controller toggles.
class _LdFeedbackNotificationBinding extends StatefulWidget {
  const _LdFeedbackNotificationBinding({
    required this.backend,
    required this.child,
  });

  final LdFeedbackBackend backend;
  final Widget child;

  @override
  State<_LdFeedbackNotificationBinding> createState() =>
      _LdFeedbackNotificationBindingState();
}

class _LdFeedbackNotificationBindingState
    extends State<_LdFeedbackNotificationBinding> {
  LdNotificationsController? _notificationController;
  late final LdNotificationHapticDispatcher _dispatcher = _dispatchHaptic;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncNotificationDispatcher();
  }

  @override
  void didUpdateWidget(covariant _LdFeedbackNotificationBinding oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNotificationDispatcher();
  }

  void _syncNotificationDispatcher() {
    final controller = LdNotificationsController.maybeOf(context);
    if (identical(controller, _notificationController)) {
      return;
    }
    _notificationController?.detachNotificationHapticDispatcher(_dispatcher);
    _notificationController = controller;
    controller?.attachNotificationHapticDispatcher(_dispatcher);
  }

  void _dispatchHaptic(HapticsType type, bool foreground) {
    if (!mounted) {
      return;
    }
    unawaited(_playHaptic(type, foreground));
  }

  Future<void> _playHaptic(HapticsType type, bool foreground) async {
    final themeConfig =
        LdTheme.maybeOf(context)?.feedbackConfig ?? const LdFeedbackConfig();
    final effectiveConfig = themeConfig.copyWith(
      hapticsEnabled: themeConfig.hapticsEnabled && foreground,
    );
    try {
      await widget.backend.playHaptic(type, effectiveConfig);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          'LdFeedback: failed to play notification haptic $type: $error\n$stackTrace',
        );
      }
    }
  }

  @override
  void dispose() {
    _notificationController?.detachNotificationHapticDispatcher(_dispatcher);
    _notificationController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _CompositeFeedbackBackend implements LdFeedbackBackend {
  const _CompositeFeedbackBackend({
    required this.controller,
    required this.mapper,
    required this.hapticBackend,
  });

  final LdFeedbackController controller;
  final LdFeedbackMapper mapper;
  final LdFeedbackBackend hapticBackend;

  @override
  Future<void> play(LdFeedbackEvent event, LdFeedbackConfig config) async {
    if (controller._disposed) {
      return;
    }
    final soundActive = controller._canPlaySound;
    final hapticActive = controller._canPlayHaptics(config);
    if (!soundActive && !hapticActive) {
      return;
    }

    final actions = <_Action>[];
    final handles = LdFeedbackHandles(
      onSound: (cue) => actions.add(_SoundAction(cue)),
      onHaptic: (cue) => actions.add(_HapticAction(cue)),
      onUiEvent: (uiEvent) => actions.add(_UiEventAction(uiEvent)),
    );
    try {
      mapper(event, handles);
    } catch (error, stackTrace) {
      controller._debugLog('mapper failed for $event', error, stackTrace);
      return;
    }
    if (actions.isEmpty) {
      return;
    }
    controller._dispatch(
      config: config,
      actions: actions,
      hapticBackend: hapticBackend,
    );
  }

  @override
  Future<void> playHaptic(HapticsType type, LdFeedbackConfig config) async {
    await controller._playHapticPrimitive(type, config, hapticBackend);
  }
}
