import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_flutter/src/appbar/implied/implied_features.dart';

/// Collects which implied features are owned by the topmost app bar rendered
/// inside a subtree.
///
/// The monkey shell provides one around the master panel so the detail panel
/// can suppress controls that the visible master app bar already renders,
/// regardless of whether [LdMonkeyMasterPage] is wrapped in another widget.
class LdAppBarOwnershipReporter extends ChangeNotifier {
  final Map<Object, _ReportedAppBar> _bars = {};

  Set<LdAppBarImpliedFeature> _features = const {};
  Set<LdAppBarImpliedFeature> _notifiedFeatures = const {};

  bool _notificationScheduled = false;
  bool _disposed = false;

  /// Features owned by the visible (topmost) app bar in the reported subtree.
  Set<LdAppBarImpliedFeature> get features => _features;

  /// Reports the features currently owned by an app bar.
  ///
  /// [level] identifies nesting depth; the lowest level top app bar wins so
  /// inner app bars cannot override the outer master app bar.
  void report({
    required Object owner,
    required int level,
    required Set<LdAppBarImpliedFeature> features,
  }) {
    if (_disposed) return;

    final next = Set<LdAppBarImpliedFeature>.of(features);
    final current = _bars[owner];
    if (current != null && current.level == level && setEquals(current.features, next)) {
      return;
    }

    _bars[owner] = _ReportedAppBar(level: level, features: next);
    _recomputeFeatures();
  }

  /// Removes an app bar that was unmounted or is no longer reporting.
  void remove(Object owner) {
    if (_disposed) return;

    if (_bars.remove(owner) != null) {
      _recomputeFeatures();
    }
  }

  void _recomputeFeatures() {
    _ReportedAppBar? topBar;
    for (final bar in _bars.values) {
      if (topBar == null || bar.level < topBar.level) {
        topBar = bar;
      }
    }

    final next = topBar?.features ?? const <LdAppBarImpliedFeature>{};
    if (setEquals(next, _features)) {
      return;
    }

    _features = next;
    _scheduleNotification();
  }

  void _scheduleNotification() {
    if (_notificationScheduled || _disposed) return;
    _notificationScheduled = true;

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      scheduleMicrotask(_flush);
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) => _flush());
    }
  }

  void _flush() {
    _notificationScheduled = false;
    if (_disposed) return;

    if (!setEquals(_features, _notifiedFeatures)) {
      _notifiedFeatures = _features;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _bars.clear();
    super.dispose();
  }
}

class _ReportedAppBar {
  const _ReportedAppBar({
    required this.level,
    required this.features,
  });

  final int level;
  final Set<LdAppBarImpliedFeature> features;
}
