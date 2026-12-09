import 'package:flutter/widgets.dart';

/// Gives a stable Component Identity to a widget subtree.
///
/// Components without an explicit event key or a public string value key fall
/// back to the nearest [LdEventIdentityScope]. Empty identifiers are treated as
/// absent. Never use tree paths or labels as identity.
class LdEventIdentityScope extends StatelessWidget {
  /// Creates an identity scope with [id] and [child].
  const LdEventIdentityScope({
    super.key,
    required this.id,
    required this.child,
  });

  /// The stable identity applied to components in this subtree.
  final String id;

  /// The subtree that receives [id] as a fallback identity.
  final Widget child;

  /// The nearest non-empty identity, or `null` when none is available.
  static String? maybeIdOf(BuildContext context) {
    final id = context.getInheritedWidgetOfExactType<_LdEventIdentityScopeInherited>()?.id;
    return id == null || id.isEmpty ? null : id;
  }

  @override
  Widget build(BuildContext context) {
    return _LdEventIdentityScopeInherited(id: id, child: child);
  }
}

class _LdEventIdentityScopeInherited extends InheritedWidget {
  const _LdEventIdentityScopeInherited({
    required this.id,
    required super.child,
  });

  final String id;

  @override
  bool updateShouldNotify(_LdEventIdentityScopeInherited oldWidget) {
    return id != oldWidget.id;
  }
}
