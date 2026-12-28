import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/src/feedback/index.dart';
import 'package:liquid_flutter/src/notifications/notification.dart';
import 'package:liquid_flutter/src/notifications/notification_type.dart';
import 'package:liquid_flutter/src/theme/theme.dart';
import 'package:provider/provider.dart';

class LdNotificationsController extends ChangeNotifier {
  final String? debugLabel;
  final List<LdNotification> _notifications = [];

  LdFeedbackBackend? _feedbackBackend;
  final LdFeedbackConfig _fallbackFeedbackConfig;
  LdTheme? _feedbackTheme;

  LdNotificationsController({
    this.debugLabel,
    LdFeedbackBackend? feedbackBackend,
    LdFeedbackConfig feedbackConfig = const LdFeedbackConfig(),
    LdTheme? theme,
  })  : _feedbackBackend = feedbackBackend,
        _fallbackFeedbackConfig = feedbackConfig,
        _feedbackTheme = theme;

  /// Binds this controller to the active feedback backend and theme.
  ///
  /// Notifications are dispatched from this controller rather than a widget,
  /// so the provider attaches the subtree's backend and theme so notification
  /// haptics honor active feedback configuration without a [BuildContext].
  void attachFeedbackSources({
    LdTheme? theme,
    LdFeedbackBackend? feedbackBackend,
  }) {
    _feedbackTheme = theme;
    if (feedbackBackend != null) {
      _feedbackBackend = feedbackBackend;
    }
  }

  Future<void> _playNotificationHaptic(HapticsType type) async {
    final backend = _feedbackBackend ?? const HapticFeedbackBackend();
    final config = _feedbackTheme?.feedbackConfig ?? _fallbackFeedbackConfig;
    try {
      await backend.playHaptic(type, config);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('LdNotificationsController: failed to play haptic $type: $error\n$stackTrace');
      }
    }
  }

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
    if (notification.haptics != null) {
      unawaited(_playNotificationHaptic(notification.haptics!));
    }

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
    super.dispose();
  }

  static LdNotificationsController of(BuildContext context) {
    return Provider.of<LdNotificationsController>(context, listen: false);
  }

  static LdNotificationsController? maybeOf(BuildContext context) {
    return context.read<LdNotificationsController?>();
  }
}
