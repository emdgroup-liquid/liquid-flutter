import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:haptic_feedback/haptic_feedback.dart' show HapticsType;
import 'package:provider/provider.dart';

import '../theme/theme.dart';
import 'feedback_backend.dart';
import 'feedback_config.dart';

/// Dispatches a direct [HapticsType] primitive through [backend] with [config].
///
/// Internal helper shared by context-aware feedback scopes and the notification
/// controller. It preserves the chosen intensity, bypasses event-to-cue/sound
/// mapping, and swallows backend failures (logging in debug builds).
Future<void> ldDispatchDirectHapticWithBackend(
  LdFeedbackBackend backend,
  HapticsType type,
  LdFeedbackConfig config,
) async {
  try {
    await backend.playHaptic(type, config);
  } catch (error, stackTrace) {
    if (kDebugMode) {
      debugPrint('LdFeedback: failed to play direct haptic $type: $error\n$stackTrace');
    }
  }
}

/// Dispatches a direct [HapticsType] primitive through the active feedback
/// backend, resolving backend and configuration from [context].
///
/// Internal helper for notification and confirmation-slider haptics: it
/// preserves the chosen intensity and bypasses event-to-cue/sound mapping while
/// honoring the active theme config and any `liquid_feedback` provider in the
/// subtree.
Future<void> ldDispatchDirectHaptic(
  BuildContext context,
  HapticsType type, {
  bool hapticsEnabled = true,
}) async {
  final LdFeedbackBackend backend;
  try {
    backend = Provider.of<LdFeedbackBackend>(context, listen: false);
  } on ProviderNotFoundException {
    return;
  }

  final themeConfig = LdTheme.maybeOf(context)?.feedbackConfig ?? const LdFeedbackConfig();
  final effectiveConfig = themeConfig.copyWith(
    hapticsEnabled: themeConfig.hapticsEnabled && hapticsEnabled,
  );

  await ldDispatchDirectHapticWithBackend(backend, type, effectiveConfig);
}

/// Dispatches a direct [HapticsType] primitive without active feedback scopes
/// using the default [HapticFeedbackBackend].
///
/// Used by [LdNotificationsController] only when no feedback scope registered a
/// dispatcher by the time a pre-mount notification is flushed. It preserves the
/// chosen intensity, bypasses event-to-cue/sound mapping, and swallows failures
/// (logging in debug builds).
Future<void> ldDispatchDirectHapticFallback(
  HapticsType type, {
  bool hapticsEnabled = true,
}) async {
  await ldDispatchDirectHapticWithBackend(
    const HapticFeedbackBackend(),
    type,
    LdFeedbackConfig(hapticsEnabled: hapticsEnabled),
  );
}
