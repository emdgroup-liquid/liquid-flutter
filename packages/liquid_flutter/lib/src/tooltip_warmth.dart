import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// App-wide "warm" state shared by every tooltip.
///
/// A tooltip is *cold* after the app starts and after the warm window elapses;
/// it is *warm* for the warm window after the previously dismissed tooltip plus
/// its exit animation. While warm, tooltips may appear without the initial
/// hover delay.
///
/// Mounted by `LdThemeProvider`. Consumers read it with [maybeOf] and treat a
/// missing registry as permanently cold, so tooltips still work under a bare
/// `MaterialApp`.
///
/// The clock is injectable via [now] so the warm window can be tested without
/// waiting on real time.
class LdTooltipWarmthRegistry extends ChangeNotifier {
  /// Creates a registry.
  ///
  /// [now] defaults to [DateTime.now] and must return the current instant.
  LdTooltipWarmthRegistry({DateTime Function()? now}) : now = now ?? DateTime.now;

  /// Clock used to evaluate [isWarm] and to schedule the expiry timer.
  final DateTime Function() now;

  DateTime? _warmUntil;
  Timer? _expiryTimer;

  /// Whether tooltips should currently appear without the initial delay.
  ///
  /// [now] defaults to the injected clock. A warm window is exclusive of its
  /// end instant.
  bool isWarm([DateTime? now]) {
    final warmUntil = _warmUntil;
    if (warmUntil == null) {
      return false;
    }
    return (now ?? this.now()).isBefore(warmUntil);
  }

  /// Records that a tooltip was dismissed at [at] and warms the app until
  /// `at + dismissDelay + window`.
  ///
  /// [dismissDelay] is the tooltip's exit animation, so the warm window starts
  /// once the tooltip is actually gone. Listeners are notified only on a
  /// cold-to-warm transition; repeated dismissals while warm merely refresh the
  /// window and reschedule the expiry timer.
  void markDismissed({
    required DateTime at,
    required Duration dismissDelay,
    required Duration window,
  }) {
    final wasWarm = isWarm(at);
    _warmUntil = at.add(dismissDelay).add(window);
    _scheduleExpiry();
    if (!wasWarm) {
      notifyListeners();
    }
  }

  /// Forgets the warm window and cancels the expiry timer.
  ///
  /// Listeners are notified when this turns a warm state cold. Useful for
  /// tests and for callers that want to end a warm browsing session early;
  /// [LdTooltip] never calls it.
  void reset() {
    final wasWarm = isWarm();
    _cancelExpiry();
    _warmUntil = null;
    if (wasWarm) {
      notifyListeners();
    }
  }

  void _scheduleExpiry() {
    _cancelExpiry();
    final warmUntil = _warmUntil;
    if (warmUntil == null) {
      return;
    }
    final delay = warmUntil.difference(now());
    if (delay <= Duration.zero) {
      return;
    }
    _expiryTimer = Timer(delay, _handleExpiry);
  }

  void _handleExpiry() {
    _expiryTimer = null;
    if (isWarm()) {
      // The real timer outran the injected clock (clock skew): re-arm instead
      // of going permanently warm.
      _scheduleExpiry();
      return;
    }
    notifyListeners();
  }

  void _cancelExpiry() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
  }

  @override
  void dispose() {
    _cancelExpiry();
    super.dispose();
  }

  /// Returns the registry above [context], or `null` if there is none.
  ///
  /// Mirrors `LdLocationLockRegistry.maybeOf`: a missing provider is a normal
  /// state, not an error.
  static LdTooltipWarmthRegistry? maybeOf(BuildContext context) {
    try {
      return Provider.of<LdTooltipWarmthRegistry>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }
}
