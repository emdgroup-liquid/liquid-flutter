import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/src/feedback/feedback_dispatch.dart';
import 'package:liquid_flutter/src/notifications/notification.dart';
import 'package:liquid_flutter/src/notifications/notification_type.dart';
import 'package:provider/provider.dart';

class LdNotificationsController extends ChangeNotifier {
  final String? debugLabel;
  final List<LdNotification> _notifications = [];

  /// Notifications whose haptic primitive still needs to be dispatched by an
  /// attached portal/UI with a live [BuildContext], along with whether the app
  /// was foregrounded when they were added.
  final List<({LdNotification notification, bool foreground})> _pendingHaptics = [];

  /// Notifications whose haptic primitive has already been dispatched (or was
  /// observed with no active portal, e.g. standalone/pre-mount), preventing
  /// replays on rebuilds and remounts.
  final Set<LdNotification> _dispatchedHaptics = {};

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
    if (hasListeners) {
      final lifecycleState = WidgetsBinding.instance.lifecycleState;
      _pendingHaptics.add((
        notification: notification,
        foreground:
            lifecycleState == null || lifecycleState == AppLifecycleState.resumed,
      ));
    } else {
      // Without an attached listener there is no active feedback plumbing to
      // evaluate a context-dependent haptic; remember it as handled so a later
      // portal mount does not replay it.
      _dispatchedHaptics.add(notification);
    }
    _safeNotifyListeners();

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

  /// Dispatches the direct [HapticsType] primitive for notifications added
  /// since the last call through the active feedback plumbing resolved from
  /// [context].
  ///
  /// Called by [LdNotificationPortal] with its live [BuildContext] so the
  /// backend, theme feedback config, and any `liquid_feedback` provider in the
  /// subtree are resolved at evaluation time. Each notification's haptic is
  /// dispatched at most once, even across rebuilds or portal remounts.
  void dispatchNotificationHaptics(BuildContext context) {
    if (_disposed || _pendingHaptics.isEmpty) {
      return;
    }
    final pending = List<({LdNotification notification, bool foreground})>.of(_pendingHaptics);
    _pendingHaptics.clear();
    for (final entry in pending) {
      final notification = entry.notification;
      if (!_dispatchedHaptics.add(notification)) {
        continue;
      }
      final haptics = notification.haptics;
      if (haptics != null) {
        // Evaluate foreground at add time as well: notifications added while
        // backgrounded are dropped rather than replayed on resume.
        unawaited(
          ldDispatchDirectHaptic(
            context,
            haptics,
            hapticsEnabled: entry.foreground,
          ),
        );
      }
    }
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
    _pendingHaptics.clear();
    _dispatchedHaptics.clear();
    super.dispose();
  }

  static LdNotificationsController of(BuildContext context) {
    return Provider.of<LdNotificationsController>(context, listen: false);
  }

  static LdNotificationsController? maybeOf(BuildContext context) {
    return context.read<LdNotificationsController?>();
  }
}
