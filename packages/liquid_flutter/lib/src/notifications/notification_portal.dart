import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:collection/collection.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../feedback/feedback_dispatch.dart';

/// Tracks notifications whose direct haptic primitive has already been
/// dispatched, so rebuilding or mounting another portal does not replay it.
final Expando<bool> _dispatchedNotificationHaptics = Expando<bool>('notificationHaptics');

class LdNotificationProvider extends StatelessWidget {
  final Widget child;
  final LdNotificationsController? notifier;
  final String? debugLabel;
  const LdNotificationProvider({
    required this.child,
    this.notifier,
    this.debugLabel,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final controller = notifier;
    if (controller != null) {
      return ChangeNotifierProvider.value(
        value: controller,
        child: child,
      );
    }
    return ChangeNotifierProvider<LdNotificationsController>(
      create: (_) => LdNotificationsController(debugLabel: debugLabel),
      child: child,
    );
  }
}

class LdNotificationPortal extends StatefulWidget {
  final String? debugLabel;
  const LdNotificationPortal({super.key, required this.child, this.debugLabel});
  final Widget child;

  @override
  State<LdNotificationPortal> createState() => _LdNotificationPortalState();
}

class _LdNotificationPortalState extends State<LdNotificationPortal> {
  LdNotificationsController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The portal sits below LdThemeProvider (documented root order), so
    // context lookups resolve the active theme/backend/liquid_feedback
    // plumbing without the controller storing service references.
    final controller = Provider.of<LdNotificationsController>(context);
    if (!identical(controller, _controller)) {
      _controller?.removeListener(_onNotificationsChanged);
      _controller = controller;
      controller.addListener(_onNotificationsChanged);
    }
    _onNotificationsChanged();
  }

  void _onNotificationsChanged() {
    final controller = _controller;
    if (!mounted || controller == null) {
      return;
    }
    // Listen directly so haptics are dispatched synchronously with the add
    // (and dropped at that moment when backgrounded) rather than deferred
    // until the next frame.
    for (final notification in controller.notifications) {
      if (_dispatchedNotificationHaptics[notification] != null) {
        continue;
      }
      _dispatchedNotificationHaptics[notification] = true;
      final haptics = notification.haptics;
      if (haptics != null) {
        unawaited(ldDispatchDirectHaptic(context, haptics));
      }
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onNotificationsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LdNotificationsController>();

    final theme = LdTheme.of(context, listen: true);
    return Stack(
      fit: StackFit.loose,
      children: [
        widget.child,
        Positioned(
          left: MediaQuery.paddingOf(context).left + theme.pad(size: LdSize.m).left,
          right: MediaQuery.paddingOf(context).right + theme.pad(size: LdSize.m).right,
          bottom: MediaQuery.paddingOf(context).bottom + theme.pad(size: LdSize.m).bottom,
          child: Padding(
            padding: EdgeInsets.only(),
            child: LdContainer(
              maxWidth: theme.sizingConfig.containerMaxWidth / 2,
              child: Stack(
                children: controller.notifications.mapIndexed((
                  index,
                  notification,
                ) {
                  return Align(
                    alignment: Alignment.bottomCenter,
                    child: LdNotificationWidget(
                      key: notification.key,
                      index: controller.notifications.length - index - 1,
                      notification: notification,
                      removing: notification.removing,
                      didConfirm: notification.didConfirm,
                      onDismiss: () {
                        controller.onDismissNotification(notification);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        )
      ],
    );
  }
}

class LdNotificationWidget extends StatelessWidget {
  final LdNotification notification;
  final int index;
  final bool removing;
  final bool didConfirm;
  final VoidCallback onDismiss;

  const LdNotificationWidget({
    super.key,
    required this.notification,
    this.removing = false,
    this.didConfirm = false,
    this.index = 0,
    required this.onDismiss,
  });

  LdColor _colorBundle(BuildContext context) {
    if (notification.color != null) {
      return notification.color!;
    }
    final theme = LdTheme.of(context, listen: true);

    if (didConfirm) {
      return theme.palette.success;
    }

    switch (notification.type) {
      case LdNotificationType.loading:
      case LdNotificationType.acknowledge:
      case LdNotificationType.info:
        return theme.palette.primary;
      case LdNotificationType.success:
        return theme.palette.success;
      case LdNotificationType.warning:
        return theme.palette.warning;
      case LdNotificationType.error:
        return theme.palette.error;
    }
  }

  LdTheme _theme(BuildContext context) => LdTheme.of(context, listen: true);

  Widget _icon(BuildContext context) {
    final size = _theme(context).labelSize(LdSize.s);

    if (didConfirm) {
      return const LdIndicator(type: LdIndicatorType.success);
    }

    if (notification.type == LdNotificationType.loading) {
      return LdLoader(size: size * 2);
    }

    return LdIndicator(
        type: switch (notification.type) {
      LdNotificationType.info => LdIndicatorType.info,
      LdNotificationType.success => LdIndicatorType.success,
      LdNotificationType.warning => LdIndicatorType.warning,
      LdNotificationType.error => LdIndicatorType.error,
      _ => LdIndicatorType.info,
    });
  }

  Widget _buildAcknowledgeButton(BuildContext context) {
    final notification = this.notification as LdAcknowledgeNotification;

    final ackText = notification.acknowledgeText ?? LiquidLocalizations.of(context).ok;
    return LdButton(
      key: notification.dismissKey,
      autoFocus: true,
      onPressed: onDismiss,
      child: Text(ackText),
    );
  }

  Widget _buildNotificationBody(BuildContext context) {
    final theme = _theme(context);

    return Container(
      padding: theme.pad(size: LdSize.m),
      decoration: BoxDecoration(
        color: _theme(context).surface,
        boxShadow: [ldShadowSticky],
        border: Border.all(
          color: LdTheme.of(context).floatingBorder,
          width: LdTheme.of(context).borderWidth,
        ),
        borderRadius: theme.radius(LdSize.l),
      ),
      child: LdAutoSpace(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: _theme(context).pad(size: LdSize.xs),
                child: _icon(context),
              ).animate().fade(delay: 200.ms),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Text of the notification
                    LdText.p(
                      notification.message,
                      overflow: TextOverflow.fade,
                    ),
                    if (notification.subMessage != null)
                      LdText.ps(
                        notification.subMessage!,
                        overflow: TextOverflow.fade,
                        color: _theme(context).textMuted,
                      ),
                  ],
                ),
              ).animate().fade(delay: 300.ms),
              if (notification.canDismiss && notification is! LdAcknowledgeNotification)
                // Dismiss button
                LdButton.ghost(
                  color: _colorBundle(context),
                  onPressed: onDismiss,
                  child: const Icon(LucideIcons.x),
                ).animate().fade(delay: 400.ms)
            ],
          ).spaceS(),
          if (notification is LdAcknowledgeNotification) _buildAcknowledgeButton(context),
        ],
      ),
    ).animate().shimmer(
          duration: 500.ms,
          color: _colorBundle(context).hover(theme.isDark),
        );
  }

  @override
  Widget build(BuildContext context) {
    double yOffset = index * 10;

    if (removing) {
      yOffset = 100;
    }

    return LdSpring(
      initialPosition: 0,
      position: 1 - index * 0.1,
      child: _buildNotificationBody(context),
      builder: (context, state, child) {
        return LdSpring(
          initialPosition: 0,
          position: yOffset,
          child: child,
          builder: (context, yOffset, child) {
            return Transform.translate(
              offset: Offset(0, yOffset.position),
              child: Transform.scale(
                scale: state.position,
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}
