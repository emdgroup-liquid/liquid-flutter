import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/src/feedback/feedback_dispatch.dart';
import 'package:liquid_flutter/src/feedback/index.dart' show HapticsType;
import 'package:liquid_flutter/src/notifications/notification.dart';
import 'package:liquid_flutter/src/notifications/notification_type.dart';
import 'package:provider/provider.dart';

/// Context-free callback that dispatches a notification's direct [HapticsType]
/// primitive.
///
/// [foreground] reports whether the app was foregrounded when the notification
/// was added. Implementations must pass it through as the haptic enablement
/// flag so notifications added while backgrounded stay silent and are never
/// replayed on resume.
typedef LdNotificationHapticDispatcher = void Function(HapticsType type, bool foreground);

class LdNotificationsController extends ChangeNotifier {
  final String? debugLabel;
  final List<LdNotification> _notifications = [];

  /// Context-aware haptic dispatchers registered by mounted portals, most
  /// recent last. Dispatchers are not services and detach themselves on
  /// dispose; no notification state is retained for dispatch.
  final List<LdNotificationHapticDispatcher> _hapticDispatchers = [];

  LdNotificationsController({this.debugLabel});

  @override
  String toString() {
    return "LdNotificationsController(debugLabel: $debugLabel, notifications: $_notifications)";
  }

  bool _disposed = false;

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  List<LdNotification> get notifications => _notifications;

  LdNotification error(
    String message, {
    Duration? duration = const Duration(seconds: 5),
    bool canDismiss = true,
    String? subMessage,
  }) {
    return addNotification(
      LdNotification(
        message: message,
        duration: duration,
        type: LdNotificationType.error,
        canDismiss: canDismiss,
        subMessage: subMessage,
      ),
    );
  }

  LdNotification success(
    String message, {
    Duration? duration = const Duration(seconds: 5),
    bool canDismiss = true,
    String? subMessage,
  }) {
    return addNotification(
      LdNotification(
        message: message,
        duration: duration,
        type: LdNotificationType.success,
        canDismiss: canDismiss,
        subMessage: subMessage,
      ),
    );
  }

  LdNotification warning(
    String message, {
    Duration? duration = const Duration(seconds: 5),
    bool canDismiss = true,
    String? subMessage,
  }) {
    return addNotification(
      LdNotification(
        message: message,
        duration: duration,
        type: LdNotificationType.warning,
        canDismiss: canDismiss,
        subMessage: subMessage,
      ),
    );
  }

  LdNotification addNotification(LdNotification notification) {
    _notifications.add(notification);
    _safeNotifyListeners();
    _dispatchNotificationHaptic(notification);

    if (notification.duration != null) {
      Future.delayed(notification.duration!, () {
        if (notification.removing) {
          return;
        }
        final removed = _notifications.remove(notification);
        if (removed) {
          _safeNotifyListeners();
        }
      });
    }
    return notification;
  }

  void _dispatchNotificationHaptic(LdNotification notification) {
    final haptics = notification.haptics;
    if (haptics == null) {
      return;
    }
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    final foreground = lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    if (_hapticDispatchers.isNotEmpty) {
      _hapticDispatchers.last(haptics, foreground);
      return;
    }
    unawaited(ldDispatchDirectHapticFallback(haptics, hapticsEnabled: foreground));
  }

  /// Registers a context-free dispatcher used to deliver notification haptic
  /// primitives through active feedback plumbing (backend, theme configuration,
  /// and any `liquid_feedback` provider).
  ///
  /// [LdNotificationPortal] registers its dispatcher from
  /// `didChangeDependencies`, evaluating against its live [BuildContext] at
  /// invocation time, and detaches it on dispose or controller change. The
  /// controller never accepts a [BuildContext] and retains no notification
  /// state for dispatch: [addNotification] invokes the most recently registered
  /// dispatcher synchronously, or falls back to the default core direct
  /// primitive when none is registered.
  void attachNotificationHapticDispatcher(LdNotificationHapticDispatcher dispatcher) {
    if (_hapticDispatchers.any((registered) => identical(registered, dispatcher))) {
      return;
    }
    _hapticDispatchers.add(dispatcher);
  }

  /// Detaches [dispatcher] if it is still registered.
  ///
  /// Passing the previously attached callback ensures a stale portal cannot
  /// detach a dispatcher registered by a newer portal.
  void detachNotificationHapticDispatcher(LdNotificationHapticDispatcher dispatcher) {
    _hapticDispatchers.removeWhere((registered) => identical(registered, dispatcher));
  }

  Future<void> onDismissNotification(LdNotification notification) async {
    if (notification.removing) {
      return;
    }
    if (!_notifications.contains(notification)) {
      return;
    }
    notification.removing = true;

    await Future.delayed(const Duration(milliseconds: 0));

    _safeNotifyListeners();
    await Future.delayed(const Duration(milliseconds: 300));
    final removed = _notifications.remove(notification);
    if (removed) {
      _safeNotifyListeners();
    }
  }

  void clearNotifications() {
    for (final notification in List<LdNotification>.of(_notifications)) {
      unawaited(onDismissNotification(notification));
    }
    _safeNotifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _hapticDispatchers.clear();
    super.dispose();
  }

  static LdNotificationsController of(BuildContext context) {
    return Provider.of<LdNotificationsController>(context, listen: false);
  }

  static LdNotificationsController? maybeOf(BuildContext context) {
    return context.read<LdNotificationsController?>();
  }
}
