import 'package:flutter/foundation.dart';
import 'package:liquid_flutter/src/appbar/implied/implied_features.dart';
import 'package:liquid_flutter/src/drawer_state.dart';

/// Identifies a single drawer layout instance.
///
/// Scopes use identity semantics: separately created scopes are never equal.
/// The constructor is intentionally not const so instances are not
/// canonicalized into the same object.
final class LdDrawerScope {
  LdDrawerScope();
}

/// A [LdDrawerState] that also identifies the drawer layout it belongs to.
///
/// This lets drawer-toggle implied features stay scoped to their originating
/// drawer instead of leaking into nested drawer layouts.
class LdScopedDrawerState extends LdDrawerState {
  const LdScopedDrawerState({
    required super.isOpen,
    required super.isSideBySide,
    super.isCollapsible,
    required this.scope,
  });

  final LdDrawerScope scope;

  @override
  bool operator ==(Object other) =>
      other is LdScopedDrawerState &&
      other.isOpen == isOpen &&
      other.isSideBySide == isSideBySide &&
      other.isCollapsible == isCollapsible &&
      other.scope == scope;

  @override
  int get hashCode => Object.hash(isOpen, isSideBySide, isCollapsible, scope);
}

/// An [LdAppBarImpliedFeatures] value that records which drawer its
/// `drawerToggle` feature belongs to.
class LdScopedAppBarImpliedFeatures extends LdAppBarImpliedFeatures {
  LdScopedAppBarImpliedFeatures({
    required super.features,
    required this.drawerToggleScope,
  });

  final LdDrawerScope? drawerToggleScope;

  @override
  bool operator ==(Object other) =>
      other is LdScopedAppBarImpliedFeatures &&
      other.drawerToggleScope == drawerToggleScope &&
      setEquals(other.features, features);

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(features), drawerToggleScope);
}
