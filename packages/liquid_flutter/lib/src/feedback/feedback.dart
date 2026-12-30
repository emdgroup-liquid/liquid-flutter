import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:provider/provider.dart';

import '../theme/theme.dart';
import 'feedback_backend.dart';
import 'feedback_config.dart';
import 'feedback_event.dart';

/// Entry point for emitting semantic feedback events.
abstract final class LdFeedback {
  /// Emits [event] to the nearest [LdFeedbackBackend].
  ///
  /// The effective configuration composes the theme's feedback config with
  /// the per-emit [hapticsEnabled] flag using logical AND. Backend failures
  /// are ignored (and logged in debug builds) so feedback never breaks the
  /// widget tree.
  static Future<void> emit(
    BuildContext context,
    LdFeedbackEvent event, {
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

    try {
      await backend.play(event, effectiveConfig);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('LdFeedback: failed to play $event: $error\n$stackTrace');
      }
    }
  }
}

/// Backward-compatible haptics entry point.
///
/// Prefer [LdFeedback.emit] so feedback can be intercepted by a custom
/// [LdFeedbackBackend].
class LdHaptics {
  LdHaptics._();

  @Deprecated(
    'Use LdFeedback.emit(context, event) instead. '
    'LdHaptics.vibrate is kept for backwards compatibility and will be removed in a future release.',
  )
  static Future<void> vibrate(HapticsType type) async {
    try {
      await const HapticFeedbackBackend().playHaptic(type, const LdFeedbackConfig());
    } catch (_) {
      // Best-effort legacy shim: never throw into callers.
    }
  }
}
