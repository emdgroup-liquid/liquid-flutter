import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/src/appbar/implied/drawer_toggle_scope.dart';
import 'package:liquid_flutter/src/drawer_state.dart';
import 'package:provider/provider.dart';

enum LdAppBarImpliedFeature { back, close, windowControls, drawerToggle }

extension LdAppBarImpliedFeaturesExtension on LdAppBarImpliedFeature {
  bool shownByParent(
    BuildContext context,
  ) {
    final inherited = context.watch<LdAppBarImpliedFeatures?>();
    if (inherited == null || !inherited.features.contains(this)) {
      return false;
    }

    if (this != LdAppBarImpliedFeature.drawerToggle) {
      return true;
    }

    final parentScope = switch (inherited) {
      LdScopedAppBarImpliedFeatures(drawerToggleScope: final scope) => scope,
      _ => null,
    };

    // A missing scope means the feature was provided manually, so preserve
    // the original global behavior.
    if (parentScope == null) {
      return true;
    }

    final currentScope = switch (context.watch<LdDrawerState?>()) {
      LdScopedDrawerState(scope: final scope) => scope,
      _ => null,
    };

    return parentScope == currentScope;
  }
}

class LdAppBarImpliedFeatures {
  Set<LdAppBarImpliedFeature> features;
  LdAppBarImpliedFeatures({
    this.features = const {},
  });

  LdAppBarImpliedFeatures copyWith({
    Set<LdAppBarImpliedFeature>? features,
  }) {
    return LdAppBarImpliedFeatures(
      features: features ?? this.features,
    );
  }
}
