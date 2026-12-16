import 'package:flutter/widgets.dart';

/// Redacts interaction values for a widget subtree.
///
/// The nearest scope wins. When [redact] is `true`, values emitted by components
/// in the subtree become [LiquidLogEntry.redactedValue] instead of their string
/// form.
class LdRedactionScope extends StatelessWidget {
  /// Creates a redaction scope.
  const LdRedactionScope({
    super.key,
    this.redact = true,
    required this.child,
  });

  /// Whether values in this subtree are redacted. Defaults to `true`.
  final bool redact;

  /// The subtree affected by [redact].
  final Widget child;

  /// Whether the nearest scope redacts values.
  ///
  /// Returns `false` when no [LdRedactionScope] is present.
  static bool isRedacted(BuildContext context) {
    return context.getInheritedWidgetOfExactType<_LdRedactionScopeInherited>()?.redact ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return _LdRedactionScopeInherited(redact: redact, child: child);
  }
}

class _LdRedactionScopeInherited extends InheritedWidget {
  const _LdRedactionScopeInherited({
    required this.redact,
    required super.child,
  });

  final bool redact;

  @override
  bool updateShouldNotify(_LdRedactionScopeInherited oldWidget) {
    return redact != oldWidget.redact;
  }
}
